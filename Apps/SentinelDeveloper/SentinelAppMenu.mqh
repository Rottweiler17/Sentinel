//+------------------------------------------------------------------+
//|                                              SentinelAppMenu.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Include/SENTINEL/Framework/Decisions/ActivityGuide.mqh"
#include "../../Include/SENTINEL/Visualization/VisualizationEngine.mqh"
#include "SentinelAppPerformanceTracker.mqh"

/// @class CSentinelAppMenu
/// @brief Developer panel controls & overlay toggle menu system.
class CSentinelAppMenu
{
private:
   long m_chartId;
   int  m_posX;
   int  m_posY;

public:
   CSentinelAppMenu() : m_chartId(0), m_posX(20), m_posY(30) {}

   void Initialize(long chartId, int x = 20, int y = 30)
   {
      m_chartId = chartId;
      m_posX    = x;
      m_posY    = y;
   }

   /// @brief Formats Developer Panel content string detailing state, metrics, and telemetry.
   static string FormatDeveloperPanel(const SMarketContext &context,
                                      const SActivityReading &activity,
                                      const SSentinelAppPerformanceMetrics &perf,
                                      const SVisualizationSnapshot &visSnap)
   {
      string trendStr = "UNKNOWN";
      if(context.structure.externalTrend == TREND_BULLISH) trendStr = "BULLISH";
      else if(context.structure.externalTrend == TREND_BEARISH) trendStr = "BEARISH";
      else if(context.structure.externalTrend == TREND_NEUTRAL) trendStr = "RANGE";

      string panel = "======================================================\n";
      panel += "       SENTINEL FRAMEWORK DEVELOPER APPLICATION       \n";
      panel += " Version: 1.0.0-DEV | Build: 2026.08.07 | Sprint 1: Structure\n";
      panel += "======================================================\n";
      panel += StringFormat(" Symbol:           %-10s | Timeframe: %s\n", _Symbol, StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7));
      panel += StringFormat(" Tick Time:        %s\n", TimeToString(context.timestamp, TIME_DATE|TIME_SECONDS));
      panel += "------------------------------------------------------\n";
      panel += " DEVELOPER CONTROL PANEL (LAYER TOGGLES):\n";
      panel += StringFormat(" %s Structure ('S')   %s Liquidity ('L')\n",
                            (visSnap.layerActive[LAYER_STRUCTURE] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_LIQUIDITY] ? "[X]" : "[ ]"));
      panel += StringFormat(" %s OrderBlocks ('O')  %s FVG ('F')\n",
                            (visSnap.layerActive[LAYER_ORDER_BLOCKS] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_FVG] ? "[X]" : "[ ]"));
      panel += "------------------------------------------------------\n";
      panel += " MARKET ACTIVITY GUIDE (last closed candle):\n";
      panel += StringFormat(" Activity:         %s", CActivityGuide::LevelName(activity.level));
      if(activity.level != ACTIVITY_UNKNOWN)
      {
         panel += StringFormat(" (score %.0f of 100)\n", activity.score);
         panel += StringFormat(" Trend %.0f | Volume %.0f | Order flow %.0f | Session %.0f", activity.trendScore, activity.volumeScore, activity.orderFlowScore, activity.sessionScore);
      }
      panel += "\n Shows how much price may move, NOT which way.\n";
      if(StringFind(_Symbol, "XAU") < 0)
         panel += " Only measured on gold, not on this symbol.\n";
      else if(_Period != PERIOD_M5 && _Period != PERIOD_M15)
         panel += " Most reliable on M5 and M15.\n";
      panel += "------------------------------------------------------\n";
      panel += " STRUCTURE ENGINE ANALYTICS (SPRINT 1):\n";
      panel += StringFormat(" Structure Trend:  %-10s | Closed bars analysed: %d\n", trendStr, context.structure.barsProcessed);
      panel += StringFormat(" Swings (total):   %d major, %d minor | drawn: %d\n", context.structure.totalMajorSwings, context.structure.totalMinorSwings, context.structure.recentSwingsCount);
      panel += StringFormat(" BOS (total):      %d | drawn: %d\n", context.structure.totalBOS, context.structure.recentBOSCount);
      panel += StringFormat(" CHOCH (total):    %d | drawn: %d\n", context.structure.totalCHOCH, context.structure.recentCHOCHCount);
      if(context.structure.latestSwingHigh.price > 0.0)
         panel += StringFormat(" Latest Swing High: %.2f (Bar %s)\n", context.structure.latestSwingHigh.price, TimeToString(context.structure.latestSwingHigh.time, TIME_DATE|TIME_MINUTES));
      if(context.structure.latestSwingLow.price > 0.0)
         panel += StringFormat(" Latest Swing Low:  %.2f (Bar %s)\n", context.structure.latestSwingLow.price, TimeToString(context.structure.latestSwingLow.time, TIME_DATE|TIME_MINUTES));
      panel += "------------------------------------------------------\n";
      panel += " PERFORMANCE & RENDERING TELEMETRY:\n";
      panel += StringFormat(" Tick Latency:     %.2f ms | Framework FPS: %.1f FPS\n", perf.tickProcessingMs, perf.currentFps);
      panel += StringFormat(" Chart Objects:    %d active / %d pool size\n", visSnap.totalActiveObjects, visSnap.poolSize);
      panel += "======================================================\n";
      return panel;
   }
};
