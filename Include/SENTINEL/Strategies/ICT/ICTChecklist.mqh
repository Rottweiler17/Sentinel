//+------------------------------------------------------------------+
//|                                                 ICTChecklist.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"
#include "ICTValidationTypes.mqh"

/// @class CICTChecklist
/// @brief Checks 8 ICT conditions in the direction of the structure trend. Describes the chart; it is not a signal.
class CICTChecklist
{
public:
   /// @brief Fills conditions[]. Without a trend, the conditions that need a direction are missing.
   static void EvaluateChecklist(const SMarketContext &context, SICTConditionResult &conditions[])
   {
      bool isUp   = (context.structure.externalTrend == TREND_BULLISH);
      bool isDown = (context.structure.externalTrend == TREND_BEARISH);
      bool hasTrend = (isUp || isDown);

      // A shift is a CHOCH that no later BOS has followed yet
      SCHOCHData shift = context.structure.latestCHOCH;
      bool isShift = hasTrend && shift.time > 0 && shift.time >= context.structure.latestBOS.time &&
                     shift.type == (isUp ? BREAK_CHOCH_BULLISH : BREAK_CHOCH_BEARISH);
      Set(conditions, ICT_COND_MARKET_STRUCTURE_SHIFT, 1.0, isShift);

      Set(conditions, ICT_COND_LIQUIDITY_SWEEP, 0.95, hasTrend && context.liquidity.sweepDirection == (isUp ? SWEEP_BULLISH : SWEEP_BEARISH));

      bool hasBlock = false;
      for(int i = 0; hasTrend && i < context.orderBlocks.activeBlocksCount && !hasBlock; i++)
         hasBlock = (context.orderBlocks.activeBlocks[i].direction == (isUp ? ORDERBLOCK_BULLISH : ORDERBLOCK_BEARISH));
      Set(conditions, ICT_COND_ORDER_BLOCK_PRESENT, 0.90, hasBlock);

      bool hasGap = false;
      for(int i = 0; hasTrend && i < context.fairValueGaps.activeGapsCount && !hasGap; i++)
         hasGap = (context.fairValueGaps.activeGaps[i].direction == (isUp ? FVG_BULLISH : FVG_BEARISH));
      Set(conditions, ICT_COND_FVG_PRESENT, 0.85, hasGap);

      ENUM_MARKET_SESSION session = context.session.currentSession;
      Set(conditions, ICT_COND_KILLZONE_SESSION, 0.80, session == SESSION_MKT_LONDON || session == SESSION_MKT_NEWYORK ||
                                                       session == SESSION_MKT_OVERLAP_LDN_NY || session == SESSION_MKT_OVERLAP_ASIA_LDN);

      Set(conditions, ICT_COND_MARKET_STATE, 0.75, context.state.currentState == STATE_ENV_TRENDING_BULLISH || context.state.currentState == STATE_ENV_TRENDING_BEARISH);

      double score = context.confluence.overallConfluenceScore;
      Set(conditions, ICT_COND_CONFLUENCE_SCORE, 0.90, hasTrend && (isUp ? score : -score) >= 0.50 && context.confluence.alignmentScore >= 0.50);

      ENUM_RANGE_AREA area = context.dealingRange.AreaOf(context.marketData.bid);
      Set(conditions, ICT_COND_DEALING_RANGE_SIDE, 0.85, (isUp && context.dealingRange.direction == TREND_BULLISH && area == RANGE_AREA_DISCOUNT) ||
                                                         (isDown && context.dealingRange.direction == TREND_BEARISH && area == RANGE_AREA_PREMIUM));
   }

   static string ConditionName(ENUM_ICT_CONDITION condition)
   {
      switch(condition)
      {
         case ICT_COND_MARKET_STRUCTURE_SHIFT: return "structure shift";
         case ICT_COND_LIQUIDITY_SWEEP:        return "sweep";
         case ICT_COND_ORDER_BLOCK_PRESENT:    return "order block";
         case ICT_COND_FVG_PRESENT:            return "FVG";
         case ICT_COND_KILLZONE_SESSION:       return "London/New York session";
         case ICT_COND_MARKET_STATE:           return "strong trend";
         case ICT_COND_CONFLUENCE_SCORE:       return "confluence";
         case ICT_COND_DEALING_RANGE_SIDE:     return "discount/premium side";
      }
      return "unknown";
   }

private:
   static void Set(SICTConditionResult &conditions[], ENUM_ICT_CONDITION condition, double weight, bool satisfied)
   {
      conditions[(int)condition].condition   = condition;
      conditions[(int)condition].weight      = weight;
      conditions[(int)condition].satisfied   = satisfied;
      conditions[(int)condition].score       = satisfied ? 1.0 : 0.0;
      conditions[(int)condition].description = ConditionName(condition);
   }
};
