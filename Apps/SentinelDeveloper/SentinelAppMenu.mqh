//+------------------------------------------------------------------+
//|                                              SentinelAppMenu.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Include/SENTINEL/Framework/Decisions/ActivityGuide.mqh"
#include "../../Include/SENTINEL/Visualization/VisualizationEngine.mqh"
#include "../../Include/SENTINEL/Strategies/ICT/ICTValidationModule.mqh"
#include "SentinelAppPerformanceTracker.mqh"

#define PANEL_LINE  "--------------------------------\n"
#define PANEL_LIMIT 2045 ///< MT5 cuts chart comments here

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
                                      const SICTValidationSnapshot &checklist,
                                      const SSentinelAppPerformanceMetrics &perf,
                                      const SVisualizationSnapshot &visSnap)
   {
      string trendStr = "UNKNOWN";
      if(context.structure.externalTrend == TREND_BULLISH) trendStr = "BULLISH";
      else if(context.structure.externalTrend == TREND_BEARISH) trendStr = "BEARISH";
      else if(context.structure.externalTrend == TREND_NEUTRAL) trendStr = "RANGE";

      string panel = " SENTINEL DEVELOPER (read-only)\n";
      panel += StringFormat(" Symbol:           %-10s | Timeframe: %s\n", _Symbol, StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7));
      panel += StringFormat(" Tick Time:        %s\n", TimeToString(context.timestamp, TIME_DATE|TIME_SECONDS));
      panel += PANEL_LINE;
      panel += " LAYERS (press the key):\n";
      panel += StringFormat(" %s Structure ('S')   %s Liquidity ('L')\n",
                            (visSnap.layerActive[LAYER_STRUCTURE] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_LIQUIDITY] ? "[X]" : "[ ]"));
      panel += StringFormat(" %s OrderBlocks ('O')  %s FVG ('F')\n",
                            (visSnap.layerActive[LAYER_ORDER_BLOCKS] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_FVG] ? "[X]" : "[ ]"));
      panel += StringFormat(" %s Dealing Range ('D')   %s Sessions ('E')\n",
                            (visSnap.layerActive[LAYER_DEALING_RANGE] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_SESSIONS] ? "[X]" : "[ ]"));
      panel += StringFormat(" %s ICT Models ('M')   %s Volume ('V')\n",
                            (visSnap.layerActive[LAYER_ICT_MODELS] ? "[X]" : "[ ]"),
                            (visSnap.layerActive[LAYER_VOLUME] ? "[X]" : "[ ]"));
      panel += PANEL_LINE;
      panel += " MARKET ACTIVITY GUIDE (last closed candle):\n";
      if(!CActivityGuide::IsSupportedTimeframe((ENUM_TIMEFRAMES)_Period))
      {
         panel += " Activity:         DO NOT USE ON THIS TIMEFRAME\n";
         panel += " Switch the chart to M5 or M15.\n";
      }
      else
      {
         panel += StringFormat(" Activity:         %s", CActivityGuide::LevelName(activity.level));
         if(activity.level != ACTIVITY_UNKNOWN)
         {
            panel += StringFormat(" (score %.0f of 100)\n", activity.score);
            panel += StringFormat(" Trend %.0f | Volume %.0f | Order flow %.0f | Session %.0f", activity.trendScore, activity.volumeScore, activity.orderFlowScore, activity.sessionScore);
         }
         panel += "\n Shows how much price may move, NOT which way.\n";
         if(!CActivityGuide::IsSupportedSymbol(_Symbol))
            panel += " Only measured on gold, not on this symbol.\n";
      }
      panel += PANEL_LINE;
      panel += FormatMarketNow(context.session, context.state);
      panel += PANEL_LINE;
      panel += FormatDealingRange(context.dealingRange, context.marketData.bid);
      panel += PANEL_LINE;
      panel += FormatChecklist(checklist, context.structure.externalTrend);
      panel += PANEL_LINE;
      panel += FormatModels(context.ictModels);
      panel += StringFormat(" STRUCTURE: %s | BOS %d | CHOCH %d | Candles %d\n", trendStr, context.structure.totalBOS, context.structure.totalCHOCH, context.structure.barsProcessed);
      panel += FormatLevels("Latest swings:", context.structure.latestSwingLow.price, context.structure.latestSwingHigh.price);
      panel += PANEL_LINE;
      panel += StringFormat(" Last tick: %.2f ms (drawing %.2f) | Slowest: %.0f ms\n Memory: %d MB | Objects: %d of %d\n", perf.tickProcessingMs, perf.renderingMs, perf.slowestTickMs, perf.memoryUsedMb, visSnap.totalActiveObjects, visSnap.poolSize);
      if(visSnap.selectedValidationTime > 0)
      {
         MqlRates candle[];
         if(CopyRates(_Symbol, _Period, visSnap.selectedValidationTime, 1, candle) == 1)
            panel = CValidationModeOverlay::FormatCandle(context, candle[0]) + PANEL_LINE + panel;
      }
      return panel;
   }

   static string FormatMarketNow(const SSessionSnapshot &session, const SMarketStateSnapshot &state)
   {
      string text = StringFormat(" MARKET NOW:\n Session: %s", CSessionDetector::SessionName(session.currentSession));
      if(session.sessionOpenTime > 0)
         text += StringFormat(" (%s - %s broker time)", TimeToString(session.sessionOpenTime, TIME_MINUTES), TimeToString(session.sessionCloseTime, TIME_MINUTES));
      text += (state.rangeRatio > 0.0) ? StringFormat("\n Candle size: %.2fx usual, %s\n", state.rangeRatio, VolatilityName(state.volatilityRating)) : "\n Candle size: waiting for history\n";
      text += FormatLevels("Previous day: ", session.referenceLevels.prevDayLow, session.referenceLevels.prevDayHigh);
      return text + FormatLevels("Previous week:", session.referenceLevels.prevWeekLow, session.referenceLevels.prevWeekHigh);
   }

   static string FormatLevels(const string name, double low, double high)
   {
      if(high <= 0.0) return StringFormat(" %s waiting for history\n", name);
      return StringFormat(" %s %s - %s\n", name, DoubleToString(low, _Digits), DoubleToString(high, _Digits));
   }

   static string VolatilityName(ENUM_VOLATILITY_RATING rating)
   {
      return (rating == VOLATILITY_HIGH) ? "HIGH" : (rating == VOLATILITY_LOW) ? "LOW" : "normal";
   }

   static string FormatChecklist(const SICTValidationSnapshot &checklist, ENUM_TREND_TYPE trend)
   {
      if(trend != TREND_BULLISH && trend != TREND_BEARISH)
         return " ICT CHECKLIST: no trend to check\n";

      string missing = "";
      for(int i = 0; i < (int)ICT_CONDITION_COUNT; i++)
         if(!checklist.conditions[i].satisfied)
            missing += (missing == "" ? "" : ", ") + CICTChecklist::ConditionName((ENUM_ICT_CONDITION)i);
      return StringFormat(" ICT CHECKLIST (%s trend): %d of %d present\n Missing: %s\n A description, NOT a signal.\n", (trend == TREND_BULLISH ? "up" : "down"),
                          checklist.satisfiedCount, (int)ICT_CONDITION_COUNT, (missing == "" ? "none" : missing));
   }

   /// @brief Kept short: the panel has little room left.
   static string FormatModels(const SICTModelSnapshot &models)
   {
      string text = " ICT MODELS (NOT signals):\n Today: " + PhaseName(models.day) + "\n";
      text += StringFormat(" Breakers: %d | Inverse gaps: %d\n", models.breakerCount, models.inverseGapCount);
      text += FormatLevels("20-day range:", models.low20, models.high20);
      if(!models.previousDay.isReady)
         return text + " Volume yesterday: waiting for history\n";
      return text + StringFormat(" Volume yesterday: POC %s, area %s - %s\n", DoubleToString(models.previousDay.pointOfControl, _Digits),
                                 DoubleToString(models.previousDay.valueLow, _Digits), DoubleToString(models.previousDay.valueHigh, _Digits));
   }

   static string PhaseName(const SDayModel &day)
   {
      string side = (day.judasDirection > 0) ? "up" : "down";
      switch(day.phase)
      {
         case DAY_PHASE_BEFORE:       return "before the Asian range";
         case DAY_PHASE_ACCUMULATION: return "Asian range forming";
         case DAY_PHASE_WAITING:      return "inside the Asian range";
         case DAY_PHASE_MANIPULATION: return day.passedHigh ? "above the Asian range" : "below the Asian range";
         case DAY_PHASE_JUDAS:        return "Judas swing " + side;
         case DAY_PHASE_EXPANSION:    return "PO3 expansion " + side;
         case DAY_PHASE_NO_PATTERN:   return "no Judas swing";
      }
      return "not known (needs M1 to H1)";
   }

   static string FormatDealingRange(const SDealingRange &range, double price)
   {
      string text = " DEALING RANGE (latest structure break):\n";
      if(!range.isActive)
         return text + " None. Waiting for the next break.\n";

      text += StringFormat(" Range (%s):       %.2f - %.2f | Middle: %.2f\n", (range.direction == TREND_BULLISH ? "up" : "down"), range.low, range.high, range.Equilibrium());
      text += StringFormat(" Price now:        %.0f%% of the range, %s\n", range.PositionPercent(price), AreaName(range.AreaOf(price)));
      text += StringFormat(" OTE zone:         %.2f - %.2f | Price is %s\n", range.OTELower(), range.OTEUpper(), (range.IsInOTE(price) ? "INSIDE" : "outside"));
      return text + " Shows where price is, NOT a buy or sell signal.\n";
   }

   static string AreaName(ENUM_RANGE_AREA area)
   {
      switch(area)
      {
         case RANGE_AREA_BELOW:       return "BELOW THE RANGE";
         case RANGE_AREA_DISCOUNT:    return "DISCOUNT";
         case RANGE_AREA_EQUILIBRIUM: return "EQUILIBRIUM";
         case RANGE_AREA_PREMIUM:     return "PREMIUM";
         case RANGE_AREA_ABOVE:       return "ABOVE THE RANGE";
      }
      return "NONE";
   }
};
