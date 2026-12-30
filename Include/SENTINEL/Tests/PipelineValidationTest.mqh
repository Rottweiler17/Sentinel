//+------------------------------------------------------------------+
//|                                       PipelineValidationTest.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Data/DataEngine.mqh"
#include "../Engines/Structure/StructureEngine.mqh"
#include "../Engines/Liquidity/LiquidityEngine.mqh"
#include "../Engines/Volume/VolumeEngine.mqh"
#include "../Engines/OrderFlow/OrderFlowEngine.mqh"
#include "../Engines/Confluence/ConfluenceEngine.mqh"
#include "../Engines/FVG/FVGEngine.mqh"
#include "../Engines/OrderBlock/OrderBlockEngine.mqh"
#include "../Engines/DealingRange/DealingRangeEngine.mqh"
#include "../Engines/Session/SessionEngine.mqh"
#include "../Engines/State/MarketStateEngine.mqh"
#include "../Strategies/ICT/ICTValidationModule.mqh"
#include "../Framework/Zones/ZoneEngine.mqh"
#include "../Framework/Features/FeatureEngine.mqh"
#include "../Framework/Decisions/DecisionEngine.mqh"
#include "../Framework/Decisions/ActivityGuide.mqh"
#include "../Framework/Decisions/ActivityAlert.mqh"
#include "../Framework/Context/ContextEngine.mqh"
#include "../Engines/ICTModels/ICTModelEngine.mqh"
#include "../Framework/Context/HistoryReplay.mqh"

/// @class CEventCounter
/// @brief Counts events of one type.
class CEventCounter : public IEventListener
{
public:
   int count;
   CEventCounter() : count(0) {}
   virtual void OnEvent(const SSentinelEvent &event) override { count++; }
};

/// @class CEventOrder
/// @brief Lists the ids of the events it receives.
class CEventOrder : public IEventListener
{
public:
   string ids;
   virtual void OnEvent(const SSentinelEvent &event) override { ids += IntegerToString((long)event.entityId) + " "; }
};

/// @class CPipelineValidationTest
/// @brief Tests seven modules and the Liquidity, FVG, Order Block and Dealing Range engines on hand-made candles. The Data tests use the current chart's own history.
class CPipelineValidationTest
{
private:
   static int    s_passed;
   static int    s_failed;
   static string s_report;

   static void Line(const string text)
   {
      Print(text);
      s_report += text + "\r\n";
   }

   static void Check(const string name, const string actual, const string expected)
   {
      bool ok = (actual == expected);
      if(ok) s_passed++;
      else   s_failed++;
      Line((ok ? "[PASS] " : "[FAIL] ") + name + (ok ? "" : "\r\n       expected: " + expected + "\r\n       actual:   " + actual));
   }

   /// @brief Snapshot for the tick right after candle number `index` closed. Point 0.01, so 1 pip = 0.1.
   static void MakeMarket(SMarketDataSnapshot &m, int index, double high, double low, double close, long volume)
   {
      m.Reset();
      m.point = 0.01;
      m.timeframe = PERIOD_M5;
      m.previousCandle.time  = (datetime)(1700006400 + index * 300);
      m.previousCandle.open  = close;
      m.previousCandle.high  = high;
      m.previousCandle.low   = low;
      m.previousCandle.close = close;
      m.previousCandle.tick_volume = volume;
      m.time = m.previousCandle.time + 300;
      m.bid  = close;
      m.ask  = close + 0.1;
   }

   static void MakeSwing(SSwingPoint &swing, ENUM_SWING_TYPE type, double price, int index)
   {
      ZeroMemory(swing);
      swing.type  = type;
      swing.price = price;
      swing.time  = (datetime)(1700006400 + index * 300);
   }

   static string ZoneText(CZoneEngine &engine)
   {
      SZoneSnapshot z = engine.GetSnapshot();
      return StringFormat("live %d, touched %d, broken %d, support %.1f-%.1f, resistance %.1f-%.1f", z.activeZonesCount, z.retestedZonesCount,
                          z.expiredZonesCount, z.nearestSupport.lowerPrice, z.nearestSupport.upperPrice, z.nearestResistance.lowerPrice, z.nearestResistance.upperPrice);
   }

   static void TestZones()
   {
      CEventBus bus;
      CEventCounter created, touched;
      bus.Subscribe(EVENT_MKT_ZONE_CREATED, (IEventListener*)GetPointer(created));
      bus.Subscribe(EVENT_MKT_ZONE_MITIGATED, (IEventListener*)GetPointer(touched));
      CZoneEngine engine;
      engine.Initialize(NULL, GetPointer(bus));

      SLiquiditySnapshot liquidity;
      liquidity.Reset();
      SStructureSnapshot structure;
      structure.Reset();
      MakeSwing(structure.latestSwingLow, SWING_TYPE_LOW, 100.0, 1);
      MakeSwing(structure.latestSwingHigh, SWING_TYPE_HIGH, 110.0, 2);

      // Minimum height is 2 pips = 0.2
      SMarketDataSnapshot m;
      MakeMarket(m, 10, 106.0, 104.0, 105.0, 100);
      for(int tick = 0; tick < 50; tick++)
         engine.ProcessZones(m, structure, liquidity);
      Check("1 One zone per swing, however many ticks arrive", ZoneText(engine), "live 2, touched 0, broken 0, support 99.8-100.0, resistance 110.0-110.2");

      MakeMarket(m, 11, 103.0, 99.9, 102.0, 100);
      for(int tick = 0; tick < 50; tick++)
         engine.ProcessZones(m, structure, liquidity);
      Check("2 A touch is stored once and the zone stays", ZoneText(engine) + StringFormat(", count %d", engine.GetSnapshot().nearestSupport.touchCount),
            "live 2, touched 1, broken 0, support 99.8-100.0, resistance 110.0-110.2, count 1");

      MakeMarket(m, 12, 103.0, 99.0, 102.0, 100);
      engine.ProcessZones(m, structure, liquidity);
      Check("3 A wick through does not break the zone", ZoneText(engine), "live 2, touched 1, broken 0, support 99.8-100.0, resistance 110.0-110.2");

      m.bid = 99.0; // Price gaps under the support, no candle has closed there yet
      engine.ProcessZones(m, structure, liquidity);
      Check("3b A support zone is never reported as resistance", DoubleToString(engine.GetSnapshot().nearestResistance.lowerPrice, 1), "110.0");

      MakeMarket(m, 13, 101.0, 98.0, 99.0, 100);
      engine.ProcessZones(m, structure, liquidity);
      Check("4 A close through breaks it", ZoneText(engine), "live 1, touched 0, broken 1, support 0.0-0.0, resistance 110.0-110.2");
      Check("5 Zone events: 2 created, 1 touched + 1 broken", StringFormat("%d, %d", created.count, touched.count), "2, 2");

      SStructureSnapshot history;
      history.Reset();
      MakeSwing(history.recentSwings[0], SWING_TYPE_LOW, 101.0, 5);
      MakeSwing(history.recentSwings[1], SWING_TYPE_LOW, 103.0, 4);
      history.recentSwings[1].isBroken = true;
      MakeSwing(history.recentSwings[2], SWING_TYPE_LOW, 100.0, 3);
      history.recentSwingsCount = 3;
      history.latestSwingLow = history.recentSwings[0];
      CZoneEngine restarted;
      MakeMarket(m, 20, 106.0, 104.0, 105.0, 100);
      restarted.ProcessZones(m, history, liquidity);
      Check("6 After a restart, earlier unbroken swings return and broken ones do not", ZoneText(restarted),
            "live 2, touched 0, broken 0, support 100.8-101.0, resistance 0.0-0.0");

      // 600 short-lived zones must not push out one old zone that still holds (the buffer has 500 slots)
      CZoneEngine busy;
      SStructureSnapshot s;
      s.Reset();
      MakeSwing(s.latestSwingLow, SWING_TYPE_LOW, 50.0, 1);
      for(int i = 0; i < 600; i++)
      {
         MakeSwing(s.latestSwingHigh, SWING_TYPE_HIGH, 110.0, i + 1);
         MakeMarket(m, 2 * i, 106.0, 104.0, 105.0, 100);
         busy.ProcessZones(m, s, liquidity);
         MakeMarket(m, 2 * i + 1, 112.0, 104.0, 111.0, 100);
         busy.ProcessZones(m, s, liquidity);
      }
      Check("6b An old zone survives hundreds of broken ones", StringFormat("live %d, support %.1f", busy.GetSnapshot().activeZonesCount, busy.GetSnapshot().nearestSupport.upperPrice), "live 1, support 50.0");
   }

   static string VolumeText(CVolumeEngine &engine)
   {
      SVolumeSnapshot v = engine.GetSnapshot();
      return StringFormat("last %d, average %.0f, ratio %.1f, state %d, day %.0f, seq %d", (int)v.currentTickVolume, v.rollingAverageVolume,
                          v.relativeVolume, (int)v.volumeState, v.dailyVolume, (int)v.sequenceNumber);
   }

