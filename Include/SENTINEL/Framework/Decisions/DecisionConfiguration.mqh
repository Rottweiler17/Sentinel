//+------------------------------------------------------------------+
//|                                        DecisionConfiguration.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @class CDecisionConfiguration
/// @brief Configuration thresholds for confluence evaluations.
class CDecisionConfiguration
{
private:
   double m_confluenceThreshold;
   double m_minScoreThreshold;
   bool   m_useLiquidity;

public:
   CDecisionConfiguration()
      : m_confluenceThreshold(60.0),
        m_minScoreThreshold(50.0),
        m_useLiquidity(false) // Counting it made the score a weaker guide to activity on real XAUUSD M5 (see the audit document)
   {}

   void SetConfluenceThreshold(double val) { m_confluenceThreshold = val; }
   void SetMinScoreThreshold(double val)   { m_minScoreThreshold = val; }

   void SetUseLiquidity(bool val)          { m_useLiquidity = val; }

   double ConfluenceThreshold() const { return m_confluenceThreshold; }
   double MinScoreThreshold()   const { return m_minScoreThreshold; }
   bool   UseLiquidity()        const { return m_useLiquidity; }
};
