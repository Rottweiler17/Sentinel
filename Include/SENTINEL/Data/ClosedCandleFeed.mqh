//+------------------------------------------------------------------+
//|                                             ClosedCandleFeed.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "MarketDataSnapshot.mqh"

/// @class CClosedCandleFeed
/// @brief Hands an engine every closed candle it has not seen yet, oldest first.
class CClosedCandleFeed
{
public:
   /// @param lastTime Newest candle already applied, 0 at start-up.
   /// @param backfill Closed candles wanted at start-up. Needs a symbol; without one only the newest candle is given.
   /// @return Number of candles, 0 if nothing is new, -1 if history is not ready and should be retried.
   static int Collect(const SMarketDataSnapshot &market, datetime lastTime, int backfill, SBarData &candles[])
   {
      ArrayResize(candles, 0);
      datetime newest = market.previousCandle.time;
      if(newest <= lastTime)
         return 0;

      bool isFirst  = (lastTime == 0);
      bool isBehind = (!isFirst && newest - lastTime > PeriodSeconds(market.timeframe));
      if(market.symbol != "" && (isFirst || isBehind))
      {
         MqlRates rates[];
         ArraySetAsSeries(rates, false); // Oldest first
         int count = isFirst ? CopyRates(market.symbol, market.timeframe, newest, backfill, rates)
                             : CopyRates(market.symbol, market.timeframe, lastTime + 1, newest, rates);
         if(count <= 0)
            return -1;

         ArrayResize(candles, count);
         for(int i = 0; i < count; i++)
         {
            candles[i].time        = rates[i].time;
            candles[i].open        = rates[i].open;
            candles[i].high        = rates[i].high;
            candles[i].low         = rates[i].low;
            candles[i].close       = rates[i].close;
            candles[i].tick_volume = rates[i].tick_volume;
            candles[i].spread      = rates[i].spread;
            candles[i].real_volume = rates[i].real_volume;
         }
         return count;
      }

      ArrayResize(candles, 1);
      candles[0] = market.previousCandle;
      return 1;
   }

   /// @brief Average high-low range of up to `length` candles ending at `last`. `candles` is oldest first.
   static double AverageRange(const SBarData &candles[], int last, int length)
   {
      double sum  = 0.0;
      int    used = 0;
      for(int i = last; i >= 0 && used < length; i--, used++)
         sum += candles[i].high - candles[i].low;
      return (used > 0) ? sum / used : 0.0;
   }
};
