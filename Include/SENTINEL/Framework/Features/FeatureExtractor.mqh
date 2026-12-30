//+------------------------------------------------------------------+
//|                                             FeatureExtractor.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"
#include "FeatureTypes.mqh"
#include "FeatureCalculator.mqh"

/// @class CFeatureExtractor
/// @brief Extracts all engine outputs and transforms them into standardized features.
class CFeatureExtractor
{
public:
   /// @brief How busy a session usually is, 0 to 100, relative to the London/New York overlap.
   /// @details Ticks per minute measured on XAUUSD M1, 1 Oct to 21 Dec 2026, rounded to 5. Re-measure for other symbols.
   ///          The Asia/London overlap does not occur with the default hours, so its value is not measured.
   static double SessionActivity(ENUM_MARKET_SESSION session)
   {
      switch(session)
      {
         case SESSION_MKT_OVERLAP_LDN_NY:   return 100.0;
         case SESSION_MKT_NEWYORK:          return 55.0;
         case SESSION_MKT_ASIAN:            return 40.0;
         case SESSION_MKT_OVERLAP_ASIA_LDN: return 45.0; // Not measured: never occurs with the default hours
         case SESSION_MKT_LONDON:           return 50.0;
         case SESSION_MKT_SYDNEY:           return 30.0;
      }
      return 25.0; // Outside every session: 23:00 to 00:00 server time with the default hours
   }

   static void Extract(const SMarketContext &context, SFeatureSnapshot &outFeatures, const CFeatureConfiguration &config)
   {
      bool hasStructure = (context.structure.externalTrend != TREND_UNKNOWN);
      bool hasLiquidity = (context.liquidity.timestamp > 0);
      bool hasZones     = (context.zones.timestamp > 0);
      bool hasSession   = (context.session.timestamp > 0);
      bool hasVolume    = (context.volume.timestamp > 0);
      bool hasOrderFlow = (context.orderFlow.timestamp > 0);
      bool hasState     = (context.state.timestamp > 0);

      // 1. Structure Features
      outFeatures.trendStrength  = CFeatureCalculator::CreateFeature(context.structure.trendStrength, 0.0, 100.0, hasStructure, 1, config);
      outFeatures.structureScore = CFeatureCalculator::CreateFeature((double)context.structure.externalTrend, -1.0, 2.0, hasStructure, 1, config);

      // 2. Liquidity Features
      outFeatures.liquidityScore      = CFeatureCalculator::CreateFeature(context.liquidity.liquidityQualityScore, 0.0, 100.0, hasLiquidity, 2, config);
      outFeatures.liquiditySweepScore = CFeatureCalculator::CreateFeature((double)context.liquidity.latestSweep.sweepType, 0.0, 4.0, hasLiquidity, 2, config);

      // 3. Zone Features
      outFeatures.zoneStrength  = CFeatureCalculator::CreateFeature((double)context.zones.activeZonesCount, 0.0, 50.0, hasZones, 3, config);
      outFeatures.zoneFreshness = CFeatureCalculator::CreateFeature(50.0, 0.0, 100.0, hasZones, 3, config);

      // 4. Session Features
      outFeatures.sessionWeight = CFeatureCalculator::CreateFeature(SessionActivity(context.session.currentSession), 0.0, 100.0, hasSession, 4, config);

      // 5. Volume Features
      outFeatures.volumeStrength = CFeatureCalculator::CreateFeature((double)context.volume.currentRealVolume, 0.0, 10000.0, hasVolume, 5, config);
      outFeatures.relativeVolume = CFeatureCalculator::CreateFeature(context.volume.relativeVolume, 0.0, 10.0, hasVolume, 5, config);

      // 6. Order Flow Features
      outFeatures.buyingPressure     = CFeatureCalculator::CreateFeature(context.orderFlow.buyingPressure, 0.0, 100.0, hasOrderFlow, 6, config);
      outFeatures.sellingPressure    = CFeatureCalculator::CreateFeature(context.orderFlow.sellingPressure, 0.0, 100.0, hasOrderFlow, 6, config);
      outFeatures.participationScore = CFeatureCalculator::CreateFeature(context.orderFlow.participationScore, 0.0, 100.0, hasOrderFlow, 6, config);

      // 7. Market State Features
      outFeatures.marketStateScore   = CFeatureCalculator::CreateFeature((double)context.state.currentState, 0.0, 30.0, hasState, 7, config);

      // Aggregates
      int delivered = (int)hasStructure + (int)hasLiquidity + (int)hasZones + (int)hasSession + (int)hasVolume + (int)hasOrderFlow + (int)hasState;
      outFeatures.dataCompleteness  = 100.0 * delivered / 7.0;
      outFeatures.overallConfidence = outFeatures.dataCompleteness;
      outFeatures.timestamp         = context.timestamp;
   }
};