   static void TestVolume()
   {
      CEventBus bus;
      CEventCounter spikes;
      bus.Subscribe(EVENT_MKT_VOLUME_PROFILE, (IEventListener*)GetPointer(spikes));
      CVolumeEngine engine;
      engine.Initialize(NULL, GetPointer(bus));
      SMarketContext c;
      c.Reset();
      for(int i = 0; i < 20; i++)
         for(int tick = 0; tick < 5; tick++)
         {
            MakeMarket(c.marketData, i, 101.0, 99.0, 100.0, 100);
            engine.ProcessVolume(c);
         }
      Check("7 Volume counts each closed candle once", VolumeText(engine), "last 100, average 100, ratio 1.0, state 0, day 2000, seq 20");

      MakeMarket(c.marketData, 20, 101.0, 99.0, 100.0, 300);
      engine.ProcessVolume(c);
      Check("8 Spike of 3x is measured against the candles before it", VolumeText(engine), "last 300, average 100, ratio 3.0, state 1, day 2300, seq 21");
      Check("9 One spike event", IntegerToString(spikes.count), "1");

      MakeMarket(c.marketData, 21, 101.0, 99.0, 100.0, 22);
      engine.ProcessVolume(c);
      Check("10 Low volume is a dry-up; average now includes the spike", VolumeText(engine), "last 22, average 110, ratio 0.2, state 4, day 2322, seq 22");
   }

   static string Pressure(ENUM_TREND_TYPE trend, ENUM_VOLUME_STATE state)
   {
      SMarketContext c;
      c.Reset();
      MakeMarket(c.marketData, 0, 101.0, 99.0, 100.0, 100);
      c.structure.externalTrend = trend;
      c.volume.volumeState = state;
      COrderFlowEngine engine;
      engine.ProcessOrderFlow(c);
      SOrderFlowSnapshot s = engine.GetSnapshot();
      return StringFormat("%.0f/%.0f/%.2f ", s.buyingPressure, s.sellingPressure, s.pressureBalance);
   }

   static void TestOrderFlow()
   {
      Check("11 Pressure estimate mirrors between up and down",
            Pressure(TREND_BULLISH, VOLUME_STATE_NORMAL) + Pressure(TREND_BEARISH, VOLUME_STATE_NORMAL) + Pressure(TREND_NEUTRAL, VOLUME_STATE_NORMAL),
            "60/40/0.60 40/60/0.40 50/50/0.50 ");
      Check("12 A spike strengthens the trend side, never flips it",
            Pressure(TREND_BULLISH, VOLUME_STATE_SPIKE) + Pressure(TREND_BEARISH, VOLUME_STATE_SPIKE) + Pressure(TREND_NEUTRAL, VOLUME_STATE_SPIKE),
            "78/22/0.78 22/78/0.22 50/50/0.50 ");
   }

   static void TestFeaturesAndDecision()
   {
      SMarketContext c;
      c.Reset();
      MakeMarket(c.marketData, 0, 101.0, 99.0, 100.0, 100);
      c.structure.trendStrength = 100.0;
      c.liquidity.liquidityQualityScore = 50.0;
      c.volume.relativeVolume = 10.0;
      c.orderFlow.buyingPressure = 75.0;
      CFeatureEngine features;
      features.ProcessFeatures(c);
      SFeatureSnapshot f = features.GetSnapshot();
      Check("13 Features scale to the -1..1 range", StringFormat("%.2f %.2f %.2f %.2f", f.trendStrength.normalizedValue, f.liquidityScore.normalizedValue,
            f.relativeVolume.normalizedValue, f.buyingPressure.normalizedValue), "1.00 0.00 1.00 0.50");

      // Scores 100, 50, 56, 100: mean 76.5, standard deviation 23.60, agreement 100 - 2 x 23.60
      Check("14a Strong downtrend, average volume, busiest session", Decide(100.0, 1.0, 22.0, 78.0, SESSION_MKT_OVERLAP_LDN_NY),
            StringFormat("100/50/56/100 overall 76.5, agreement 52.8, result %d", (int)RECOMMEND_FAVORABLE));
      Check("14b The same uptrend scores the same", Decide(100.0, 1.0, 78.0, 22.0, SESSION_MKT_OVERLAP_LDN_NY), Decide(100.0, 1.0, 22.0, 78.0, SESSION_MKT_OVERLAP_LDN_NY));
      Check("14c Scores that agree give high confluence", Decide(100.0, 1.6, 78.0, 22.0, SESSION_MKT_OVERLAP_LDN_NY),
            StringFormat("100/80/56/100 overall 84.0, agreement 63.8, result %d", (int)RECOMMEND_HIGH_CONFLUENCE));
      Check("14d Quiet range in the quietest session", Decide(0.0, 0.5, 50.0, 50.0, SESSION_MKT_SYDNEY),
            StringFormat("0/25/0/30 overall 13.8, agreement 72.3, result %d", (int)RECOMMEND_UNFAVORABLE));

      string sessions = "";
      ENUM_MARKET_SESSION order[6] = {SESSION_MKT_UNKNOWN, SESSION_MKT_SYDNEY, SESSION_MKT_ASIAN, SESSION_MKT_LONDON, SESSION_MKT_NEWYORK, SESSION_MKT_OVERLAP_LDN_NY};
      for(int i = 0; i < 6; i++)
         sessions += DoubleToString(CFeatureExtractor::SessionActivity(order[i]), 0) + " ";
      Check("14e Sessions rank by activity, not by list position", sessions, "25 30 40 50 55 100 ");

      static SMarketContext source;
      source.Reset();
      string shares = "";
      CFeatureConfiguration settings;
      SFeatureSnapshot extracted;
      for(int i = 0; i < 3; i++)
      {
         if(i >= 1) source.structure.externalTrend = TREND_NEUTRAL;
         if(i == 2)
         {
            source.liquidity.timestamp = 1; source.zones.timestamp = 1; source.session.timestamp = 1;
            source.volume.timestamp = 1;    source.orderFlow.timestamp = 1; source.state.timestamp = 1;
         }
         CFeatureExtractor::Extract(source, extracted, settings);
         shares += StringFormat("%.0f/%.0f/%.0f ", extracted.trendStrength.confidence, extracted.overallConfidence, CConfidenceEngine::CalculateConfidence(extracted));
      }
      Check("14f Confidence is the share of modules that delivered data", shares, "0/0/0 100/14/20 100/100/100 ");
   }

   /// @brief Runs one market through Feature and Decision. Liquidity is 90 to show that it is not counted.
   static string Decide(double strength, double volume, double buying, double selling, ENUM_MARKET_SESSION session)
   {
      SMarketContext c;
      c.Reset();
      MakeMarket(c.marketData, 0, 101.0, 99.0, 100.0, 100);
      c.structure.externalTrend = (strength > 0.0) ? TREND_BULLISH : TREND_NEUTRAL;
      c.structure.trendStrength = strength;
      c.liquidity.liquidityQualityScore = 90.0;
      c.volume.relativeVolume = volume;
      c.orderFlow.buyingPressure = buying;
      c.orderFlow.sellingPressure = selling;
      c.session.currentSession = session;
      CFeatureEngine features;
      features.ProcessFeatures(c);
      CDecisionEngine decisions;
      decisions.ProcessDecision(features.GetSnapshot());
      SDecisionSnapshot d = decisions.GetSnapshot();
      return StringFormat("%.0f/%.0f/%.0f/%.0f overall %.1f, agreement %.1f, result %d", d.trendScore, d.volumeScore, d.orderFlowScore, d.sessionScore,
                          d.overallScore, d.confluenceScore, (int)d.recommendation);
   }

   static void TestContext()
   {
      CContextEngine *engine = new CContextEngine();
      SMarketContext in;
      in.Reset();
      ulong firstId = 0;
      for(int i = 0; i < 2; i++)
      {
         MakeMarket(in.marketData, i, 101.0, 99.0, 100.0 + i, 100);
         in.volume.relativeVolume = 2.5;
         in.zones.activeZonesCount = 7;
         engine.UpdateContext(in.marketData, in.structure, in.liquidity, in.zones, in.session, in.state, in.volume, in.orderFlow,
                              in.features, in.decisions, in.orderBlocks, in.fairValueGaps);
         if(i == 0) firstId = engine.GetContext().contextId;
      }
      SMarketContext out = engine.GetContext();
      Check("15 Context carries every part and links to the one before",
            StringFormat("bid %.0f, ratio %.1f, zones %d, seq %d, stored %d, linked %d", out.marketData.bid, out.volume.relativeVolume, out.zones.activeZonesCount,
                         (int)out.sequenceNumber, engine.Cache().Size(), (int)(out.parentId == firstId && firstId != 0)),
            "bid 101, ratio 2.5, zones 7, seq 2, stored 2, linked 1");
      delete engine;
   }

   static string LiquidityText(CLiquidityEngine &engine)
   {
      SLiquiditySnapshot s = engine.GetSnapshot();
      string direction = (s.sweepDirection == SWEEP_BEARISH ? "down" : (s.sweepDirection == SWEEP_BULLISH ? "up" : "none"));
      return StringFormat("active %d, swept %d, recent %s, last sweep %.1f, score %.0f, above %.1f, below %.1f", s.activePoolsCount, s.sweptPoolsCount,
                          direction, s.latestSweep.sweepPrice, s.liquidityQualityScore, s.nearestBSL.priceLevel, s.nearestSSL.priceLevel);
   }

