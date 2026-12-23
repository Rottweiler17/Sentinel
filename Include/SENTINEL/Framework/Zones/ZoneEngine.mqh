//+------------------------------------------------------------------+
//|                                                   ZoneEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/MarketDataSnapshot.mqh"
#include "../../Engines/Structure/StructureSnapshot.mqh"
#include "../../Engines/Liquidity/LiquiditySnapshot.mqh"
#include "ZoneSnapshot.mqh"
#include "ZoneCache.mqh"
#include "ZoneFactory.mqh"
#include "ZoneValidator.mqh"
#include "ZoneManager.mqh"
#include "ZoneLifecycleManager.mqh"
#include "ZoneStatistics.mqh"
#include "IZoneEngine.mqh"

/// @class CZoneEngine
/// @brief Master Generic Zone Framework Engine. Central foundation for every price zone concept inside SENTINEL.
class CZoneEngine : public CBaseEngine
{
private:
   CZoneConfiguration    m_config;
   CZoneCache            m_cache;
   CZoneLifecycleManager m_lifecycleManager;
   CZoneManager          m_manager;
   CZoneStatistics       m_stats;
   SZoneSnapshot         m_currentSnapshot;

   ulong                 m_snapshotSequence;
   ulong                 m_lastSnapshotId;
   datetime              m_lastCandleTime;    ///< Newest closed candle already applied
   datetime              m_lastSwingHighTime; ///< Newest swing high already turned into a zone
   datetime              m_lastSwingLowTime;

public:
   CZoneEngine()
      : CBaseEngine("ZoneEngine"),
        m_snapshotSequence(0),
        m_lastSnapshotId(0),
        m_lastCandleTime(0),
        m_lastSwingHighTime(0),
        m_lastSwingLowTime(0)
   {
      m_manager.Init(&m_cache, &m_lifecycleManager, &m_config);
   }

   /// @brief Initializes ZoneEngine and registers event listeners on EventBus.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      m_lifecycleManager.SetEventBus(m_eventBusRef);

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
         m_eventBusRef.Subscribe(EVENT_MKT_SWING_FOUND, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, "ZoneEngine generic framework initialized.");
      return true;
   }

   /// @brief Consumes event notifications dispatched from EventBus.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Primary zone processing pipeline consuming Market, Structure, and Liquidity snapshots.
   void ProcessZones(const SMarketDataSnapshot &marketSnap, 
                     const SStructureSnapshot &structSnap, 
                     const SLiquiditySnapshot &liqSnap)
   {
      if(!m_isEnabled || marketSnap.bid <= 0.0) return;

      // Zones are touched and broken by closed candles, each applied once
      if(marketSnap.previousCandle.time > m_lastCandleTime)
      {
         m_lastCandleTime = marketSnap.previousCandle.time;
         int retested = 0, consumed = 0;
         m_manager.UpdateZonesWithCandle(marketSnap.previousCandle, retested, consumed);
         for(int r = 0; r < retested; r++) m_stats.RecordRetested();
         for(int c = 0; c < consumed; c++) m_stats.RecordConsumed();
      }

      // Oldest first, so a restart also picks up earlier swings that still hold
      for(int i = structSnap.recentSwingsCount - 1; i >= 0; i--)
         CreateZoneFromSwing(structSnap.recentSwings[i], structSnap, marketSnap.point);
      CreateZoneFromSwing(structSnap.latestSwingLow, structSnap, marketSnap.point);
      CreateZoneFromSwing(structSnap.latestSwingHigh, structSnap, marketSnap.point);

      UpdateSnapshot(marketSnap);
   }

   /// @brief Registers a custom generic zone constructed by specialized zone modules.
   bool RegisterZone(SGenericZone &zone, double pointVal)
   {
      if(!CZoneValidator::IsValidZone(zone, m_config, pointVal))
         return false;

      m_lifecycleManager.TransitionState(zone, ZONE_LIFECYCLE_ACTIVE);
      m_cache.AddActiveZone(zone);
      m_stats.RecordCreated();
      return true;
   }

   /// @brief Gets pointer to current immutable SZoneSnapshot.
   bool GetSnapshot(SZoneSnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SZoneSnapshot GetSnapshot() const { return m_currentSnapshot; }

   CZoneCache* Cache() { return &m_cache; }

private:
   /// @brief Creates one zone per unbroken swing, just beyond the swing price and as thin as the settings allow.
   void CreateZoneFromSwing(const SSwingPoint &swing, const SStructureSnapshot &structSnap, double pointVal)
   {
      double height = m_config.MinHeightPips() * 10.0 * pointVal;
      SGenericZone zone;
      if(swing.type == SWING_TYPE_LOW && swing.time > m_lastSwingLowTime)
      {
         m_lastSwingLowTime = swing.time;
         zone = CZoneFactory::CreateZone(ZONE_CATEGORY_SUPPORT, swing.price, swing.price - height, structSnap.timeframe, structSnap.timestamp);
      }
      else if(swing.type == SWING_TYPE_HIGH && swing.time > m_lastSwingHighTime)
      {
         m_lastSwingHighTime = swing.time;
         zone = CZoneFactory::CreateZone(ZONE_CATEGORY_RESISTANCE, swing.price + height, swing.price, structSnap.timeframe, structSnap.timestamp);
      }
      else
         return;

      if(!swing.isBroken)
         RegisterZone(zone, pointVal);
   }

   /// @brief Updates current immutable SZoneSnapshot with version tracking.
   void UpdateSnapshot(const SMarketDataSnapshot &marketSnap)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)marketSnap.time + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId          = newSnapshotId;
      m_currentSnapshot.parentId            = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber      = m_snapshotSequence;

      // Find nearest Support and Resistance relative to current price
      m_cache.FindNearestSupport(marketSnap.bid, m_currentSnapshot.nearestSupport);
      m_cache.FindNearestResistance(marketSnap.bid, m_currentSnapshot.nearestResistance);

      m_currentSnapshot.activeZonesCount    = m_cache.LiveZonesCount();
      m_currentSnapshot.retestedZonesCount  = m_cache.LiveZonesCount(true);
      m_currentSnapshot.mergedZonesCount    = m_cache.MergedZonesCount();
      m_currentSnapshot.expiredZonesCount   = m_cache.ExpiredZonesCount();
      m_currentSnapshot.zoneQualityScore    = m_stats.QualityScore();
      m_currentSnapshot.timestamp           = marketSnap.time;
      m_currentSnapshot.timeframe           = marketSnap.timeframe;

      m_lastSnapshotId = newSnapshotId;
   }
};
