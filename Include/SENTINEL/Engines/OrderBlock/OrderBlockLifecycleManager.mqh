//+------------------------------------------------------------------+
//|                                   OrderBlockLifecycleManager.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"
#include "OrderBlockTypes.mqh"
#include "OrderBlockConfiguration.mqh"

/// @class COrderBlockLifecycleManager
/// @brief Applies one closed candle to a block: retests, mitigation, invalidation and expiry.
class COrderBlockLifecycleManager
{
public:
   static void UpdateLifecycle(const SBarData &candle, const COrderBlockConfiguration &config, SOrderBlock &block)
   {
      if(!block.IsStanding())
         return;

      block.ageCandles++;
      if(block.lifecycleState == ORDERBLOCK_STATE_CREATED)
         block.lifecycleState = ORDERBLOCK_STATE_ACTIVE;

      bool isBullish  = (block.direction == ORDERBLOCK_BULLISH);
      bool isTouching = isBullish ? candle.low <= block.upperPrice : candle.high >= block.lowerPrice;
      if(isTouching && !block.isTouching)
      {
         block.retestCount++;
         block.freshness      = MathMax(0.0, 100.0 * (1.0 - (double)block.retestCount / config.RetestLimit()));
         block.lifecycleState = ORDERBLOCK_STATE_RETESTED;
      }
      block.isTouching = isTouching;

      if(isBullish ? candle.close < block.lowerPrice : candle.close > block.upperPrice)
      {
         block.lifecycleState = ORDERBLOCK_STATE_INVALIDATED; // Closed through: it did not hold
      }
      else if(isBullish ? candle.low <= block.midPrice : candle.high >= block.midPrice)
      {
         block.isMitigated    = true;
         block.lifecycleState = ORDERBLOCK_STATE_MITIGATED;
      }
      else if(block.retestCount >= config.RetestLimit() || block.ageCandles >= config.MaxAgeCandles())
      {
         block.lifecycleState = ORDERBLOCK_STATE_EXPIRED;
      }
   }
};
