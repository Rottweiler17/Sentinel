//+------------------------------------------------------------------+
//|                             SentinelAppPerformanceTracker.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @struct SSentinelAppPerformanceMetrics
/// @brief Measured values only. Everything is 0 until the first tick.
struct SSentinelAppPerformanceMetrics
{
   double tickProcessingMs;   ///< Last tick, drawing included
   double renderingMs;        ///< Part of it spent drawing
   double slowestTickMs;      ///< Slowest tick since loading; the first one also reads history
   int    chartObjectsCount;
   int    memoryUsedMb;       ///< Memory MT5 reports for this indicator

   void Reset() { ZeroMemory(this); }
};

/// @class CSentinelAppPerformanceTracker
/// @brief Records how long ticks take.
class CSentinelAppPerformanceTracker
{
private:
   SSentinelAppPerformanceMetrics m_metrics;

public:
   CSentinelAppPerformanceTracker() { m_metrics.Reset(); }

   SSentinelAppPerformanceMetrics GetMetrics() const { return m_metrics; }

   void RecordTickCompletion(double totalTickMs, int objectCount, double renderingMs = 0.0)
   {
      m_metrics.tickProcessingMs  = totalTickMs;
      m_metrics.renderingMs       = renderingMs;
      m_metrics.slowestTickMs     = MathMax(m_metrics.slowestTickMs, totalTickMs);
      m_metrics.chartObjectsCount = objectCount;
      m_metrics.memoryUsedMb      = MQLInfoInteger(MQL_MEMORY_USED);
   }
};
