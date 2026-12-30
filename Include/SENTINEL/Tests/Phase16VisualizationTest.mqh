//+------------------------------------------------------------------+
//|                                   Phase16VisualizationTest.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Visualization/VisualizationEngine.mqh"

/// @class CPhase16VisualizationTest
/// @brief Unit test suite validating Visualization Toolkit layers, object pools, themes, debug panel, and validation mode.
class CPhase16VisualizationTest
{
public:
   static bool RunAllTests()
   {
      Print("=== Running Phase 16 Developer Visualization Toolkit Unit Tests ===");
      bool pass = true;

      pass &= TestLayerManagement();
      pass &= TestThemePalettes();
      pass &= TestObjectPoolRendering();
      pass &= TestChartFollowsPool();
      pass &= TestDebugPanelFormatting();
      pass &= TestValidationModeInspection();

      if(pass)
         Print("[SUCCESS] All Phase 16 Visualization Toolkit Unit Tests Passed!");
      else
         Print("[FAIL] One or more Phase 16 Unit Tests Failed!");

      return pass;
   }

private:
   static bool TestLayerManagement()
   {
      CLayerManager layerMgr;
      layerMgr.SetLayerVisible(LAYER_STRUCTURE, false);
      if(layerMgr.IsLayerVisible(LAYER_STRUCTURE))
      {
         Print("  [FAIL] TestLayerManagement: LAYER_STRUCTURE should be disabled");
         return false;
      }
      layerMgr.EnableAllLayers();
      if(!layerMgr.IsLayerVisible(LAYER_STRUCTURE))
      {
         Print("  [FAIL] TestLayerManagement: EnableAllLayers failed");
         return false;
      }
      Print("  [PASS] TestLayerManagement Passed!");
      return true;
   }

   static bool TestThemePalettes()
   {
      SColorPalette darkPalette = CThemeManager::GetPalette(THEME_DARK);
      SColorPalette lightPalette = CThemeManager::GetPalette(THEME_LIGHT);

      if(darkPalette.background == lightPalette.background)
      {
         Print("  [FAIL] TestThemePalettes: Dark and Light themes should differ");
         return false;
      }
      Print("  [PASS] TestThemePalettes Passed!");
      return true;
   }

   static bool TestObjectPoolRendering()
   {
      CObjectPoolRenderer pool;
      pool.Initialize(0);

      int idx1 = pool.AcquireObject(LAYER_STRUCTURE, OBJ_RECTANGLE, "TestOB");
      int idx2 = pool.AcquireObject(LAYER_LIQUIDITY, OBJ_ARROW, "TestSweep");

      if(idx1 < 0 || idx2 < 0 || pool.GetActiveCount() != 2)
      {
         Print("  [FAIL] TestObjectPoolRendering: Object pool acquisition failed");
         return false;
      }

      pool.ClearPool();
      if(pool.GetActiveCount() != 0)
      {
         Print("  [FAIL] TestObjectPoolRendering: ClearPool failed");
         return false;
      }

      Print("  [PASS] TestObjectPoolRendering Passed!");
      return true;
   }

   /// @brief Draws a level and, with withLabel, a label next to it. Returns what the chart then holds.
   static string DrawFrame(CObjectPoolRenderer &pool, double price, bool withLabel)
   {
      datetime time = D'2026.01.05 10:00';
      pool.ClearPool();
      int line = pool.AcquireObject(LAYER_DEBUG, OBJ_TREND, "TestLine");
      pool.SetObjectDetails(line, time, price, time + 3600, price, clrGray);
      if(withLabel)
         pool.SetObjectDetails(pool.AcquireObject(LAYER_DEBUG, OBJ_TEXT, "TestLabel"), time, 1.0, 0, 0.0, clrGray, 1, "x");
      pool.Flush();

      string lineName  = CChartObjectManager::FormatObjectName(LAYER_DEBUG, 0, "TestLine");
      string labelName = CChartObjectManager::FormatObjectName(LAYER_DEBUG, 1, "TestLabel");
      return StringFormat("%.1f%s ", ObjectGetDouble(0, lineName, OBJPROP_PRICE, 1), (ObjectFind(0, labelName) >= 0 ? "+label" : ""));
   }

   /// @brief Unchanged objects are not redrawn, so moved, removed and returning ones must still reach the chart.
   static bool TestChartFollowsPool()
   {
      CObjectPoolRenderer pool;
      pool.Initialize(0);
      string frames = DrawFrame(pool, 1.0, true) + DrawFrame(pool, 1.0, true) + DrawFrame(pool, 2.0, true) + DrawFrame(pool, 2.0, false) + DrawFrame(pool, 2.0, true);
      pool.Purge();
      frames += DrawFrame(pool, 2.0, true);
      pool.Purge();

      if(frames != "1.0+label 1.0+label 2.0+label 2.0 2.0+label 2.0+label ")
      {
         Print("  [FAIL] TestChartFollowsPool: ", frames);
         return false;
      }

      Print("  [PASS] TestChartFollowsPool Passed!");
      return true;
   }

   static bool TestDebugPanelFormatting()
   {
      SMarketContext context;
      context.Reset();
      context.structure.externalTrend = TREND_BULLISH;
      context.liquidity.sweepDirection = SWEEP_BULLISH;

      string output = CDebugPanel::FormatDebugContent(context, 60.0, 0.15);
      if(StringFind(output, "SENTINEL FRAMEWORK DEBUG PANEL") < 0 ||
         StringFind(output, StringFormat("Enum Trend #%d", (int)TREND_BULLISH)) < 0)
      {
         Print("  [FAIL] TestDebugPanelFormatting: Output missing required headers");
         return false;
      }

      Print("  [PASS] TestDebugPanelFormatting Passed!");
      return true;
   }

   static bool TestValidationModeInspection()
   {
      CValidationModeOverlay validationOverlay;
      validationOverlay.SetActive(true);
      validationOverlay.SelectCandle(15, TimeCurrent());

      if(!validationOverlay.IsActive() || validationOverlay.GetSelectedBarIndex() != 15)
      {
         Print("  [FAIL] TestValidationModeInspection: Selected candle index mismatch");
         return false;
      }

      SMarketContext context;
      context.Reset();
      MqlRates candle;
      ZeroMemory(candle);
      candle.time = D'2026.01.05 10:00';
      context.structure.recentBOSCount    = 1;
      context.structure.recentBOS[0].time = candle.time;
      context.structure.recentBOS[0].type = BREAK_BOS_BULLISH;
      string valOutput = CValidationModeOverlay::FormatCandle(context, candle);
      if(StringFind(valOutput, "2026.01.05 10:00") < 0 || StringFind(valOutput, "Marked: BOS up") < 0)
      {
         Print("  [FAIL] TestValidationModeInspection: Format output missing");
         return false;
      }

      Print("  [PASS] TestValidationModeInspection Passed!");
      return true;
   }
};
