//+------------------------------------------------------------------+
//|                                      OrderBlockConfiguration.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @class COrderBlockConfiguration
/// @brief Configuration settings for order block detection sensitivities.
class COrderBlockConfiguration
{
private:
   double m_minStrength;
   int    m_retestLimit;
   int    m_maxAgeCandles;

public:
   COrderBlockConfiguration()
      : m_minStrength(50.0),  // The move away needs a candle body of at least one average candle range
        m_retestLimit(3),
        m_maxAgeCandles(500)  // Closed candles after which an untouched block is dropped
   {}

   void SetMinStrength(double val) { m_minStrength = val; }
   void SetRetestLimit(int val)    { m_retestLimit = MathMax(1, val); }
   void SetMaxAgeCandles(int val)  { m_maxAgeCandles = MathMax(1, val); }

   double MinStrength() const { return m_minStrength; }
   int RetestLimit()    const { return m_retestLimit; }
   int MaxAgeCandles()  const { return m_maxAgeCandles; }
};
