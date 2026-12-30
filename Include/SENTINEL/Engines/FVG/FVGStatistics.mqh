//+------------------------------------------------------------------+
//|                                                FVGStatistics.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @class CFVGStatistics
/// @brief Tracks diagnostic counters for Fair Value Gap evaluations.
class CFVGStatistics
{
private:
   int m_totalDetected;
   int m_totalFilled;
   int m_totalExpired;

public:
   CFVGStatistics() { Reset(); }

   void RecordDetection() { m_totalDetected++; }
   void RecordFill()      { m_totalFilled++; }
   void RecordExpiry()    { m_totalExpired++; }

   int TotalDetected() const { return m_totalDetected; }
   int TotalFilled()   const { return m_totalFilled; }
   int TotalExpired()  const { return m_totalExpired; }

   void Reset()
   {
      m_totalDetected = 0;
      m_totalFilled   = 0;
      m_totalExpired  = 0;
   }
};
