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
#include "../Framework/Zones/ZoneEngine.mqh"
#include "../Framework/Features/FeatureEngine.mqh"
#include "../Framework/Decisions/DecisionEngine.mqh"
#include "../Framework/Context/ContextEngine.mqh"

/// @class CEventCounter
/// @brief Counts events of one type.
class CEventCounter : public IEventListener
{
public:
   int count;
   CEventCounter() : count(0) {}
   virtual void OnEvent(const SSentinelEvent &event) override { count++; }
};

/// @class CPipelineValidationTest
/// @brief Tests seven modules and the Liquidity engine on hand-made candles. The Data tests use the current chart's own history.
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
            StringFormat("0/25/0/25 overall 12.5, agreement 75.0, result %d", (int)RECOMMEND_UNFAVORABLE));

      string sessions = "";
      ENUM_MARKET_SESSION order[6] = {SESSION_MKT_SYDNEY, SESSION_MKT_UNKNOWN, SESSION_MKT_LONDON, SESSION_MKT_ASIAN, SESSION_MKT_NEWYORK, SESSION_MKT_OVERLAP_LDN_NY};
      for(int i = 0; i < 6; i++)
         sessions += DoubleToString(CFeatureExtractor::SessionActivity(order[i]), 0) + " ";
      Check("14e Sessions rank by activity, not by list position", sessions, "25 35 50 60 65 100 ");
   }

   /// @brief Runs one market through Feature and Decision. Liquidity is 90 to show that it is not counted.
   static string Decide(double strength, double volume, double buying, double selling, ENUM_MARKET_SESSION session)
   {
      SMarketContext c;
      c.Reset();
      MakeMarket(c.marketData, 0, 101.0, 99.0, 100.0, 100);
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
      TestDataOnChart();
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
