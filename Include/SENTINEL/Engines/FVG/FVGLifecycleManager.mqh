//+------------------------------------------------------------------+
//|                                          FVGLifecycleManager.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"
#include "FVGTypes.mqh"
#include "FVGConfiguration.mqh"

/// @class CFVGLifecycleManager
/// @brief Applies one closed candle to a gap: visits, partial fill, complete fill and expiry.
class CFVGLifecycleManager
{
public:
   static void UpdateLifecycle(const SBarData &candle, const CFVGConfiguration &config, SFairValueGap &gap)
   {
      if(!gap.IsOpen())
         return;

      gap.ageCandles++;
      if(gap.lifecycleState == FVG_STATE_CREATED)
         gap.lifecycleState = FVG_STATE_ACTIVE;

      // Price comes back down into a bullish gap and back up into a bearish one
      double depth = (gap.direction == FVG_BULLISH) ? gap.upperPrice - candle.low : candle.high - gap.lowerPrice;
      bool isTouching = (depth >= 0.0);
      if(isTouching && !gap.isTouching)
         gap.touchCount++;
      gap.isTouching = isTouching;

      bool isFilled = (gap.direction == FVG_BULLISH) ? candle.low <= gap.lowerPrice : candle.high >= gap.upperPrice;
      if(isFilled)
         gap.fillPercentage = 100.0;
      else if(isTouching && gap.gapSize > 0.0)
         gap.fillPercentage = MathMax(gap.fillPercentage, 100.0 * depth / gap.gapSize);
      gap.freshness = 100.0 - gap.fillPercentage;

      if(isFilled)
         gap.lifecycleState = FVG_STATE_COMPLETELY_FILLED;
      else if(gap.ageCandles >= config.MaxAgeCandles())
         gap.lifecycleState = FVG_STATE_EXPIRED;
      else if(gap.fillPercentage >= config.PartialFillRatio())
         gap.lifecycleState = FVG_STATE_PARTIALLY_FILLED;
   }
};
