//+------------------------------------------------------------------+
//|                                             ConfluenceEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @class CScoreAgreementCalculator
/// @brief Measures agreement/alignment across all scoring dimensions.
class CScoreAgreementCalculator
{
public:
   /// @param mean Average of the scores that count
   static double CalculateConfluence(double mean, bool useLiquidity, double trend, double liq, double vol, double orderFlow, double session)
   {
      // Simple variance-based agreement metric
      double varSum = MathPow(trend - mean, 2) + MathPow(vol - mean, 2) +
                      MathPow(orderFlow - mean, 2) + MathPow(session - mean, 2);
      if(useLiquidity)
         varSum += MathPow(liq - mean, 2);

      double stdDev = MathSqrt(varSum / (useLiquidity ? 5.0 : 4.0));

      // High standard deviation = low confluence, low standard deviation = high confluence
      double score = 100.0 - (stdDev * 2.0);
      return MathMin(MathMax(score, 0.0), 100.0);
   }
};
