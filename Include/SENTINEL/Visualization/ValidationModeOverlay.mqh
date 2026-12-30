//+------------------------------------------------------------------+
//|                                        ValidationModeOverlay.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Framework/Context/MarketContext.mqh"
#include "VisualizationTypes.mqh"

/// @class CValidationModeOverlay
/// @brief Enables interactive snapshot inspection on selected historical candles.
class CValidationModeOverlay
{
private:
   bool     m_active;
   int      m_selectedBarIndex;
   datetime m_selectedBarTime;

public:
   CValidationModeOverlay() : m_active(false), m_selectedBarIndex(-1), m_selectedBarTime(0) {}

   /// @brief Enables or disables validation mode.
   void SetActive(bool active) { m_active = active; }

   /// @brief Checks if validation mode is active.
   bool IsActive() const { return m_active; }

   /// @brief Selects a candle, or clears the selection when it is selected already.
   void SelectCandle(int barIdx, datetime barTime)
   {
      bool isSame = (barTime == m_selectedBarTime);
      m_selectedBarIndex = isSame ? -1 : barIdx;
      m_selectedBarTime  = isSame ? 0 : barTime;
   }

   /// @brief Returns selected bar index.
   int GetSelectedBarIndex() const { return m_selectedBarIndex; }

   /// @brief Returns selected bar timestamp.
   datetime GetSelectedBarTime() const { return m_selectedBarTime; }

   /// @brief Describes one candle: its prices and what Sentinel marked on it.
   static string FormatCandle(const SMarketContext &context, const MqlRates &candle)
   {
      string marks = CandleMarks(context, candle.time);
      return StringFormat(" SELECTED CANDLE %s (click it again to close):\n O %s  H %s  L %s  C %s  Vol %d\n Marked: %s\n",
                          TimeToString(candle.time, TIME_DATE | TIME_MINUTES), DoubleToString(candle.open, _Digits), DoubleToString(candle.high, _Digits),
                          DoubleToString(candle.low, _Digits), DoubleToString(candle.close, _Digits), (int)candle.tick_volume,
                          (marks == "" ? "nothing (only the newest marks are kept)" : marks));
   }

   /// @brief Marks still held in the snapshots for the candle that opened at `time`.
   static string CandleMarks(const SMarketContext &context, datetime time)
   {
      string marks = "";
      for(int i = 0; i < context.structure.recentSwingsCount; i++)
         if(context.structure.recentSwings[i].time == time)
            Add(marks, context.structure.recentSwings[i].type == SWING_TYPE_HIGH ? "swing high" : "swing low");
      for(int i = 0; i < context.structure.recentBOSCount; i++)
         if(context.structure.recentBOS[i].time == time)
            Add(marks, context.structure.recentBOS[i].type == BREAK_BOS_BULLISH ? "BOS up" : "BOS down");
      for(int i = 0; i < context.structure.recentCHOCHCount; i++)
         if(context.structure.recentCHOCH[i].time == time)
            Add(marks, context.structure.recentCHOCH[i].type == BREAK_CHOCH_BULLISH ? "CHOCH up" : "CHOCH down");
      if(context.liquidity.latestSweep.sweepType != SWEEP_NONE && context.liquidity.latestSweep.sweepTime == time)
         Add(marks, context.liquidity.latestSweep.sweepType == SWEEP_BULLISH ? "sweep of lows" : "sweep of highs");
      for(int i = 0; i < context.orderBlocks.activeBlocksCount; i++)
         if(context.orderBlocks.activeBlocks[i].creationTime == time)
            Add(marks, context.orderBlocks.activeBlocks[i].direction == ORDERBLOCK_BULLISH ? "bullish order block" : "bearish order block");
      for(int i = 0; i < context.fairValueGaps.activeGapsCount; i++)
         if(context.fairValueGaps.activeGaps[i].creationTime == time)
            Add(marks, context.fairValueGaps.activeGaps[i].direction == FVG_BULLISH ? "bullish FVG" : "bearish FVG");
      for(int i = 0; i < context.ictModels.flippedCount; i++)
         if(context.ictModels.flipped[i].flipTime == time)
            Add(marks, context.ictModels.flipped[i].isGap ? "gap turned inverse" : "block turned breaker");
      if(context.ictModels.day.judasTime == time)      Add(marks, "Judas swing");
      if(context.ictModels.day.expansionTime == time)  Add(marks, "PO3 expansion");
      if(context.ictModels.turtleSoup.time == time)    Add(marks, "Turtle Soup");
      if(context.ictModels.silverBullet.gapTime == time) Add(marks, "Silver Bullet gap");
      return marks;
   }

private:
   static void Add(string &list, const string item)
   {
      list += (list == "" ? "" : ", ") + item;
   }
};
