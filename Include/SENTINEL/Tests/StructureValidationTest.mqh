//+------------------------------------------------------------------+
//|                                      StructureValidationTest.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Engines/Structure/StructureEngine.mqh"

/// @class CStructureValidationTest
/// @brief Deterministic Structure Engine tests with expected events worked out by hand from the rules.
/// @details Each scenario is a list of turning-point prices. Price moves between them in LEG equal steps of
///          closed candles whose bodies fill the step and whose wicks extend WICK beyond it. With swing length 3
///          every turning point is a swing, confirmed three closed candles later.
class CStructureValidationTest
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

   static void AddBar(SBarData &bars[], double open, double close, double wick)
   {
      int n = ArraySize(bars);
      ArrayResize(bars, n + 1, 1000);
      ZeroMemory(bars[n]);
      bars[n].time  = (datetime)(1700000000 + n * 300);
      bars[n].open  = open;
      bars[n].close = close;
      bars[n].high  = MathMax(open, close) + wick;
      bars[n].low   = MathMin(open, close) - wick;
   }

   /// @brief Builds candles through the turning points, 5 candles per leg, wick 1.
   static void BuildPath(const double &points[], SBarData &bars[])
   {
      ArrayResize(bars, 0);
      for(int p = 1; p < ArraySize(points); p++)
      {
         double step = (points[p] - points[p - 1]) / 5.0;
         for(int k = 0; k < 5; k++)
            AddBar(bars, points[p - 1] + step * k, points[p - 1] + step * (k + 1), 1.0);
      }
   }

   static string TrendName(ENUM_TREND_TYPE trend)
   {
      if(trend == TREND_BULLISH) return "BULL";
      if(trend == TREND_BEARISH) return "BEAR";
      if(trend == TREND_NEUTRAL) return "RANGE";
      return "UNKNOWN";
   }

   static string BreakName(ENUM_BREAK_TYPE type)
   {
      if(type == BREAK_BOS_BULLISH)   return "BOS+";
      if(type == BREAK_BOS_BEARISH)   return "BOS-";
      if(type == BREAK_CHOCH_BULLISH) return "CHOCH+";
      if(type == BREAK_CHOCH_BEARISH) return "CHOCH-";
      return "NONE";
   }

   /// @brief Runs bars[from..to) and lists each break as "TYPE@brokenLevel".
   static string Feed(CStructureEngine &engine, const SBarData &bars[], int from, int to)
   {
      string events = "";
      for(int i = from; i < to; i++)
      {
         engine.ProcessClosedBar(bars[i], PERIOD_M5);
         engine.UpdateSnapshot(bars[i].time);
         SStructureSnapshot snap = engine.GetSnapshot();
         if(snap.lastBreakType == BREAK_NONE)
            continue;
         bool isBos = (snap.lastBreakType == BREAK_BOS_BULLISH || snap.lastBreakType == BREAK_BOS_BEARISH);
         double level = isBos ? snap.latestBOS.brokenSwingPrice : snap.latestCHOCH.brokenSwingPrice;
         events += BreakName(snap.lastBreakType) + "@" + DoubleToString(level, 0) + " ";
      }
      return events;
   }

   static void Scenario(const string name, const double &points[], const string expectedEvents, const string expectedTrend)
   {
      SBarData bars[];
      BuildPath(points, bars);
      CStructureEngine engine;
      engine.SetSwingLength(3);
      string events = Feed(engine, bars, 0, ArraySize(bars));
      Check(name, events + "| " + TrendName(engine.GetSnapshot().externalTrend), expectedEvents + "| " + expectedTrend);
   }

   /// @brief Full event history as text, for exact comparison between runs.
   static string Fingerprint(CStructureEngine &engine)
   {
      SStructureSnapshot s = engine.GetSnapshot();
      string text = StringFormat("%d/%d/%d/%d/%d %s ", s.barsProcessed, s.totalMajorSwings, s.totalMinorSwings,
                                 s.totalBOS, s.totalCHOCH, TrendName(s.externalTrend));
      for(int i = 0; i < s.recentSwingsCount; i++)
         text += StringFormat("%I64d:%.5f:%d ", (long)s.recentSwings[i].time, s.recentSwings[i].price, (int)s.recentSwings[i].isBroken);
      return text;
   }

   static void BuildRandom(int seed, int count, double drift, SBarData &bars[])
   {
      ArrayResize(bars, 0);
      MathSrand(seed);
      double price = 2000.0;
      for(int i = 0; i < count; i++)
      {
         double next = price + (MathRand() / 32767.0 - 0.5) * 6.0 + drift;
         AddBar(bars, price, next, MathRand() / 32767.0 * 2.0);
         price = next;
      }
   }

   static void TestScenarios()
   {
      // Highs print 1 above, lows 1 below their turning point because of the wick
      double bull[]     = {100, 120, 110, 130, 120, 140, 130, 150};
      Scenario("1 Bullish trend", bull, "BOS+@121 BOS+@131 BOS+@141 ", "BULL");

      double bear[]     = {200, 180, 190, 170, 180, 160, 170, 150};
      Scenario("2 Bearish trend", bear, "BOS-@179 BOS-@169 BOS-@159 ", "BEAR");

      double range[]    = {100, 120, 105, 118, 107, 117, 108, 115};
      Scenario("3 Sideways range", range, "", "RANGE");

      double bullRev[]  = {200, 180, 190, 170, 180, 160, 190, 180, 200};
      Scenario("4 Bullish reversal", bullRev, "BOS-@179 BOS-@169 CHOCH+@181 BOS+@191 ", "BULL");

      double bearRev[]  = {100, 120, 110, 130, 120, 140, 110, 120, 100};
      Scenario("5 Bearish reversal", bearRev, "BOS+@121 BOS+@131 CHOCH-@119 BOS-@109 ", "BEAR");

      // Third leg peaks at 120: its wick reaches exactly 121 and never closes beyond it
      double noBreak[]  = {100, 120, 110, 120, 112};
      Scenario("6a Retest without a close beyond", noBreak, "", "UNKNOWN");

      double many[]     = {100, 120, 110, 130, 115, 128, 118, 140};
      Scenario("7 Multiple swings, one break each", many, "BOS+@121 BOS+@129 ", "BULL");
   }

   static void TestFalseBreakoutWick()
   {
      SBarData bars[];
      double points[] = {100, 120, 110};
      BuildPath(points, bars);
      AddBar(bars, 110, 113, 1.0);
      AddBar(bars, 113, 116, 1.0);
      AddBar(bars, 116, 118, 1.0);
      int spike = ArraySize(bars);
      AddBar(bars, 118, 119, 8.0);   // Wick to 127, far through 121, closes back below
      AddBar(bars, 119, 115, 1.0);
      CStructureEngine engine;
      engine.SetSwingLength(3);
      Check("6b False breakout: wick through 121, close below", Feed(engine, bars, 0, ArraySize(bars)), "");

      AddBar(bars, 115, 124, 1.0);
      CStructureEngine later;
      later.SetSwingLength(3);
      Check("6d A false breakout does not use up the level", Feed(later, bars, 0, ArraySize(bars)), "BOS+@121 ");
      ArrayResize(bars, ArraySize(bars) - 1);

      bars[spike].close = 122.0;     // Same candle, but it closes beyond
      CStructureEngine confirmed;
      confirmed.SetSwingLength(3);
      Check("6c Same candle closing beyond does break", Feed(confirmed, bars, 0, ArraySize(bars)), "BOS+@121 ");
   }

   static void TestConfirmationTiming()
   {
      // Peak is candle 4 (0-based) at 122; with swing length 3 it needs candles 5, 6 and 7 closed
      SBarData bars[];
      double points[] = {100, 120, 110};
      BuildPath(points, bars);
      bars[4].high = 122.0;          // Candle 5 opens at the peak and would otherwise tie at 121
      CStructureEngine engine;
      engine.SetSwingLength(3);
      Feed(engine, bars, 0, 7);
      int before = engine.GetSnapshot().totalMajorSwings;
      Feed(engine, bars, 7, 8);
      SStructureSnapshot snap = engine.GetSnapshot();
      Check("8 Swing confirmed only after 3 closed candles",
            StringFormat("%d then %d at %.0f on candle time %d", before, snap.totalMajorSwings, snap.latestSwingHigh.price, (int)(snap.latestSwingHigh.time == bars[4].time)),
            "0 then 1 at 122 on candle time 1");
   }

   static void TestMinorSwing()
   {
      // Lows at candles 4 (99) and 8 (102): only 4 candles apart (less than 2 x 3) and not lower, so minor
      double closes[] = {116, 112, 108, 104, 100, 106, 110, 107, 103, 108, 112, 116};
      SBarData bars[];
      for(int i = 0; i < ArraySize(closes); i++)
         AddBar(bars, (i == 0 ? 120.0 : closes[i - 1]), closes[i], 0.0);
      bars[4].low = 99.0;
      bars[8].low = 102.0;
      bars[5].open = 104.0;          // Gap up, so no candle between the two lows undercuts the second
      bars[5].low  = 103.0;
      CStructureEngine engine;
      engine.SetSwingLength(3);
      Feed(engine, bars, 0, ArraySize(bars));
      SStructureSnapshot snap = engine.GetSnapshot();
      Check("8b Close, shallower low is minor", StringFormat("%d major, %d minor, low %.0f", snap.totalMajorSwings, snap.totalMinorSwings, snap.latestSwingLow.price),
            "1 major, 1 minor, low 99");
   }

   static void TestDuplicateBarsAndReset()
   {
      SBarData bars[];
      double points[] = {100, 120, 110, 130, 120, 140, 130, 150};
      BuildPath(points, bars);
      int n = ArraySize(bars);
      CStructureEngine once, repeated;
      once.SetSwingLength(3);
      repeated.SetSwingLength(3);
      Feed(once, bars, 0, n);
      for(int i = 0; i < n; i++)
         for(int t = 0; t < 20; t++)
            repeated.ProcessClosedBar(bars[i], PERIOD_M5);
      repeated.UpdateSnapshot(bars[n - 1].time);
      Check("9 Same bar delivered 20 times changes nothing", Fingerprint(repeated), Fingerprint(once));

      once.Reset();
      Feed(once, bars, 0, n);
      Check("10 Reset and rerun is identical", Fingerprint(once), Fingerprint(repeated));
   }

   /// @brief Compares every swing with an independent brute-force search, and checks general rules, on random data.
   static void TestRandomInvariants()
   {
      int wrongSwings = 0, wrongCounts = 0, repeatedBreaks = 0, wrongSide = 0, bearishSeen = 0;
      for(int seed = 1; seed <= 20; seed++)
      {
         SBarData bars[];
         BuildRandom(seed, 800, (seed % 3 - 1) * 0.4, bars);
         CStructureEngine engine;
         engine.SetSwingLength(5);

         int n = ArraySize(bars), expected = 0;
         for(int i = 5; i < n - 5; i++)
         {
            bool hi = true, lo = true;
            for(int k = 1; k <= 5; k++)
            {
               if(bars[i + k].high >= bars[i].high || bars[i - k].high > bars[i].high) hi = false;
               if(bars[i + k].low  <= bars[i].low  || bars[i - k].low  < bars[i].low)  lo = false;
            }
            expected += (int)hi + (int)lo;
         }

         string seen = "|";
         for(int i = 0; i < n; i++)
         {
            engine.ProcessClosedBar(bars[i], PERIOD_M5);
            engine.UpdateSnapshot(bars[i].time);
            SStructureSnapshot s = engine.GetSnapshot();
            if(s.externalTrend == TREND_BEARISH) bearishSeen++;
            if(s.lastBreakType == BREAK_NONE) continue;

            bool isBos  = (s.lastBreakType == BREAK_BOS_BULLISH || s.lastBreakType == BREAK_BOS_BEARISH);
            bool isBull = (s.lastBreakType == BREAK_BOS_BULLISH || s.lastBreakType == BREAK_CHOCH_BULLISH);
            double level = isBos ? s.latestBOS.brokenSwingPrice : s.latestCHOCH.brokenSwingPrice;
            if(isBull ? bars[i].close <= level : bars[i].close >= level) wrongSide++;
            string key = (isBull ? "H" : "L") + DoubleToString(level, 8) + "|";
            if(StringFind(seen, "|" + key) >= 0) repeatedBreaks++;
            seen += key;
         }
         SStructureSnapshot last = engine.GetSnapshot();
         if(last.totalMajorSwings + last.totalMinorSwings != expected) wrongCounts++;
         for(int r = 0; r < last.recentSwingsCount; r++)
         {
            int b = last.recentSwings[r].barIndex;
            double price = (last.recentSwings[r].type == SWING_TYPE_HIGH) ? bars[b].high : bars[b].low;
            if(price != last.recentSwings[r].price || bars[b].time != last.recentSwings[r].time) wrongSwings++;
         }
      }
      Check("11 Swing totals match brute-force search (20 random series)", IntegerToString(wrongCounts), "0");
      Check("12 Swings sit on the right candle and price", IntegerToString(wrongSwings), "0");
      Check("13 No swing is broken twice", IntegerToString(repeatedBreaks), "0");
      Check("14 Every break closed beyond its level", IntegerToString(wrongSide), "0");
      Check("15 Bearish trend is reachable", (bearishSeen > 0 ? "yes" : "no"), "yes");
   }

   /// @brief A reload starts from a later candle than a long-running session. Both must agree once warmed up.
   static void TestReloadConvergence()
   {
      int different = 0;
      for(int seed = 1; seed <= 20; seed++)
      {
         SBarData bars[];
         BuildRandom(100 + seed, 1500, 0.0, bars);
         CStructureEngine running, reloaded;
         running.SetSwingLength(5);
         reloaded.SetSwingLength(5);
         Feed(running, bars, 0, 1500);
         Feed(reloaded, bars, 500, 1500);
         SStructureSnapshot a = running.GetSnapshot(), b = reloaded.GetSnapshot();
         bool same = (a.externalTrend == b.externalTrend && a.trendStrength == b.trendStrength && a.latestBOS.time == b.latestBOS.time &&
                      a.latestCHOCH.time == b.latestCHOCH.time && a.recentSwingsCount == b.recentSwingsCount);
         for(int i = 0; same && i < a.recentSwingsCount; i++)
            same = (a.recentSwings[i].time == b.recentSwings[i].time && a.recentSwings[i].isBroken == b.recentSwings[i].isBroken);
         if(!same) different++;
      }
      Check("16 Reload from 1000 bars matches a longer session (20 series)", IntegerToString(different), "0");
   }

   static void TestTrendStrength()
   {
      CExternalStructureAnalyzer a;
      string steps = DoubleToString(a.TrendStrength(), 0);
      a.OnBreak(BREAK_CHOCH_BULLISH);
      a.OnBreak(BREAK_BOS_BULLISH);
      a.OnBreak(BREAK_BOS_BULLISH);
      steps += " " + DoubleToString(a.TrendStrength(), 0);
      Check("17 Trend strength: none yet 0, three breaks 30 (not 100)", steps, "0 30");

      // Oldest to newest: 3 up, 2 down, 5 up = 8 of 10 up. One more down pushes out an up: 3 of 10 down
      a.OnBreak(BREAK_CHOCH_BEARISH);
      a.OnBreak(BREAK_BOS_BEARISH);
      for(int i = 0; i < 5; i++) a.OnBreak(BREAK_BOS_BULLISH);
      steps = DoubleToString(a.TrendStrength(), 0);
      a.OnBreak(BREAK_CHOCH_BEARISH);
      steps += " " + DoubleToString(a.TrendStrength(), 0);
      Check("18 8 of the last 10 gives 80, a reversal drops to 30", steps, "80 30");

      for(int i = 0; i < 2; i++)
      {
         a.OnMajorSwing(SWING_TYPE_HIGH);
         a.OnMajorSwing(SWING_TYPE_LOW);
      }
      steps = DoubleToString(a.TrendStrength(), 0);
      a.Reset();
      a.OnBreak(BREAK_BOS_BULLISH);
      steps += " " + DoubleToString(a.TrendStrength(), 0);
      Check("19 A range has strength 0, and Reset clears old breaks", steps, "0 10");
   }

public:
   static bool RunAll()
   {
      s_passed = 0;
      s_failed = 0;
      s_report = "";
      Line("=== SENTINEL Structure Engine tests ===");
      TestScenarios();
      TestFalseBreakoutWick();
      TestConfirmationTiming();
      TestMinorSwing();
      TestDuplicateBarsAndReset();
      TestRandomInvariants();
      TestReloadConvergence();
      TestTrendStrength();
      Line(StringFormat("=== %d passed, %d failed ===", s_passed, s_failed));

      int file = FileOpen("SentinelStructureTests.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(file != INVALID_HANDLE)
      {
         FileWriteString(file, s_report);
         FileClose(file);
      }
      return (s_failed == 0);
   }
};

int    CStructureValidationTest::s_passed = 0;
int    CStructureValidationTest::s_failed = 0;
string CStructureValidationTest::s_report = "";