   static void TestLiquidity()
   {
      CEventBus bus;
      CEventCounter created, sweeps;
      bus.Subscribe(EVENT_MKT_ZONE_CREATED, (IEventListener*)GetPointer(created));
      bus.Subscribe(EVENT_MKT_LIQUIDITY_SWEEP, (IEventListener*)GetPointer(sweeps));
      CLiquidityEngine engine;
      engine.Initialize(NULL, GetPointer(bus));
      SStructureSnapshot s;
      s.Reset();
      SMarketDataSnapshot m;
      MakeMarket(m, 9, 106.0, 104.0, 105.0, 100);
      engine.ProcessLiquidity(m, s); // Structure not ready yet
      MakeSwing(s.latestSwingHigh, SWING_TYPE_HIGH, 110.0, 1);
      MakeSwing(s.latestSwingLow, SWING_TYPE_LOW, 100.0, 2);

      MakeMarket(m, 10, 106.0, 104.0, 105.0, 100);
      m.currentCandle.high = 120.0; // Still forming: must not count
      m.currentCandle.close = 105.0;
      for(int tick = 0; tick < 50; tick++) engine.ProcessLiquidity(m, s);
      Check("20 One level per swing, forming candle ignored", LiquidityText(engine), "active 2, swept 0, recent none, last sweep 0.0, score 0, above 110.0, below 100.0");

      MakeMarket(m, 11, 110.5, 105.0, 109.0, 100);
      for(int tick = 0; tick < 50; tick++) engine.ProcessLiquidity(m, s);
      Check("21 Wick through and close back is one sweep", LiquidityText(engine), "active 1, swept 1, recent down, last sweep 110.5, score 10, above 0.0, below 100.0");

      MakeMarket(m, 12, 105.0, 98.0, 99.0, 100);
      engine.ProcessLiquidity(m, s);
      Check("22 A close beyond breaks the level, no sweep", LiquidityText(engine), "active 0, swept 1, recent down, last sweep 110.5, score 10, above 0.0, below 0.0");
      Check("23 Events: 2 levels, 1 sweep", StringFormat("%d, %d", created.count, sweeps.count), "2, 1");

      string recent = "";
      for(int i = 13; i <= 23; i++)
      {
         MakeMarket(m, i, 105.0, 104.0, 104.5, 100);
         engine.ProcessLiquidity(m, s);
         if(i >= 22) recent += (engine.GetSnapshot().sweepDirection == SWEEP_NONE ? "none " : "down ");
      }
      Check("24 A sweep stops counting after 12 candles but stays on record", recent + DoubleToString(engine.GetSnapshot().latestSweep.sweepPrice, 1), "down none 110.5");

      CEventBus bus2;
      CEventCounter sweeps2;
      bus2.Subscribe(EVENT_MKT_LIQUIDITY_SWEEP, (IEventListener*)GetPointer(sweeps2));
      CLiquidityEngine stacked;
      stacked.Initialize(NULL, GetPointer(bus2));
      s.Reset();
      MakeSwing(s.recentSwings[2], SWING_TYPE_HIGH, 114.0, 1);
      MakeSwing(s.recentSwings[1], SWING_TYPE_HIGH, 112.0, 3);
      MakeSwing(s.recentSwings[0], SWING_TYPE_HIGH, 110.0, 5);
      s.recentSwingsCount = 3;
      s.latestSwingHigh = s.recentSwings[0];
      MakeMarket(m, 11, 115.0, 105.0, 109.0, 100);
      stacked.ProcessLiquidity(m, s);
      Check("25 One candle through three levels is one sweep event", LiquidityText(stacked) + StringFormat(", events %d, depth %.0f", sweeps2.count, stacked.GetSnapshot().latestSweep.penetrationDepth),
            "active 0, swept 3, recent down, last sweep 115.0, score 30, above 0.0, below 0.0, events 1, depth 10");

      CLiquidityEngine equal;
      s.Reset();
      MakeSwing(s.latestSwingLow, SWING_TYPE_LOW, 100.0, 1);
      MakeMarket(m, 10, 106.0, 104.0, 105.0, 100);
      equal.ProcessLiquidity(m, s);
      MakeSwing(s.latestSwingLow, SWING_TYPE_LOW, 100.2, 11);
      MakeMarket(m, 17, 106.0, 104.0, 105.0, 100);
      equal.ProcessLiquidity(m, s);
      SLiquiditySnapshot e = equal.GetSnapshot();
      Check("26 Equal lows strengthen one level instead of adding a second", StringFormat("active %d, equal lows %.1f, touches %d", e.activePoolsCount, e.latestEQL.priceLevel, e.latestEQL.touchCount),
            "active 1, equal lows 100.0, touches 2");
   }

   /// @brief Closed candle for the FVG and Order Block tests. `flip` turns the chart upside down around 100.
   static void SetCandle(SMarketContext &c, int index, double open, double high, double low, double close, bool flip = false)
   {
      MakeMarket(c.marketData, index, flip ? 200.0 - low : high, flip ? 200.0 - high : low, flip ? 200.0 - close : close, 100);
      c.marketData.previousCandle.open = flip ? 200.0 - open : open;
      c.structure.barsProcessed = 1000;
   }

   static string GapText(CFVGEngine &engine)
   {
      SFVGSnapshot s = engine.GetSnapshot();
      return StringFormat("open %d, %.1f-%.1f, strength %.0f, filled %.0f%%, visits %d, found %d, done %d, expired %d", s.activeGapsCount, s.activeGaps[0].lowerPrice,
                          s.activeGaps[0].upperPrice, s.activeGaps[0].strength, s.activeGaps[0].fillPercentage, s.activeGaps[0].touchCount,
                          engine.Statistics().TotalDetected(), engine.Statistics().TotalFilled(), engine.Statistics().TotalExpired());
   }

   /// @brief Three candles with a gap from 101 to 102. Range before the gap is 2, so strength is 50.
   static void MakeGap(CFVGEngine &engine, SMarketContext &c, bool flip, double thirdLow = 102.0)
   {
      SetCandle(c, 0, 100.0, 101.0, 99.0, 100.5, flip);
      engine.ProcessFVGs(c);
      SetCandle(c, 1, 100.9, 104.0, 100.8, 103.8, flip);
      engine.ProcessFVGs(c);
      SetCandle(c, 2, 103.8, 105.0, thirdLow, 104.5, flip);
      c.marketData.currentCandle.low  = 90.0; // Still forming: must not fill the gap
      c.marketData.currentCandle.high = 110.0;
      engine.ProcessFVGs(c);
   }

   static void TestFVG()
   {
      CEventBus bus;
      CEventCounter created;
      bus.Subscribe(EVENT_MKT_ZONE_CREATED, (IEventListener*)GetPointer(created));
      static SMarketContext c;
      c.Reset();
      CFVGEngine *engine = new CFVGEngine();
      engine.Initialize(NULL, GetPointer(bus));
      MakeGap(engine, c, false);
      for(int tick = 0; tick < 50; tick++) engine.ProcessFVGs(c);
      Check("27 One gap per pattern, however many ticks arrive", GapText(engine) + StringFormat(", events %d", created.count),
            "open 1, 101.0-102.0, strength 50, filled 0%, visits 0, found 1, done 0, expired 0, events 1");

      double lows[4] = {101.5, 101.7, 103.0, 101.4};
      for(int i = 0; i < 4; i++)
      {
         SetCandle(c, 3 + i, 104.0, 105.0, lows[i], 104.0);
         for(int tick = 0; tick < 5; tick++) engine.ProcessFVGs(c);
      }
      Check("28 Two visits are counted once each, deepest fill is kept", GapText(engine) + StringFormat(", state %d", (int)engine.GetSnapshot().activeGaps[0].lifecycleState),
            StringFormat("open 1, 101.0-102.0, strength 50, filled 60%%, visits 2, found 1, done 0, expired 0, state %d", (int)FVG_STATE_PARTIALLY_FILLED));

      SetCandle(c, 7, 104.0, 105.0, 101.0, 104.0);
      engine.ProcessFVGs(c);
      Check("29 A gap filled to its far edge is finished", GapText(engine), "open 0, 0.0-0.0, strength 0, filled 0%, visits 0, found 1, done 1, expired 0");
      delete engine;

      engine = new CFVGEngine();
      c.Reset();
      MakeGap(engine, c, true);
      Check("30 A falling gap mirrors a rising one", GapText(engine) + StringFormat(", bearish %d", (int)(engine.GetSnapshot().activeGaps[0].direction == FVG_BEARISH)),
            "open 1, 98.0-99.0, strength 50, filled 0%, visits 0, found 1, done 0, expired 0, bearish 1");
      delete engine;

      engine = new CFVGEngine();
      c.Reset();
      MakeGap(engine, c, false);
      for(int i = 3; i < 502; i++)
      {
         SetCandle(c, i, 104.0, 105.0, 103.0, 104.0);
         engine.ProcessFVGs(c);
      }
      int before = engine.GetSnapshot().activeGapsCount;
      SetCandle(c, 502, 104.0, 105.0, 103.0, 104.0);
      engine.ProcessFVGs(c);
      Check("31 An unfilled gap is dropped after 500 candles", StringFormat("%d then %d, expired %d", before, engine.GetSnapshot().activeGapsCount, engine.Statistics().TotalExpired()), "1 then 0, expired 1");
      delete engine;

      string sizes = "";
      double thirdLows[2] = {101.09, 101.10};
      for(int i = 0; i < 2; i++)
      {
         engine = new CFVGEngine();
         c.Reset();
         MakeGap(engine, c, false, thirdLows[i]);
         sizes += IntegerToString(engine.GetSnapshot().activeGapsCount) + " ";
         delete engine;
      }
      Check("32 Minimum size is 10 points: 9 is ignored, 10 counts", sizes, "0 1 ");

      engine = new CFVGEngine();
      c.Reset();
      SetCandle(c, 0, 100.0, 101.0, 99.0, 100.5);
      engine.ProcessFVGs(c);
      SetCandle(c, 600, 103.0, 104.0, 102.8, 103.8); // Two days later
      engine.ProcessFVGs(c);
      SetCandle(c, 601, 103.8, 105.0, 103.0, 104.5);
      engine.ProcessFVGs(c);
      Check("33 A jump over a market close is not a gap", IntegerToString(engine.GetSnapshot().activeGapsCount), "0");
      delete engine;
   }

