//+------------------------------------------------------------------+
//|                                         OrderBlockStatistics.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "OrderBlockTypes.mqh"

/// @class COrderBlockStatistics
/// @brief Tracks diagnostic counters for order blocks.
class COrderBlockStatistics
{
private:
   int m_totalDetected;
   int m_totalMitigated;
   int m_totalInvalidated;
   int m_totalExpired;

public:
   COrderBlockStatistics() { Reset(); }

   void RecordDetection() { m_totalDetected++; }
   void RecordFinished(ENUM_ORDERBLOCK_LIFECYCLE state)
   {
      if(state == ORDERBLOCK_STATE_MITIGATED)        m_totalMitigated++;
      else if(state == ORDERBLOCK_STATE_INVALIDATED) m_totalInvalidated++;
      else if(state == ORDERBLOCK_STATE_EXPIRED)     m_totalExpired++;
   }

   int TotalDetected()    const { return m_totalDetected; }
   int TotalMitigated()   const { return m_totalMitigated; }
   int TotalInvalidated() const { return m_totalInvalidated; }
   int TotalExpired()     const { return m_totalExpired; }

   void Reset()
   {
      m_totalDetected    = 0;
      m_totalMitigated   = 0;
      m_totalInvalidated = 0;
      m_totalExpired     = 0;
   }
};
