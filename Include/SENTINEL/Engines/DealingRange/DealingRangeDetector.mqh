//+------------------------------------------------------------------+
//|                                         DealingRangeDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"
#include "DealingRangeTypes.mqh"

/// @class CDealingRangeDetector
/// @brief Measures the dealing range from closed candles. Keeps no state, so a reload gives the same range.
class CDealingRangeDetector
{
public:
   /// @param candles Closed candles, oldest first.
   /// @param swingPrice Price of the swing that was broken.
   /// @return false if there is no range: candles are missing, or a candle closed back through the start.
   static bool Detect(const SBarData &candles[], ENUM_TREND_TYPE direction, datetime breakTime, double swingPrice, double point, SDealingRange &range)
   {
      range.Reset();
      bool isUp    = (direction == TREND_BULLISH);
      int  newest  = ArraySize(candles) - 1;
      int  breakAt = newest;
      while(breakAt >= 0 && candles[breakAt].time != breakTime) breakAt--;

      int swingAt = breakAt - 1;
      while(swingAt >= 0 && MathAbs((isUp ? candles[swingAt].high : candles[swingAt].low) - swingPrice) > point / 2.0) swingAt--;
      if(swingAt < 0)
         return false;

      // Turning point between the broken swing and the break. The last one counts if several are equal.
      int start = swingAt + 1;
      for(int i = start + 1; i <= breakAt; i++)
         if(isUp ? candles[i].low <= candles[start].low : candles[i].high >= candles[start].high) start = i;

      double startPrice = isUp ? candles[start].low : candles[start].high;
      int    extreme    = start;
      for(int i = start; i <= newest; i++)
      {
         if(i > breakAt && (isUp ? candles[i].close < startPrice : candles[i].close > startPrice))
            return false;
         if(isUp ? candles[i].high > candles[extreme].high : candles[i].low < candles[extreme].low) extreme = i;
      }

      range.direction   = direction;
      range.high        = isUp ? candles[extreme].high : startPrice;
      range.low         = isUp ? startPrice : candles[extreme].low;
      range.startTime   = candles[start].time;
      range.extremeTime = candles[extreme].time;
      range.breakTime   = breakTime;
      range.isActive    = (range.high > range.low);
      return range.isActive;
   }
};