   static string BlockText(COrderBlockEngine &engine)
   {
      SOrderBlockSnapshot s = engine.GetSnapshot();
      return StringFormat("standing %d, %.1f-%.1f, candle %d, strength %.0f, fresh %.0f, visits %d | found %d, used %d, broken %d, expired %d", s.activeBlocksCount,
                          s.activeBlocks[0].lowerPrice, s.activeBlocks[0].upperPrice, s.activeBlocksCount > 0 ? (int)(s.activeBlocks[0].creationTime - 1700006400) / 300 : -1,
                          s.activeBlocks[0].strength, s.activeBlocks[0].freshness, s.activeBlocks[0].retestCount, engine.Statistics().TotalDetected(),
                          engine.Statistics().TotalMitigated(), engine.Statistics().TotalInvalidated(), engine.Statistics().TotalExpired());
   }

   /// @brief High at candle 0, last down candle at 2, lowest low at 3, close above the high at 5.
   static void MakeBlock(COrderBlockEngine &engine, SMarketContext &c, bool flip, double breakOpen = 101.9)
   {
      c.Reset();
      double k[6][4] = {{102.0, 103.0, 101.5, 102.5}, {102.5, 102.6, 100.8, 101.0}, {101.0, 101.2, 99.5, 100.0},
                        {100.0, 100.5, 99.4, 100.4}, {100.4, 102.0, 100.3, 101.9}, {101.9, 104.0, 101.8, 103.8}};
      k[5][0] = breakOpen;
      for(int i = 0; i < 6; i++)
      {
         SetCandle(c, i, k[i][0], k[i][1], k[i][2], k[i][3], flip);
         if(i == 5 && !flip)
         {
            c.structure.recentBOSCount = 1;
            c.structure.recentBOS[0].type = BREAK_BOS_BULLISH;
            c.structure.recentBOS[0].time = c.marketData.previousCandle.time;
            c.structure.recentBOS[0].brokenSwingPrice = 103.0;
         }
         if(i == 5 && flip)
         {
            c.structure.recentCHOCHCount = 1;
            c.structure.recentCHOCH[0].type = BREAK_CHOCH_BEARISH;
            c.structure.recentCHOCH[0].time = c.marketData.previousCandle.time;
            c.structure.recentCHOCH[0].brokenSwingPrice = 97.0;
         }
         for(int tick = 0; tick < 5; tick++) engine.ProcessOrderBlocks(c);
      }
   }

   static void NextCandle(COrderBlockEngine &engine, SMarketContext &c, int index, double low, double close)
   {
      SetCandle(c, index, 103.0, 104.5, low, close);
      for(int tick = 0; tick < 5; tick++) engine.ProcessOrderBlocks(c);
   }

   static void TestOrderBlocks()
   {
      CEventBus bus;
      CEventCounter created;
      bus.Subscribe(EVENT_MKT_ZONE_CREATED, (IEventListener*)GetPointer(created));
      static SMarketContext c;
      COrderBlockEngine *engine = new COrderBlockEngine();
      engine.Initialize(NULL, GetPointer(bus));
      MakeBlock(engine, c, false);
      // Largest body 1.9, average range before the move 5.0 / 3: 50 x 1.9 / 1.667 = 57
      Check("34 A break marks the last opposite candle, once", BlockText(engine) + StringFormat(", events %d", created.count),
            "standing 1, 99.4-101.2, candle 2, strength 57, fresh 100, visits 0 | found 1, used 0, broken 0, expired 0, events 1");

      NextCandle(engine, c, 6, 102.0, 103.0);
      NextCandle(engine, c, 7, 101.0, 103.0);
      NextCandle(engine, c, 8, 101.1, 103.0);
      Check("35 Staying inside for two candles is one visit", BlockText(engine),
            "standing 1, 99.4-101.2, candle 2, strength 57, fresh 67, visits 1 | found 1, used 0, broken 0, expired 0");
      NextCandle(engine, c, 9, 100.3, 103.0);
      Check("36 Reaching the middle uses the block up", BlockText(engine), "standing 0, 0.0-0.0, candle -1, strength 0, fresh 0, visits 0 | found 1, used 1, broken 0, expired 0");
      delete engine;

      engine = new COrderBlockEngine();
      MakeBlock(engine, c, false);
      NextCandle(engine, c, 6, 99.0, 99.3);
      Check("37 A close through breaks it, which is not the same as used", BlockText(engine), "standing 0, 0.0-0.0, candle -1, strength 0, fresh 0, visits 0 | found 1, used 0, broken 1, expired 0");
      delete engine;

      engine = new COrderBlockEngine();
      MakeBlock(engine, c, false);
      for(int i = 6; i < 11; i++)
         NextCandle(engine, c, i, (i % 2 == 0) ? 101.0 : 102.0, 103.0);
      Check("38 The third shallow visit ends it", BlockText(engine), "standing 0, 0.0-0.0, candle -1, strength 0, fresh 0, visits 0 | found 1, used 0, broken 0, expired 1");
      delete engine;

      engine = new COrderBlockEngine();
      MakeBlock(engine, c, true);
      Check("39 A falling CHOCH mirrors a rising BOS", BlockText(engine) + StringFormat(", bearish %d", (int)(engine.GetSnapshot().activeBlocks[0].direction == ORDERBLOCK_BEARISH)),
            "standing 1, 98.8-100.6, candle 2, strength 57, fresh 100, visits 0 | found 1, used 0, broken 0, expired 0, bearish 1");
      delete engine;

      engine = new COrderBlockEngine();
      MakeBlock(engine, c, false, 103.0); // Largest body is now 1.5: strength 45
      Check("40 A weak move away makes no block", BlockText(engine), "standing 0, 0.0-0.0, candle -1, strength 0, fresh 0, visits 0 | found 0, used 0, broken 0, expired 0");
      delete engine;
   }

   static string ActivityText(CActivityGuide &guide)
   {
      SActivityReading r = guide.GetReading();
      return StringFormat("%s %.1f = %.0f/%.0f/%.0f/%.0f", CActivityGuide::LevelName(r.level), r.score, r.trendScore, r.volumeScore, r.orderFlowScore, r.sessionScore);
   }

   static void TestActivityGuide()
   {
      static SMarketContext c;
      c.Reset();
      CActivityGuide *guide = new CActivityGuide();
      guide.Initialize();
      MakeMarket(c.marketData, 0, 101.0, 99.0, 100.0, 100);
      guide.Update(c);
      Check("41 No reading before structure is ready", CActivityGuide::LevelName(guide.GetReading().level), "WAITING FOR DATA");

      c.structure.barsProcessed = 1000;
      c.structure.externalTrend = TREND_BEARISH;
      c.structure.trendStrength = 100.0;
      c.session.currentSession  = SESSION_MKT_OVERLAP_LDN_NY;
      for(int i = 1; i <= 20; i++)
      {
         MakeMarket(c.marketData, i, 101.0, 99.0, 100.0, 100);
         guide.Update(c);
      }
      // Order flow is 40 against 60 in a downtrend, so 20
      Check("42 Strong trend in the busiest session is active", ActivityText(guide), "ACTIVE 67.5 = 100/50/20/100");

      c.session.currentSession = SESSION_MKT_UNKNOWN;
      for(int tick = 0; tick < 5; tick++) guide.Update(c);
      Check("43 The reading changes only when a candle closes", ActivityText(guide), "ACTIVE 67.5 = 100/50/20/100");

      c.structure.externalTrend = TREND_NEUTRAL;
      c.structure.trendStrength = 0.0;
      MakeMarket(c.marketData, 21, 101.0, 99.0, 100.0, 30);
      guide.Update(c);
      Check("44 A range on low volume outside all sessions is quiet", ActivityText(guide), "QUIET 10.0 = 0/15/0/25");
      Check("45 The guide leaves the shared context alone", StringFormat("%.1f %.1f %.1f", c.volume.relativeVolume, c.orderFlow.buyingPressure, c.decisions.overallScore), "1.0 0.0 0.0");

      MakeMarket(c.marketData, 22, 101.0, 99.0, 100.0, 60);
      c.marketData.symbol = "NO_SUCH_SYMBOL"; // Stands for history that is not loaded yet
      guide.Update(c);
      string before = ActivityText(guide);
      c.marketData.symbol = "";
      guide.Update(c);
      Check("47 A candle is retried when its history was not ready", before + " then " + ActivityText(guide), "QUIET 10.0 = 0/15/0/25 then QUIET 14.0 = 0/31/0/25");
      delete guide;

      ENUM_TIMEFRAMES frames[] = {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30, PERIOD_H1, PERIOD_H4, PERIOD_D1};
      string supported = "";
      for(int i = 0; i < ArraySize(frames); i++)
         if(CActivityGuide::IsSupportedTimeframe(frames[i])) supported += StringSubstr(EnumToString(frames[i]), 7) + " ";
      Check("46 Only the timeframes that passed are supported", supported, "M5 M15 ");
   }

