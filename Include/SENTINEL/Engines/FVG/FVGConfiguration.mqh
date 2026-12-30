//+------------------------------------------------------------------+
//|                                             FVGConfiguration.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @class CFVGConfiguration
/// @brief Configuration settings for Fair Value Gap detection sensitivities.
class CFVGConfiguration
{
private:
   double m_minGapSizePoints;
   double m_partialFillRatio;
   int    m_maxAgeCandles;

public:
   CFVGConfiguration()
      : m_minGapSizePoints(10.0), // Min gap size in points
        m_partialFillRatio(50.0), // Percentage of gap filled to trigger partial state
        m_maxAgeCandles(500)      // Closed candles after which an unfilled gap is dropped
   {}

   void SetMinGapSizePoints(double val) { m_minGapSizePoints = val; }
   void SetPartialFillRatio(double val) { m_partialFillRatio = val; }
   void SetMaxAgeCandles(int val)       { m_maxAgeCandles = MathMax(1, val); }

   double MinGapSizePoints() const { return m_minGapSizePoints; }
   double PartialFillRatio() const { return m_partialFillRatio; }
   int    MaxAgeCandles()    const { return m_maxAgeCandles; }
};
