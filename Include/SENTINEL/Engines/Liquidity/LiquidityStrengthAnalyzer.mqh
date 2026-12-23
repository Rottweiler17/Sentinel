//+------------------------------------------------------------------+
//|                                    LiquidityStrengthAnalyzer.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "LiquidityTypes.mqh"

/// @class CLiquidityStrengthAnalyzer
/// @brief Computes volume impact and liquidity quality scores for active pools.
class CLiquidityStrengthAnalyzer
{
public:
   /// @brief Share of finished levels that were swept (wick through, close back) rather than broken, 0 to 100.
   /// @param window Always the divisor, so a few early sweeps cannot look strong
   static double CalculateQualityScore(int sweptLevels, int window)
   {
      return (window > 0) ? MathMin(100.0 * sweptLevels / window, 100.0) : 0.0;
   }
};