   /// @brief Candle `index` for a rising move, or its mirror image around 100.
   static void RangeCandle(CDealingRangeEngine &engine, SMarketContext &c, int index, bool mirror, double high, double low, double close)
   {
      if(mirror) MakeMarket(c.marketData, index, 200.0 - low, 200.0 - high, 200.0 - close, 100);
      else       MakeMarket(c.marketData, index, high, low, close, 100);
      c.structure.barsProcessed = index + 1;
      if(index == 4) // This candle closes through the swing at 110
      {
         c.structure.latestCHOCH.type             = mirror ? BREAK_CHOCH_BEARISH : BREAK_CHOCH_BULLISH;
         c.structure.latestCHOCH.time             = c.marketData.previousCandle.time;
         c.structure.latestCHOCH.brokenSwingPrice = mirror ? 90.0 : 110.0;
      }
      engine.ProcessDealingRange(c);
   }

   static void MakeRange(CDealingRangeEngine &engine, SMarketContext &c, bool mirror)
   {
      c.Reset();
      RangeCandle(engine, c, 0, mirror, 105.0,  95.0, 104.0); // Lower than the start, but before the swing
      RangeCandle(engine, c, 1, mirror, 110.0, 103.0, 106.0); // The swing
      RangeCandle(engine, c, 2, mirror, 107.0, 100.0, 102.0); // The start
      RangeCandle(engine, c, 3, mirror, 108.0, 101.0, 107.0);
      RangeCandle(engine, c, 4, mirror, 115.0, 106.0, 114.0); // The break
   }

   static string RangeText(CDealingRangeEngine &engine)
   {
      SDealingRange r = engine.GetRange();
      if(!r.isActive) return "none";
      return StringFormat("%s %.1f-%.1f, middle %.1f, OTE %.2f-%.2f, start %d", (r.direction == TREND_BULLISH ? "up" : "down"), r.low, r.high,
                          r.Equilibrium(), r.OTELower(), r.OTEUpper(), (int)((r.startTime - 1700006400) / 300));
   }

   static void TestDealingRange()
   {
      static SMarketContext c;
      CDealingRangeEngine *engine = new CDealingRangeEngine();
      MakeRange(engine, c, false);
      Check("48 A break sets the range from its turning point", RangeText(engine), "up 100.0-115.0, middle 107.5, OTE 103.15-105.73, start 2");

      RangeCandle(engine, c, 5, false, 120.0, 113.0, 119.0);
      Check("49 A new high stretches the range", RangeText(engine), "up 100.0-120.0, middle 110.0, OTE 104.20-107.64, start 2");

      SDealingRange r = engine.GetRange();
      double prices[] = {99.0, 100.0, 105.0, 110.0, 115.0, 120.0, 121.0};
      string areas = "";
      for(int i = 0; i < ArraySize(prices); i++)
         areas += StringFormat("%.0f:%d:%.0f%s ", prices[i], (int)r.AreaOf(prices[i]), r.PositionPercent(prices[i]), (r.IsInOTE(prices[i]) ? "*" : ""));
      Check("50 Discount is the lower half, premium the upper", areas, "99:1:-5 100:2:0 105:2:25* 110:3:50 115:4:75 120:4:100 121:5:105 ");

      RangeCandle(engine, c, 6, false, 118.0, 98.0, 101.0);
      Check("51 A wick through the start keeps the range", RangeText(engine), "up 100.0-120.0, middle 110.0, OTE 104.20-107.64, start 2");
      RangeCandle(engine, c, 7, false, 102.0, 97.0, 99.0);
      string closed = RangeText(engine);
      RangeCandle(engine, c, 8, false, 106.0, 99.0, 105.0);
      Check("52 A close through the start ends it for good", closed + ", then " + RangeText(engine), "none, then none");
      delete engine;

      engine = new CDealingRangeEngine();
      MakeRange(engine, c, true);
      Check("53 A falling break mirrors a rising one", RangeText(engine), "down 85.0-100.0, middle 92.5, OTE 94.27-96.85, start 2");
      delete engine;
   }

   /// @brief Feeds one M5 candle per letter (Q, N, A or ? for unknown), three ticks each. Returns the candles that alerted.
   static string AlertText(int waitMinutes, const string levels)
   {
      CActivityAlert alert;
      alert.Initialize(waitMinutes);
      string fired = "";
      for(int i = 0; i < StringLen(levels); i++)
      {
         SActivityReading r;
         r.Reset();
         ushort letter = StringGetCharacter(levels, i);
         r.level      = (letter == 'A') ? ACTIVITY_ACTIVE : (letter == 'N') ? ACTIVITY_NORMAL : (letter == 'Q') ? ACTIVITY_QUIET : ACTIVITY_UNKNOWN;
         r.candleTime = (datetime)(1700006400 + i * 300);
         for(int tick = 0; tick < 3; tick++)
            if(alert.IsDue(r)) fired += IntegerToString(i) + " ";
      }
      return fired;
   }

   static void TestActivityAlert()
   {
      Check("54 One alert per change to ACTIVE", AlertText(0, "NAAANAQA"), "1 5 7 ");
      Check("55 Loading while already ACTIVE stays silent", AlertText(0, "??AAANA"), "6 ");
      Check("56 No second alert within the waiting time", AlertText(15, "NANANANA"), "1 5 ");
      SActivityReading r;
      r.Reset();
      r.score = 55.98;
      Check("57 The message names the chart and gives no direction", CActivityAlert::Message("XAUUSD.pc", PERIOD_M5, r),
            "SENTINEL: XAUUSD.pc M5 turned ACTIVE (score 56). Price may move more than usual, in either direction. Not a buy or sell signal.");
      Check("58 Alerts are for gold only", StringFormat("%d %d %d", (int)CActivityGuide::IsSupportedSymbol("XAUUSD.pc"), (int)CActivityGuide::IsSupportedSymbol("EURUSD"), (int)CActivityGuide::IsSupportedSymbol("MSFT")), "1 0 0");
   }

