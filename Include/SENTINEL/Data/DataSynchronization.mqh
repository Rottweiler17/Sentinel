//+------------------------------------------------------------------+
//|                                          DataSynchronization.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "BarCache.mqh"
#include "SeriesValidation.mqh"

/// @class CDataSynchronization
/// @brief Synchronizes bar history from MT5 API into CBarCache without freezing execution.
class CDataSynchronization
{
public:
   /// @brief Syncs bar history for symbol and timeframe into target CBarCache.
   static bool SyncHistory(const string symbol, ENUM_TIMEFRAMES tf, CBarCache *cache, int count = 500)
   {
      if(cache == NULL) return false;

      MqlRates rates[];
      ArraySetAsSeries(rates, true);

      int copied = CopyRates(symbol, tf, 0, count, rates);
      if(copied <= 0) return false;

      cache.Clear();
      for(int i = copied - 1; i >= 0; i--)
      {
         SBarData bar = ToBar(rates[i]);
         if(CSeriesValidation::IsValidBar(bar))
         {
            cache.AddBar(bar);
         }
      }

      ArrayFree(rates);
      return (cache.Size() > 0);
   }

   /// @brief Brings the cache up to date on a tick: refreshes the forming candle and appends new ones, keeping history.
   static bool UpdateLatest(const string symbol, ENUM_TIMEFRAMES tf, CBarCache *cache, int fullCount = 500)
   {
      if(cache == NULL) return false;
      SBarData newest;
      if(!cache.GetCurrentBar(newest))
         return SyncHistory(symbol, tf, cache, fullCount);

      int shift = iBarShift(symbol, tf, newest.time, true);
      if(shift < 0 || shift >= fullCount)
         return SyncHistory(symbol, tf, cache, fullCount); // History changed or the gap is too long

      MqlRates rates[];
      ArraySetAsSeries(rates, false);
      int copied = CopyRates(symbol, tf, 0, shift + 1, rates);
      if(copied != shift + 1) return false; // Not synchronized yet; retried on the next tick

      for(int i = 0; i < copied; i++)
      {
         SBarData bar = ToBar(rates[i]);
         if(!CSeriesValidation::IsValidBar(bar)) continue;
         if(bar.time == newest.time)     cache.ReplaceCurrentBar(bar);
         else if(bar.time > newest.time) cache.AddBar(bar);
      }
      return true;
   }

private:
   static SBarData ToBar(const MqlRates &rate)
   {
      SBarData bar;
      bar.time        = rate.time;
      bar.open        = rate.open;
      bar.high        = rate.high;
      bar.low         = rate.low;
      bar.close       = rate.close;
      bar.tick_volume = rate.tick_volume;
      bar.spread      = rate.spread;
      bar.real_volume = rate.real_volume;

      return bar;
   }
};
