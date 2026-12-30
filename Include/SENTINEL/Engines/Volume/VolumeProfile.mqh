//+------------------------------------------------------------------+
//|                                                VolumeProfile.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"

#define VOLUME_PROFILE_STEPS 100
#define VOLUME_PROFILE_VALUE_PERCENT 70.0

/// @struct SVolumeProfile
/// @brief At which prices one day traded most. Tick volume: the number of price changes, not contracts.
struct SVolumeProfile
{
   bool     isReady;
   datetime dayTime;
   double   low;
   double   high;
   double   pointOfControl; ///< Middle of the busiest price step
   double   valueLow;       ///< The value area holds 70% of the volume
   double   valueHigh;

   void Reset() { ZeroMemory(this); }
};

/// @class CVolumeProfileCalculator
/// @brief Builds a profile from candles. Each candle's volume is spread evenly from its low to its high.
class CVolumeProfileCalculator
{
public:
   static bool Calculate(const SBarData &candles[], int first, int count, SVolumeProfile &profile)
   {
      profile.Reset();
      if(first < 0 || count <= 0 || first + count > ArraySize(candles))
         return false;

      double low = candles[first].low, high = candles[first].high;
      for(int i = first; i < first + count; i++)
      {
         low  = MathMin(low, candles[i].low);
         high = MathMax(high, candles[i].high);
      }
      double step = (high - low) / VOLUME_PROFILE_STEPS;
      if(low <= 0.0 || step <= 0.0)
         return false;

      double volume[VOLUME_PROFILE_STEPS];
      ArrayInitialize(volume, 0.0);
      double total = 0.0;
      for(int i = first; i < first + count; i++)
      {
         double range = candles[i].high - candles[i].low;
         int    from  = StepOf(candles[i].low, low, step);
         int    to    = StepOf(candles[i].high, low, step);
         total += (double)candles[i].tick_volume;
         for(int s = from; s <= to; s++)
         {
            double overlap = MathMin(candles[i].high, low + (s + 1) * step) - MathMax(candles[i].low, low + s * step);
            volume[s] += (range > 0.0) ? candles[i].tick_volume * MathMax(0.0, overlap) / range : (double)candles[i].tick_volume;
         }
      }
      if(total <= 0.0)
         return false;

      int busiest = ArrayMaximum(volume);
      int bottom  = busiest;
      int top     = busiest;
      double inside = volume[busiest];
      while(inside < total * VOLUME_PROFILE_VALUE_PERCENT / 100.0 && (bottom > 0 || top < VOLUME_PROFILE_STEPS - 1))
      {
         double above = (top < VOLUME_PROFILE_STEPS - 1) ? volume[top + 1] : -1.0;
         double below = (bottom > 0) ? volume[bottom - 1] : -1.0;
         inside += (above >= below) ? volume[++top] : volume[--bottom];
      }

      profile.isReady        = true;
      profile.dayTime        = candles[first].time;
      profile.low            = low;
      profile.high           = high;
      profile.pointOfControl = low + (busiest + 0.5) * step;
      profile.valueLow       = low + bottom * step;
      profile.valueHigh      = low + (top + 1) * step;
      return true;
   }

private:
   static int StepOf(double price, double low, double step)
   {
      return MathMax(0, MathMin(VOLUME_PROFILE_STEPS - 1, (int)MathFloor((price - low) / step)));
   }
};