   static void TestEventQueue()
   {
      CEventBus bus;
      CEventOrder order;
      bus.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(order));
      SSentinelEvent event;
      event.type = EVENT_MKT_TICK;
      for(int i = 1; i <= 3; i++)
      {
         event.entityId = i;
         bus.QueueEvent(event);
      }
      bus.ProcessQueue();
      bus.ProcessQueue();
      Check("59 Every queued event arrives once, oldest first", order.ids, "1 2 3 ");
   }

   static void TestSessionTimes()
   {
      CSessionConfiguration config; // Broker time GMT+2
      string text = "";
      int hours[] = {1, 5, 12, 17, 20, 23};
      for(int i = 0; i < ArraySize(hours); i++)
      {
         datetime time  = D'2026.08.05 00:30' + hours[i] * 3600;
         datetime start = CSessionDetector::SessionStart(time, config);
         text += StringFormat("%s %s-%s; ", CSessionDetector::SessionName(CSessionDetector::DetectSession(time, config)),
                              (start > 0 ? TimeToString(start, TIME_MINUTES) : ""), (start > 0 ? TimeToString(CSessionDetector::SessionEnd(time, config), TIME_MINUTES) : ""));
      }
      Check("60 Each session has its real start and end", text,
            "Sydney 00:00-02:00; Asian 02:00-10:00; London 10:00-15:00; London + New York 15:00-18:00; New York 18:00-23:00; None -; ");
   }

   static void TestVolatility()
   {
      CMarketStateConfiguration config;
      double ratios[] = {0.0, 0.5, 0.51, 1.0, 1.49, 1.5};
      string text = "";
      for(int i = 0; i < ArraySize(ratios); i++)
         text += IntegerToString((int)CMarketStateAnalyzer::AnalyzeVolatility(ratios[i], config)) + " ";
      Check("61 Volatility is rated on candle size (0 low, 1 normal, 2 high)", text, "1 0 1 1 1 2 ");
   }

   static string ConfluenceText(const SMarketContext &c)
   {
      CConfluenceEngine *engine = new CConfluenceEngine();
      SConfluenceSnapshot s;
      s.Reset();
      bool ok = engine.Evaluate(c, s);
      delete engine;
      return StringFormat("%d: %.3f from %d, for %d, against %d", (int)ok, s.overallConfluenceScore, s.evidenceCount, s.supportingFactors, s.conflictingFactors);
   }

   static void TestConfluence()
   {
      static SMarketContext c;
      c.Reset();
      c.timestamp = D'2026.08.05 12:00';
      c.session.currentSession   = SESSION_MKT_LONDON;
      c.volume.relativeVolume    = 3.0;
      c.state.currentState       = STATE_ENV_TRENDING_BULLISH;
      c.orderFlow.buyingPressure = 90.0;
      Check("62 Session, volume, market state and order flow give no direction", ConfluenceText(c), "1: 0.000 from 0, for 0, against 0");

      // Structure 1.0 x 0.8 down, liquidity 0.9 x 0.5 up: (0.45 - 0.80) / 1.25
      c.structure.externalTrend  = TREND_BEARISH;
      c.structure.trendStrength  = 80.0;
      c.liquidity.sweepDirection = SWEEP_BULLISH;
      c.liquidity.sweepStrength  = 50.0;
      Check("63 Evidence is weighted by its measured strength", ConfluenceText(c), "1: -0.280 from 2, for 1, against 1");

      // Order blocks 3 against 1: confidence 0.5, weight 0.85
      c.structure.externalTrend  = TREND_NEUTRAL;
      c.liquidity.sweepDirection = SWEEP_NONE;
      c.orderBlocks.activeBlocksCount = 4;
      c.orderBlocks.activeBlocks[0].direction = ORDERBLOCK_BEARISH;
      for(int i = 1; i < 4; i++)
         c.orderBlocks.activeBlocks[i].direction = ORDERBLOCK_BULLISH;
      Check("64 The clearer side counts, balanced structure does not", ConfluenceText(c), "1: 1.000 from 1, for 1, against 0");
   }

   static string ChecklistText(const SMarketContext &c)
   {
      SICTConditionResult conditions[ICT_CONDITION_COUNT];
      CICTChecklist::EvaluateChecklist(c, conditions);
      string text = "";
      for(int i = 0; i < (int)ICT_CONDITION_COUNT; i++)
         text += conditions[i].satisfied ? "x" : "-";
      return text;
   }

   /// @brief Context in which all 8 conditions hold for a rising or falling trend.
   static void MakeSetup(SMarketContext &c, bool isUp)
   {
      c.Reset();
      c.timestamp = D'2026.08.05 12:00';
      c.structure.externalTrend    = isUp ? TREND_BULLISH : TREND_BEARISH;
      c.structure.latestCHOCH.type = isUp ? BREAK_CHOCH_BULLISH : BREAK_CHOCH_BEARISH;
      c.structure.latestCHOCH.time = c.timestamp - 600;
      c.structure.latestBOS.time   = c.timestamp - 1200;
      c.liquidity.sweepDirection   = isUp ? SWEEP_BULLISH : SWEEP_BEARISH;
      c.orderBlocks.activeBlocksCount = 1;
      c.orderBlocks.activeBlocks[0].direction = isUp ? ORDERBLOCK_BULLISH : ORDERBLOCK_BEARISH;
      c.fairValueGaps.activeGapsCount = 1;
      c.fairValueGaps.activeGaps[0].direction = isUp ? FVG_BULLISH : FVG_BEARISH;
      c.session.currentSession = SESSION_MKT_OVERLAP_LDN_NY;
      c.state.currentState     = isUp ? STATE_ENV_TRENDING_BULLISH : STATE_ENV_TRENDING_BEARISH;
      c.confluence.overallConfluenceScore = isUp ? 0.6 : -0.6;
      c.confluence.alignmentScore = 0.6;
      c.dealingRange.isActive  = true;
      c.dealingRange.direction = c.structure.externalTrend;
      c.dealingRange.low       = 100.0;
      c.dealingRange.high      = 120.0;
      c.marketData.bid         = isUp ? 105.0 : 115.0;
   }

   static void TestICTChecklist()
   {
      static SMarketContext c;
      MakeSetup(c, true);
      string up = ChecklistText(c);
      MakeSetup(c, false);
      Check("65 All 8 conditions, up and down", up + " " + ChecklistText(c), "xxxxxxxx xxxxxxxx");

      c.structure.latestBOS.time = c.timestamp - 300;
      string continued = ChecklistText(c);
      MakeSetup(c, false);
      ZeroMemory(c.structure.latestCHOCH);
      Check("66 A trend alone is not a structure shift, nor is one followed by a BOS", continued + " " + ChecklistText(c), "-xxxxxxx -xxxxxxx");

      MakeSetup(c, true);
      c.structure.externalTrend = TREND_BEARISH;
      string against = ChecklistText(c);
      c.structure.externalTrend = TREND_NEUTRAL;
      Check("67 Evidence for the other side, or no trend, does not count", against + " " + ChecklistText(c), "----xx-- ----xx--");
   }

   /// @brief Reference levels and candle size against the terminal's own values.
   static void TestHistoryOnChart()
   {
      datetime now = iTime(_Symbol, _Period, 0);
      if(iBars(_Symbol, PERIOD_D1) < 2 || iBars(_Symbol, PERIOD_W1) < 2 || iBars(_Symbol, PERIOD_MN1) < 2 || Bars(_Symbol, _Period) < 102)
      {
         Line("[SKIP] 68-70 History: this chart has too little of it");
         return;
      }
      static SMarketContext c;
      c.Reset();
      c.timestamp            = now;
      c.marketData.time      = now;
      c.marketData.bid       = iClose(_Symbol, _Period, 0);
      c.marketData.symbol    = "NO_SUCH_SYMBOL"; // Stands for history that is not loaded yet
      c.marketData.timeframe = (ENUM_TIMEFRAMES)_Period;
      c.marketData.previousCandle.time = iTime(_Symbol, _Period, 1);

      CSessionEngine *session = new CSessionEngine();
      session.Initialize(NULL, NULL);
      session.ProcessSession(c);
      Check("68 Levels stay 0 while history is missing", LevelText(session.GetSnapshot().referenceLevels), "0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.00 0.00");
      c.marketData.symbol = _Symbol;
      session.ProcessSession(c);

      SReferenceLevels expected;
      expected.prevDayHigh      = iHigh(_Symbol, PERIOD_D1, 1);
      expected.prevDayLow       = iLow(_Symbol, PERIOD_D1, 1);
      expected.prevWeekHigh     = iHigh(_Symbol, PERIOD_W1, 1);
      expected.prevWeekLow      = iLow(_Symbol, PERIOD_W1, 1);
      expected.prevMonthHigh    = iHigh(_Symbol, PERIOD_MN1, 1);
      expected.prevMonthLow     = iLow(_Symbol, PERIOD_MN1, 1);
      expected.currentDayOpen   = iOpen(_Symbol, PERIOD_D1, 0);
      expected.currentWeekOpen  = iOpen(_Symbol, PERIOD_W1, 0);
      expected.currentMonthOpen = iOpen(_Symbol, PERIOD_MN1, 0);
      Check("69 Previous day, week and month match MT5", LevelText(session.GetSnapshot().referenceLevels), LevelText(expected));
      delete session;

      double recent = 0.0, usual = 0.0;
      for(int i = 1; i <= 100; i++)
      {
         double range = iHigh(_Symbol, _Period, i) - iLow(_Symbol, _Period, i);
         usual += range / 100.0;
         if(i <= 14) recent += range / 14.0;
      }
      CMarketStateEngine *state = new CMarketStateEngine();
      state.Initialize(NULL, NULL);
      state.ProcessState(c);
      Check("70 Candle size is the last 14 against the last 100", DoubleToString(state.GetSnapshot().rangeRatio, 6), DoubleToString(recent / usual, 6));
      delete state;
   }

   /// @brief Replays `count` candles ending at `shift`, then feeds the later ones one at a time. Returns what the engines hold.
   static string ReplayText(const string symbol, int shift, int count)
   {
      static SMarketContext c;
      c.Reset();
      c.marketData.symbol    = symbol;
      c.marketData.timeframe = (ENUM_TIMEFRAMES)_Period;
      c.marketData.point     = _Point;
      c.marketData.previousCandle.time = iTime(_Symbol, _Period, shift);

      CStructureEngine  *structure   = new CStructureEngine();
      CLiquidityEngine  *liquidity   = new CLiquidityEngine();
      COrderBlockEngine *orderBlocks = new COrderBlockEngine();
      CFVGEngine        *gaps        = new CFVGEngine();
      CICTModelEngine   *models      = new CICTModelEngine();
      bool isReady = CHistoryReplay::Run(c, count, structure, liquidity, orderBlocks, gaps, models);
      for(int i = shift - 1; isReady && i >= 1; i--)
      {
         SBarData candle;
         ZeroMemory(candle);
         candle.time  = iTime(_Symbol, _Period, i);
         candle.open  = iOpen(_Symbol, _Period, i);
         candle.high  = iHigh(_Symbol, _Period, i);
         candle.low   = iLow(_Symbol, _Period, i);
         candle.close = iClose(_Symbol, _Period, i);
         c.marketData.previousCandle = candle;
         c.marketData.time = candle.time;
         c.marketData.bid  = candle.close;
         structure.ReplayClosedBar(candle, symbol, (ENUM_TIMEFRAMES)_Period);
         c.structure = structure.GetSnapshot();
         liquidity.ProcessLiquidity(c.marketData, c.structure);
         orderBlocks.ProcessOrderBlocks(c);
         gaps.ProcessFVGs(c);
         c.orderBlocks   = orderBlocks.GetSnapshot();
         c.fairValueGaps = gaps.GetSnapshot();
         models.ProcessModels(c, true);
      }

      SStructureSnapshot  s = structure.GetSnapshot();
      SLiquiditySnapshot  l = liquidity.GetSnapshot();
      SOrderBlockSnapshot o = orderBlocks.GetSnapshot();
      string text = StringFormat("ready %d, candles %d, breaks %d, levels %d, finished score %.0f, sweep %d, blocks %d:", (int)isReady, s.barsProcessed, s.totalBOS + s.totalCHOCH,
                                 l.activePoolsCount, l.liquidityQualityScore, (int)l.latestSweep.sweepTime, o.activeBlocksCount);
      for(int i = 0; i < o.activeBlocksCount; i++)
         text += " " + IntegerToString((long)o.activeBlocks[i].creationTime);
      SICTModelSnapshot m = models.GetSnapshot();
      text += StringFormat("; breakers %d, inverse %d, phase %d, soup %d, flips", m.breakerCount, m.inverseGapCount, (int)m.day.phase, (int)m.turtleSoup.time);
      for(int i = 0; i < m.flippedCount; i++)
         text += " " + IntegerToString((long)m.flipped[i].flipTime);
      delete structure;
      delete liquidity;
      delete orderBlocks;
      delete gaps;
      delete models;
      return text;
   }

   static void TestReplayOnChart()
   {
      if(Bars(_Symbol, _Period) < 602)
      {
         Line("[SKIP] 71-72 Replay: this chart has too little history");
         return;
      }
      Check("71 Replayed candles give the same result as candles that arrive one at a time", ReplayText(_Symbol, 1, 600), ReplayText(_Symbol, 201, 400));
      Check("72 Without history the replay asks to be tried again", ReplayText("NO_SUCH_SYMBOL", 1, 600), "ready 0, candles 0, breaks 0, levels 0, finished score 0, sweep 0, blocks 0:; breakers 0, inverse 0, phase 0, soup 0, flips");
   }

   static void SetBar(SBarData &candle, datetime time, double high, double low, double close, long volume = 100)
   {
      ZeroMemory(candle);
      candle.time        = time;
      candle.open        = close;
      candle.high        = high;
      candle.low         = low;
      candle.close       = close;
      candle.tick_volume = volume;
   }

   static void TestVolumeProfile()
   {
      SBarData candles[];
      ArrayResize(candles, 3);
      SetBar(candles[0], 0, 200.0, 100.0, 150.0, 100);   // 1 per step
      SetBar(candles[1], 300, 160.0, 150.0, 155.0, 900); // 90 per step, steps 50 to 59
      SetBar(candles[2], 600, 155.0, 154.0, 154.5, 100); // Step 54 is the busiest
      SVolumeProfile p;
      CVolumeProfileCalculator::Calculate(candles, 0, 3, p);
      Check("73 Point of control and value area", StringFormat("%d, %.1f, %.1f to %.1f", (int)p.isReady, p.pointOfControl, p.valueLow, p.valueHigh), "1, 154.5, 152.0 to 160.0");
      ArrayResize(candles, 1);
      SetBar(candles[0], 0, 100.0, 100.0, 100.0);
      Check("74 A day without movement has no profile", StringFormat("%d", (int)CVolumeProfileCalculator::Calculate(candles, 0, 1, p)), "0");
   }

   static string FlippedText(const CFlippedZoneTracker &tracker)
   {
      SICTModelSnapshot s;
      s.Reset();
      tracker.Fill(s);
      string text = StringFormat("breakers %d, inverse %d", s.breakerCount, s.inverseGapCount);
      for(int i = 0; i < s.flippedCount; i++)
         text += StringFormat(", %s %.0f to %.0f touched %d", (s.flipped[i].isUp ? "up" : "down"), s.flipped[i].lowerPrice, s.flipped[i].upperPrice, s.flipped[i].touchCount);
      return text;
   }

   static void TestFlippedZones()
   {
      SOrderBlockSnapshot blocks;
      SFVGSnapshot gaps;
      blocks.Reset();
      gaps.Reset();
      blocks.activeBlocksCount = 1;
      blocks.activeBlocks[0].direction  = ORDERBLOCK_BULLISH;
      blocks.activeBlocks[0].upperPrice = 100.0;
      blocks.activeBlocks[0].lowerPrice = 98.0;
      gaps.activeGapsCount = 1;
      gaps.activeGaps[0].direction  = FVG_BEARISH;
      gaps.activeGaps[0].upperPrice = 112.0;
      gaps.activeGaps[0].lowerPrice = 110.0;

      CFlippedZoneTracker tracker;
      SBarData candle;
      tracker.AddNew(blocks, gaps, 0);
      SetBar(candle, 300, 104.0, 98.5, 99.0);
      tracker.ApplyCandle(candle);
      tracker.AddNew(blocks, gaps, 1); // Not their age: must not be added twice
      Check("75 A used block is still followed, and is no breaker yet", StringFormat("%s, followed %d", FlippedText(tracker), tracker.Count()), "breakers 0, inverse 0, followed 2");
      SetBar(candle, 600, 100.0, 96.0, 97.0);
      tracker.ApplyCandle(candle);
      Check("76 A close through turns the block around", FlippedText(tracker), "breakers 1, inverse 0, down 98 to 100 touched 0");
      SetBar(candle, 900, 98.5, 95.0, 96.0);
      tracker.ApplyCandle(candle);
      tracker.ApplyCandle(candle);
      Check("77 Staying inside is one visit", FlippedText(tracker), "breakers 1, inverse 0, down 98 to 100 touched 1");
      SetBar(candle, 1500, 114.0, 97.0, 113.0);
      tracker.ApplyCandle(candle);
      Check("78 A close back ends the breaker, and turns the gap around", FlippedText(tracker), "breakers 0, inverse 1, up 110 to 112 touched 0");
      SetBar(candle, 1800, 121.0, 119.0, 120.0);
      for(int i = 0; i < FLIPPED_MAX_CANDLES; i++)
         tracker.ApplyCandle(candle);
      Check("79 It is dropped after 500 candles", StringFormat("%s, followed %d", FlippedText(tracker), tracker.Count()), "breakers 0, inverse 0, followed 0");
   }

   /// @brief One H1 candle per hour of one day. `mirror` turns prices upside down around 100.
   static string DayText(const double &highs[], const double &lows[], const double &closes[], bool mirror)
   {
      CDayModelTracker tracker;
      SBarData candle;
      datetime day = 1699920000; // Tuesday, 14 November 2023
      SetBar(candle, day - 1800, 100.5, 99.5, 100.0);
      tracker.ApplyCandle(candle, 3600, 0.01);
      for(int hour = 0; hour < ArraySize(highs); hour++)
      {
         if(mirror) SetBar(candle, day + hour * 3600, 200.0 - lows[hour], 200.0 - highs[hour], 200.0 - closes[hour]);
         else       SetBar(candle, day + hour * 3600, highs[hour], lows[hour], closes[hour]);
         tracker.ApplyCandle(candle, 3600, 0.01);
      }
      SICTModelSnapshot s;
      s.Reset();
      tracker.Fill(s);
      return StringFormat("phase %d, Asia %.0f to %.0f, Judas %d at %d, expansion at %d", (int)s.day.phase, s.day.asianLow, s.day.asianHigh, s.day.judasDirection,
                          CDayModelTracker::HourOf(s.day.judasTime), CDayModelTracker::HourOf(s.day.expansionTime));
   }

   static void TestDayModel()
   {
      double h[], l[], c[];
      ArrayResize(h, 17); ArrayResize(l, 17); ArrayResize(c, 17);
      ArrayInitialize(h, 102.0); ArrayInitialize(l, 98.0); ArrayInitialize(c, 100.0);
      h[1] = 109.0;  // Before 02:00 it does not count
      Check("80 No side passed by 15:00: no pattern", DayText(h, l, c, false), "phase 7, Asia 98 to 102, Judas 0 at 0, expansion at 0");
      h[11] = 104.0; c[11] = 103.0; // Passes the high and stays out
      h[12] = 103.5; c[12] = 101.0; // Closes back inside
      Check("81 Judas swing down", DayText(h, l, c, false), "phase 5, Asia 98 to 102, Judas -1 at 12, expansion at 0");
      l[14] = 96.0;  c[14] = 97.0;
      Check("82 Power of 3 down", DayText(h, l, c, false), "phase 6, Asia 98 to 102, Judas -1 at 12, expansion at 14");
      Check("83 The same upside down", DayText(h, l, c, true), "phase 6, Asia 98 to 102, Judas 1 at 12, expansion at 14");
      l[11] = 97.0;
      Check("84 Both sides passed: no pattern", DayText(h, l, c, false), "phase 7, Asia 98 to 102, Judas 0 at 0, expansion at 0");

      CDayModelTracker tracker;
      SBarData candle;
      SICTModelSnapshot s;
      s.Reset();
      datetime monday = 1699833600; // 13 November 2023
      SetBar(candle, monday - 3 * 86400 + 82800, 101.0, 99.0, 100.0); // Friday 23:00
      tracker.ApplyCandle(candle, 3600, 0.01);
      SetBar(candle, monday, 106.0, 104.0, 105.0);
      tracker.ApplyCandle(candle, 3600, 0.01);
      SetBar(candle, monday + 86400, 104.0, 102.0, 103.0);
      tracker.ApplyCandle(candle, 3600, 0.01);
      tracker.Fill(s);
      string text = StringFormat("week %.0f to %.0f filled %d, day %.0f to %.0f filled %d", s.day.weekGap.previousClose, s.day.weekGap.open, (int)s.day.weekGap.isFilled,
                                 s.day.dayGap.previousClose, s.day.dayGap.open, (int)s.day.dayGap.isFilled);
      SetBar(candle, monday + 90000, 105.0, 99.5, 104.0);
      tracker.ApplyCandle(candle, 3600, 0.01);
      tracker.Fill(s);
      Check("85 Opening gaps of the week and the day", text + StringFormat(", later %d %d", (int)s.day.weekGap.isFilled, (int)s.day.dayGap.isFilled),
            "week 100 to 105 filled 0, day 105 to 103 filled 0, later 1 1");
   }

   static void TestSoupAndBullet()
   {
      CDayModelTracker tracker;
      SBarData candle;
      SICTModelSnapshot s;
      s.Reset();
      datetime day = 1699920000;
      for(int i = 0; i < 20; i++)
      {
         SetBar(candle, day + i * 300, (i == 5) ? 103.0 : 101.0, 99.0, 100.0);
         tracker.ApplyCandle(candle, 300, 0.01);
      }
      SetBar(candle, day + 6000, 104.0, 100.0, 102.0);
      tracker.ApplyCandle(candle, 300, 0.01);
      tracker.Fill(s);
      string text = StringFormat("%d at %.0f", s.turtleSoup.direction, s.turtleSoup.price);
      SetBar(candle, day + 6300, 105.0, 101.0, 102.0); // Passes a high that is only one candle old
      tracker.ApplyCandle(candle, 300, 0.01);
      tracker.Fill(s);
      Check("86 Turtle Soup needs a high that is at least four candles old", text + StringFormat(", still %s", TimeToString(s.turtleSoup.time, TIME_MINUTES)), "-1 at 103, still 01:40");

      tracker.Reset();
      datetime hour = day + 10 * 3600;
      double high[] = {101, 101, 104, 106, 107, 106}, low[] = {99, 99, 100, 102, 104, 101.5};
      for(int i = 0; i < 6; i++)
      {
         SetBar(candle, hour - 600 + i * 300, high[i], low[i], 104.0);
         tracker.ApplyCandle(candle, 300, 0.01);
      }
      tracker.Fill(s);
      Check("87 Silver Bullet: first gap of the hour and its first touch", StringFormat("%d, %.0f to %.0f, gap %s, touch %s", s.silverBullet.direction, s.silverBullet.lowerPrice,
            s.silverBullet.upperPrice, TimeToString(s.silverBullet.gapTime, TIME_MINUTES), TimeToString(s.silverBullet.touchTime, TIME_MINUTES)), "1, 101 to 102, gap 10:05, touch 10:15");
      tracker.Reset();
      for(int i = 0; i < 6; i++)
      {
         SetBar(candle, hour + 3600 + i * 300, high[i], low[i], 104.0);
         tracker.ApplyCandle(candle, 300, 0.01);
      }
      tracker.Fill(s);
      Check("88 The same candles an hour later are no Silver Bullet", IntegerToString(s.silverBullet.direction), "0");
   }

   /// @brief The engine's daily levels against MT5's own daily candles.
   static void TestModelReferences()
   {
      MqlRates days[];
      ArraySetAsSeries(days, true);
      if(Bars(_Symbol, _Period) < 602 || CopyRates(_Symbol, PERIOD_D1, iTime(_Symbol, _Period, 0) - iTime(_Symbol, _Period, 0) % 86400 - 1, 20, days) != 20)
      {
         Line("[SKIP] 89 Daily levels: this chart has too little history");
         return;
      }
      static SMarketContext context;
      context.Reset();
      context.marketData.symbol    = _Symbol;
      context.marketData.timeframe = (ENUM_TIMEFRAMES)_Period;
      context.marketData.point     = _Point;
      context.marketData.bid       = iClose(_Symbol, _Period, 0);
      context.marketData.time      = iTime(_Symbol, _Period, 0);
      context.marketData.previousCandle.time = iTime(_Symbol, _Period, 1);
      CICTModelEngine engine;
      engine.ProcessModels(context);
      SICTModelSnapshot s = engine.GetSnapshot();
      double high = days[0].high, low = days[0].low;
      for(int i = 1; i < 20; i++)
      {
         high = MathMax(high, days[i].high);
         low  = MathMin(low, days[i].low);
      }
      bool isInside = (s.previousDay.isReady && s.previousDay.valueLow <= s.previousDay.pointOfControl && s.previousDay.pointOfControl <= s.previousDay.valueHigh);
      Check("89 Daily levels match MT5's daily candles", StringFormat("%s %s, profile %d, day %s", DoubleToString(s.high20, _Digits), DoubleToString(s.low20, _Digits), (int)isInside, TimeToString(s.previousDay.dayTime, TIME_DATE)),
            StringFormat("%s %s, profile 1, day %s", DoubleToString(high, _Digits), DoubleToString(low, _Digits), TimeToString(days[0].time, TIME_DATE)));
   }

   static string LevelText(const SReferenceLevels &l)
   {
      int d = MathMax(_Digits, 2);
      double v[] = {0, 0, 0, 0, 0, 0, 0, 0, 0};
      v[0] = l.prevDayHigh;    v[1] = l.prevDayLow;      v[2] = l.prevWeekHigh;
      v[3] = l.prevWeekLow;    v[4] = l.prevMonthHigh;   v[5] = l.prevMonthLow;
      v[6] = l.currentDayOpen; v[7] = l.currentWeekOpen; v[8] = l.currentMonthOpen;
      string text = "";
      for(int i = 0; i < ArraySize(v); i++)
         text += (i > 0 ? " " : "") + (v[i] == 0.0 ? "0.00" : DoubleToString(v[i], d));
      return text;
   }

   /// @brief Uses the current chart. Skipped, not passed, when it has no history or price.
   static void TestDataOnChart()
   {
      MqlTick tick;
      if(Bars(_Symbol, _Period) < 50 || !SymbolInfoTick(_Symbol, tick) || tick.bid <= 0.0 || tick.ask < tick.bid)
      {
         Line("[SKIP] 16-19 Data module: this chart has no price history");
         return;
      }
      CEventBus bus;
      CEventCounter newBars;
      bus.Subscribe(EVENT_MKT_NEW_BAR, (IEventListener*)GetPointer(newBars));
      CDataEngine engine;
      engine.Initialize(NULL, GetPointer(bus));
      engine.OnTick(tick);
      engine.OnTick(tick);
      SMarketDataSnapshot s = engine.GetSnapshot();
      Check("16 Data snapshot matches the chart's last closed candle",
            StringFormat("%s %d %s %d %d", s.symbol, (int)s.previousCandle.time, DoubleToString(s.previousCandle.close, _Digits), (int)s.previousCandle.tick_volume, (int)s.currentCandle.time),
            StringFormat("%s %d %s %d %d", _Symbol, (int)iTime(_Symbol, _Period, 1), DoubleToString(iClose(_Symbol, _Period, 1), _Digits), (int)iVolume(_Symbol, _Period, 1), (int)iTime(_Symbol, _Period, 0)));
      Check("17 One new-bar event for one candle, snapshots numbered", StringFormat("%d, seq %d, linked %d", newBars.count, (int)s.sequenceNumber, (int)(s.parentId != 0)), "1, seq 2, linked 1");

      MqlTick bad = tick;
      bad.bid = 0.0;
      engine.OnTick(bad);
      Check("18 A bad tick is ignored", StringFormat("%s, seq %d", DoubleToString(engine.GetSnapshot().bid, _Digits), (int)engine.GetSnapshot().sequenceNumber),
            StringFormat("%s, seq 2", DoubleToString(tick.bid, _Digits)));

      // Pretend the cache stopped 10 candles ago, with a half-formed newest candle
      CBarCache cache((ENUM_TIMEFRAMES)_Period, 100);
      CBarCache full((ENUM_TIMEFRAMES)_Period, 100);
      CDataSynchronization::SyncHistory(_Symbol, (ENUM_TIMEFRAMES)_Period, GetPointer(full), 40);
      SBarData bar;
      ZeroMemory(bar);
      for(int i = 39; i >= 10; i--)
         if(full.GetBar(i, bar)) cache.AddBar(bar);
      bar.close = bar.open;
      cache.ReplaceCurrentBar(bar);
      CDataSynchronization::UpdateLatest(_Symbol, (ENUM_TIMEFRAMES)_Period, GetPointer(cache));
      int different = 0;
      for(int i = 0; i < 40; i++)
      {
         SBarData a, b;
         if(!cache.GetBar(i, a) || !full.GetBar(i, b) || a.time != b.time || a.close != b.close) different++;
      }
      Check("19 Catching up after a gap keeps history and fills every candle", StringFormat("%d bars, %d different", cache.Size(), different), "40 bars, 0 different");
   }

public:
   static bool RunAll()
   {
      s_passed = 0;
      s_failed = 0;
      s_report = "";
      Line("=== SENTINEL pipeline module tests ===");
      TestZones();
      TestVolume();
      TestOrderFlow();
      TestFeaturesAndDecision();
      TestContext();
      TestLiquidity();
      TestFVG();
      TestOrderBlocks();
      TestActivityGuide();
      TestDealingRange();
      TestActivityAlert();
      TestEventQueue();
      TestSessionTimes();
      TestVolatility();
      TestConfluence();
      TestICTChecklist();
      TestDataOnChart();
      TestHistoryOnChart();
      TestReplayOnChart();
      TestVolumeProfile();
      TestFlippedZones();
      TestDayModel();
      TestSoupAndBullet();
      TestModelReferences();
      Line(StringFormat("=== %d passed, %d failed ===", s_passed, s_failed));

      int file = FileOpen("SentinelPipelineTests.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(file != INVALID_HANDLE)
      {
         FileWriteString(file, s_report);
         FileClose(file);
      }
      return (s_failed == 0);
   }
};

int    CPipelineValidationTest::s_passed = 0;
int    CPipelineValidationTest::s_failed = 0;
string CPipelineValidationTest::s_report = "";
