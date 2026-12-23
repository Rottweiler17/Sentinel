//+------------------------------------------------------------------+
//|                                              VolumeCollector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Framework/Context/MarketContext.mqh"

/// @class CVolumeCollector
/// @brief Collects and caches volume values from market snapshots inside the context feed.
class CVolumeCollector
{
private:
   long   m_currentTickVolume;
   double m_currentRealVolume;

public:
   CVolumeCollector() : m_currentTickVolume(0), m_currentRealVolume(0.0) {}

   void Collect(const SMarketContext &context)
   {
      // Closed candle: the volume of a single tick is always 0 on most FX/CFD symbols
      m_currentTickVolume = context.marketData.previousCandle.tick_volume;
      m_currentRealVolume = (double)m_currentTickVolume; // Same unit as the rolling average
   }

   long CurrentTickVolume() const { return m_currentTickVolume; }
   double CurrentRealVolume() const { return m_currentRealVolume; }
};
