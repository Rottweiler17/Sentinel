//+------------------------------------------------------------------+
//|                                              StructureStatistics.mqh|
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"

/// @class CStructureStatistics
/// @brief Counts structure events. Counts are not a measure of detection accuracy.
class CStructureStatistics
{
private:
   SStructureStats m_stats;

public:
   CStructureStatistics()
   {
      Reset();
   }

   void RecordSwing(bool isMajor)
   {
      m_stats.totalSwingsDetected++;
      if(isMajor) m_stats.majorSwingsCount++;
      else m_stats.minorSwingsCount++;
   }

   void RecordBOS()
   {
      m_stats.totalBOSDetected++;
   }

   void RecordCHOCH()
   {
      m_stats.totalCHOCHDetected++;
   }

   bool GetStats(SStructureStats &stats) const { stats = m_stats; return true; }
   SStructureStats GetStats() const { return m_stats; }

   void Reset()
   {
      m_stats.totalSwingsDetected   = 0;
      m_stats.totalBOSDetected      = 0;
      m_stats.totalCHOCHDetected    = 0;
      m_stats.majorSwingsCount      = 0;
      m_stats.minorSwingsCount      = 0;
   }
};
