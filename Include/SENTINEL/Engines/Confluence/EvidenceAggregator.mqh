//+------------------------------------------------------------------+
//|                                          EvidenceAggregator.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"
#include "ConfluenceTypes.mqh"
#include "ConfluenceConfiguration.mqh"

/// @class CEvidenceAggregator
/// @brief Turns the module snapshots into evidence for or against a direction.
/// Session, volume, market state and order flow stay neutral: the first two have no direction, and the other two
/// are worked out from the structure trend, so counting them would count one fact several times.
class CEvidenceAggregator
{
public:
   /// @brief Fills evidenceList and returns how many sources point in a direction.
   static int AggregateEvidence(const SMarketContext &context,
                                const SConfluenceConfiguration &config,
                                SEvidenceFactor &evidenceList[])
   {
      int activeCount = 0;

      if(config.enableStructure)
      {
         ENUM_TREND_TYPE trend = context.structure.externalTrend;
         ENUM_CONFLUENCE_BIAS bias = (trend == TREND_BULLISH) ? BIAS_BULLISH : (trend == TREND_BEARISH) ? BIAS_BEARISH : BIAS_NEUTRAL;
         activeCount += Set(evidenceList, EVIDENCE_MARKET_STRUCTURE, config.structureWeight, bias, context.structure.trendStrength / 100.0, "Market Structure: trend");
      }

      if(config.enableLiquidity)
      {
         ENUM_SWEEP_TYPE sweep = context.liquidity.sweepDirection;
         ENUM_CONFLUENCE_BIAS bias = (sweep == SWEEP_BULLISH) ? BIAS_BULLISH : (sweep == SWEEP_BEARISH) ? BIAS_BEARISH : BIAS_NEUTRAL;
         activeCount += Set(evidenceList, EVIDENCE_LIQUIDITY, config.liquidityWeight, bias, context.liquidity.sweepStrength / 100.0, "Liquidity: recent sweep");
      }

      if(config.enableOrderBlocks)
      {
         int bullish = 0;
         int total   = context.orderBlocks.activeBlocksCount;
         for(int i = 0; i < total; i++)
            if(context.orderBlocks.activeBlocks[i].direction == ORDERBLOCK_BULLISH) bullish++;
         activeCount += SetMajority(evidenceList, EVIDENCE_ORDER_BLOCK, config.orderBlockWeight, bullish, total - bullish, "Order Blocks");
      }

      if(config.enableFVG)
      {
         int bullish = 0, bearish = 0;
         for(int i = 0; i < context.fairValueGaps.activeGapsCount; i++)
         {
            if(context.fairValueGaps.activeGaps[i].fillPercentage >= 100.0) continue;
            if(context.fairValueGaps.activeGaps[i].direction == FVG_BULLISH) bullish++;
            else                                                             bearish++;
         }
         activeCount += SetMajority(evidenceList, EVIDENCE_FVG, config.fvgWeight, bullish, bearish, "Fair Value Gaps");
      }

      if(config.enableSession)
         Set(evidenceList, EVIDENCE_SESSION, config.sessionWeight, BIAS_NEUTRAL, 0.0, "Session: has no direction");
      if(config.enableMarketState)
         Set(evidenceList, EVIDENCE_MARKET_STATE, config.stateWeight, BIAS_NEUTRAL, 0.0, "Market State: repeats the structure trend");
      if(config.enableVolume)
         Set(evidenceList, EVIDENCE_VOLUME, config.volumeWeight, BIAS_NEUTRAL, 0.0, "Volume: has no direction");
      if(config.enableOrderFlow)
         Set(evidenceList, EVIDENCE_ORDER_FLOW, config.orderFlowWeight, BIAS_NEUTRAL, 0.0, "Order Flow: estimated from the structure trend");

      return activeCount;
   }

private:
   /// @brief More blocks or gaps on one side is evidence for it. The clearer the majority, the higher the confidence.
   static int SetMajority(SEvidenceFactor &evidenceList[], ENUM_EVIDENCE_SOURCE source, double weight, int bullish, int bearish, const string name)
   {
      int total = bullish + bearish;
      ENUM_CONFLUENCE_BIAS bias = (bullish > bearish) ? BIAS_BULLISH : (bearish > bullish) ? BIAS_BEARISH : BIAS_NEUTRAL;
      double confidence = (total > 0) ? (double)MathAbs(bullish - bearish) / total : 0.0;
      return Set(evidenceList, source, weight, bias, confidence, StringFormat("%s: %d bullish, %d bearish", name, bullish, bearish));
   }

   /// @return 1 if the source points in a direction, else 0
   static int Set(SEvidenceFactor &evidenceList[], ENUM_EVIDENCE_SOURCE source, double weight, ENUM_CONFLUENCE_BIAS bias, double confidence, const string description)
   {
      evidenceList[(int)source].source      = source;
      evidenceList[(int)source].weight      = weight;
      evidenceList[(int)source].bias        = bias;
      evidenceList[(int)source].score       = (double)(int)bias;
      evidenceList[(int)source].confidence  = MathMin(MathMax(confidence, 0.0), 1.0);
      evidenceList[(int)source].description = description;
      return (bias == BIAS_NEUTRAL) ? 0 : 1;
   }
};
