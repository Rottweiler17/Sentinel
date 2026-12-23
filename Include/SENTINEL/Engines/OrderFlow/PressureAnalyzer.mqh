//+------------------------------------------------------------------+
//|                                             PressureAnalyzer.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"
#include "OrderFlowConfiguration.mqh"

/// @class CPressureAnalyzer
/// @brief Estimates framework-derived buying and selling pressure metrics.
class CPressureAnalyzer
{
public:
   /// @brief Analyzes buying/selling pressure balance from context candle attributes.
   static void AnalyzePressure(const SMarketContext &context, double &outBuyPress, double &outSellPress)
   {
      double bid = context.marketData.bid;
      double ask = context.marketData.ask;
      double avgVol = context.volume.rollingAverageVolume;
      double curReal = context.volume.currentRealVolume;

      // Safe fallback
      if(bid <= 0.0 || (ask - bid) <= 0.0)
      {
         outBuyPress  = 50.0;
         outSellPress = 50.0;
         return;
      }

      // Estimate pressure using spread ratio and current volume trend
      // Estimate only: MT5 bar data does not separate buy volume from sell volume.
      // Bearish mirrors bullish, so a volume spike strengthens the trend side and never flips it.
      bool   isBearish = (context.structure.externalTrend == TREND_BEARISH);
      bool   isTrend   = (isBearish || context.structure.externalTrend == TREND_BULLISH);

      double dominant = isTrend ? 60.0 : 50.0;
      if(isTrend && context.volume.volumeState == VOLUME_STATE_SPIKE)
         dominant *= 1.3;

      dominant     = MathMin(dominant, 90.0);
      outBuyPress  = isBearish ? 100.0 - dominant : dominant;
      outSellPress = 100.0 - outBuyPress;
   }
};
