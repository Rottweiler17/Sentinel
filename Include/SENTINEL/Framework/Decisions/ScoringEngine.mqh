//+------------------------------------------------------------------+
//|                                           ScoringEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Features/FeatureSnapshot.mqh"

/// @class CScoringEngine
/// @brief Scores how active and one-sided the market is, 0 to 100 per input. It does not say which way to trade.
/// @details Uses raw feature values, so the configurable normalized range cannot change a score.
class CScoringEngine
{
private:
   static double Clamp(double value) { return MathMin(MathMax(value, 0.0), 100.0); }

public:
   /// @param useLiquidity Counts the liquidity score in the overall score. The other four always count.
   static void CalculateScores(const SFeatureSnapshot &features,
                               bool   useLiquidity,
                               double &outTrendScore,
                               double &outLiqScore,
                               double &outVolScore,
                               double &outOrderFlowScore,
                               double &outSessionScore,
                               double &outOverallScore)
   {
      outTrendScore     = Clamp(features.trendStrength.rawValue);
      outLiqScore       = Clamp(features.liquidityScore.rawValue);
      outVolScore       = Clamp(features.relativeVolume.rawValue * 50.0); // Average volume = 50, twice the average or more = 100
      outOrderFlowScore = Clamp(MathAbs(features.buyingPressure.rawValue - features.sellingPressure.rawValue)); // Same for up and down
      outSessionScore   = Clamp(features.sessionWeight.rawValue);

      double sum = outTrendScore + outVolScore + outOrderFlowScore + outSessionScore;
      outOverallScore = useLiquidity ? (sum + outLiqScore) / 5.0 : sum / 4.0;
   }
};
