//+------------------------------------------------------------------+
//|                                          LiquidityStatistics.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "LiquidityTypes.mqh"
#include "LiquidityStrengthAnalyzer.mqh"

/// @class CLiquidityStatistics
/// @brief Tracks liquidity pool counts, sweep counts, and telemetry scores.
class CLiquidityStatistics
{
private:
   SLiquidityStats m_stats;
   bool            m_recentSwept[10]; ///< Outcome of the last finished levels, overwritten in turn

public:
   CLiquidityStatistics()
   {
      Reset();
   }

   void RecordPoolDetected()
   {
      m_stats.totalPoolsDetected++;
      m_stats.activePoolsCount++;
   }

   /// @brief Records a level that is finished: swept, or broken by a close beyond it.
   void RecordFinished(bool swept)
   {
      int size = ArraySize(m_recentSwept);
      m_recentSwept[m_stats.consumedPoolsCount % size] = swept;
      m_stats.consumedPoolsCount++;
      m_stats.activePoolsCount--;
      if(swept)
         m_stats.totalSweepsDetected++;

      int count = 0;
      for(int i = 0; i < size; i++)
         if(m_recentSwept[i]) count++;
      m_stats.liquidityQualityScore = CLiquidityStrengthAnalyzer::CalculateQualityScore(count, size);
   }

   bool GetStats(SLiquidityStats &stats) const { stats = m_stats; return true; }
   SLiquidityStats GetStats() const { return m_stats; }

   void Reset()
   {
      ZeroMemory(m_stats);
      ArrayInitialize(m_recentSwept, false);
   }
};
