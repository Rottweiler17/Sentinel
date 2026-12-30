//+------------------------------------------------------------------+
//|                                            FeatureCalculator.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "FeatureTypes.mqh"
#include "FeatureNormalizer.mqh"

/// @class CFeatureCalculator
/// @brief Standard mathematical transformer for feature generation.
class CFeatureCalculator
{
public:
   /// @param hasData False when the source module has not delivered anything yet. Confidence says only that, not how reliable a value is.
   static SStandardFeature CreateFeature(double rawVal, double rawMin, double rawMax, 
                                         bool hasData, int engineId, const CFeatureConfiguration &config)
   {
      SStandardFeature f;
      f.rawValue        = rawVal;
      f.normalizedValue = CFeatureNormalizer::Normalize(rawVal, rawMin, rawMax, config);
      f.confidence      = hasData ? 100.0 : 0.0;
      f.timestamp       = TimeCurrent();
      f.sourceEngineId  = engineId;
      return f;
   }
};
