//+------------------------------------------------------------------+
//|                                           MarketStateAnalyzer.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"
#include "MarketStateTypes.mqh"
#include "MarketStateConfiguration.mqh"

/// @class CMarketStateAnalyzer
/// @brief Rates volatility and trend.
class CMarketStateAnalyzer
{
public:
   /// @brief Rates how large recent candles are.
   /// @param rangeRatio Recent average candle range divided by the usual one, 0 when not known
   static ENUM_VOLATILITY_RATING AnalyzeVolatility(double rangeRatio, const CMarketStateConfiguration &config)
   {
      if(rangeRatio <= 0.0)                              return VOLATILITY_NORMAL;
      if(rangeRatio >= config.HighVolatilityThreshold()) return VOLATILITY_HIGH;
      if(rangeRatio <= config.LowVolatilityThreshold())  return VOLATILITY_LOW;
      return VOLATILITY_NORMAL;
   }

   /// @brief Analyzes trend intensity score (-100.0 to +100.0).
   static double AnalyzeTrendRating(const SMarketContext &context)
   {
      ENUM_TREND_TYPE extTrend = context.structure.externalTrend;
      double strength = context.structure.trendStrength;

      if(extTrend == TREND_BULLISH) return strength;
      if(extTrend == TREND_BEARISH) return -strength;
      return 0.0;
   }
};
