//+------------------------------------------------------------------+
//|                                                  ZoneManager.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "ZoneTypes.mqh"
#include "ZoneCache.mqh"
#include "ZoneMerger.mqh"
#include "ZoneSplitter.mqh"
#include "ZoneLifecycleManager.mqh"
#include "ZoneConfiguration.mqh"

/// @class CZoneManager
/// @brief Collection manager orchestrating active zones, touch retests, overlap merging, and expiration.
class CZoneManager
{
private:
   CZoneCache            *m_cacheRef;
   CZoneLifecycleManager *m_lifecycleRef;
   CZoneConfiguration    *m_configRef;

public:
   CZoneManager(CZoneCache *cache = NULL, CZoneLifecycleManager *lifecycle = NULL, CZoneConfiguration *config = NULL)
      : m_cacheRef(cache), m_lifecycleRef(lifecycle), m_configRef(config)
   {}

   void Init(CZoneCache *cache, CZoneLifecycleManager *lifecycle, CZoneConfiguration *config)
   {
      m_cacheRef     = cache;
      m_lifecycleRef = lifecycle;
      m_configRef    = config;
   }

   /// @brief Evaluates current bar for zone retest, mitigation, or consumption.
   /// @brief Applies one closed candle to every live zone and stores the result.
   void UpdateZonesWithCandle(const SBarData &candle, int &retested, int &consumed)
   {
      retested = 0;
      consumed = 0;
      if(m_cacheRef == NULL || m_lifecycleRef == NULL) return;

      int count = m_cacheRef.ActiveZonesCount();
      for(int i = 0; i < count; i++)
      {
         SGenericZone zone;
         if(!m_cacheRef.GetActiveZone(i, zone) || !zone.IsLive())
            continue;

         bool isTouched = (candle.low <= zone.upperPrice && candle.high >= zone.lowerPrice);
         bool isBroken  = (zone.IsFloor() && candle.close < zone.lowerPrice) || (zone.IsCeiling() && candle.close > zone.upperPrice);
         if(!isTouched && !isBroken)
            continue;

         if(isTouched)
         {
            zone.touchCount++;
            zone.retestCount++;
         }

         if(isBroken)
         {
            m_lifecycleRef.TransitionState(zone, ZONE_LIFECYCLE_CONSUMED);
            m_cacheRef.AddExpiredZone(zone);
            consumed++;
         }
         else if(m_lifecycleRef.TransitionState(zone, ZONE_LIFECYCLE_RETESTED))
            retested++;

         m_cacheRef.SetActiveZone(i, zone);
      }

      if(consumed > 0)
         m_cacheRef.RemoveDeadZones();
   }
};
