//+------------------------------------------------------------------+
//|                                              StructureEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/MarketDataSnapshot.mqh"
#include "StructureSnapshot.mqh"
#include "StructureCache.mqh"
#include "SwingDetector.mqh"
#include "ExternalStructureAnalyzer.mqh"
#include "InternalStructureAnalyzer.mqh"
#include "BOSDetector.mqh"
#include "CHOCHDetector.mqh"
#include "MarketStateMachine.mqh"
#include "StructureStatistics.mqh"
#include "StructureEvents.mqh"
#include "IStructureEngine.mqh"

/// @class CStructureEngine
/// @brief Master Market Structure Engine. Single source of truth for swings, BOS, CHOCH, market trend, and state machine transitions.
class CStructureEngine : public CBaseEngine
{
private:
   CSwingDetector              m_swingDetector;
   CExternalStructureAnalyzer  m_externalAnalyzer;
   CInternalStructureAnalyzer  m_internalAnalyzer;
   CBOSDetector                m_bosDetector;
   CCHOCHDetector              m_chochDetector;
   CMarketStateMachine         m_stateMachine;
   CStructureCache             m_cache;
   CStructureStatistics        m_stats;
   SStructureSnapshot          m_currentSnapshot;

   SSwingPoint                 m_lastMajorHigh;
   SSwingPoint                 m_prevMajorHigh;
   SSwingPoint                 m_lastMajorLow;
   SSwingPoint                 m_prevMajorLow;

   ulong                       m_snapshotSequence;
   ulong                       m_lastSnapshotId;

   bool                        m_isInitializedScanDone;
   datetime                    m_lastScannedTime;

public:
   CStructureEngine()
      : CBaseEngine("StructureEngine"), 
        m_swingDetector(5), 
        m_snapshotSequence(0), 
        m_lastSnapshotId(0),
        m_isInitializedScanDone(false),
        m_lastScannedTime(0)
   {}

   /// @brief Initializes StructureEngine and subscribes to market events on EventBus.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      int swingLength = 5;
      if(config != NULL)
         swingLength = (int)config.GetInt("structure.swing_length", 5);
      m_swingDetector.SetSwingLength(swingLength);

      m_isInitializedScanDone = false;
      m_lastScannedTime = 0;

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
         m_eventBusRef.Subscribe(EVENT_MKT_NEW_BAR, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, StringFormat("StructureEngine initialized with swing length = %d.", swingLength));
      return true;
   }

   /// @brief Consumes event notifications dispatched from EventBus.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Primary market structure calculation method consuming MarketDataSnapshot.
   /// @param snapshot Immutable market snapshot from DataEngine.
   void ProcessStructure(const SMarketDataSnapshot &snapshot)
   {
      if(!m_isEnabled || snapshot.bid <= 0.0) return;

      // 1. Scan historical & live candles for swing points
      ScanCandlesForSwings(snapshot);

      ENUM_BREAK_TYPE lastBreak = BREAK_NONE;

      // 2. Check for live Break of Structure (BOS)
      if(m_lastMajorHigh.type != SWING_TYPE_NONE && m_lastMajorLow.type != SWING_TYPE_NONE)
      {
         SBOSData bos;
         ENUM_TREND_TYPE currentTrend = m_externalAnalyzer.ExternalTrend();

         if(m_bosDetector.DetectBOS(snapshot.currentCandle, 
                                    (currentTrend == TREND_BULLISH ? m_lastMajorHigh : m_lastMajorLow), 
                                    currentTrend, bos))
         {
            m_cache.AddBOS(bos);
            m_stats.RecordBOS();
            lastBreak = bos.type;

            if(m_eventBusRef != NULL)
               m_eventBusRef.Publish(CStructureEvents::CreateBOSEvent(bos));
         }

         // 3. Check for Change of Character (CHOCH)
         SCHOCHData choch;
         if(m_chochDetector.DetectCHOCH(snapshot.currentCandle, 
                                        (currentTrend == TREND_BEARISH ? m_lastMajorHigh : m_lastMajorLow), 
                                        currentTrend, choch))
         {
            m_cache.AddCHOCH(choch);
            m_stats.RecordCHOCH();
            lastBreak = choch.type;

            if(m_eventBusRef != NULL)
               m_eventBusRef.Publish(CStructureEvents::CreateCHOCHEvent(choch));
         }
      }

      // 4. Evaluate State Machine Cycle
      m_stateMachine.EvaluateState(m_externalAnalyzer.ExternalTrend(), 
                                   m_internalAnalyzer.InternalTrend(), 
                                   lastBreak);

      // 5. Update StructureSnapshot with versioning & recent buffers
      UpdateSnapshot(snapshot, lastBreak);
   }

   /// @brief Registers a newly identified swing point.
   void RegisterSwing(const SSwingPoint &swing)
   {
      bool isMajor = CSwingClassifier::IsMajorSwing(swing, m_lastMajorHigh, m_swingDetector.SwingLength());

      if(isMajor)
      {
         if(swing.type == SWING_TYPE_HIGH)
         {
            m_prevMajorHigh = m_lastMajorHigh;
            m_lastMajorHigh = swing;
         }
         else
         {
            m_prevMajorLow = m_lastMajorLow;
            m_lastMajorLow = swing;
         }
         m_cache.AddMajorSwing(swing);

         // Recalculate macro external trend
         m_externalAnalyzer.Update(m_lastMajorHigh, m_prevMajorHigh, m_lastMajorLow, m_prevMajorLow);
      }
      else
      {
         m_cache.AddMinorSwing(swing);
      }

      m_stats.RecordSwing(isMajor);

      if(m_eventBusRef != NULL)
         m_eventBusRef.Publish(CStructureEvents::CreateSwingEvent(swing));
   }

   /// @brief Gets reference or copy of current immutable StructureSnapshot.
   bool GetSnapshot(SStructureSnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SStructureSnapshot GetSnapshot() const { return m_currentSnapshot; }

private:
   void ScanCandlesForSwings(const SMarketDataSnapshot &snapshot)
   {
      string symbol = (snapshot.symbol != "" ? snapshot.symbol : _Symbol);
      ENUM_TIMEFRAMES tf = (snapshot.timeframe != PERIOD_CURRENT ? snapshot.timeframe : _Period);

      int totalBars = iBars(symbol, tf);
      if(totalBars < 20) return;

      int swingLen = m_swingDetector.SwingLength();

      if(!m_isInitializedScanDone)
      {
         int scanBars = MathMin(totalBars - swingLen - 1, 300);
         for(int i = scanBars; i >= swingLen; i--)
         {
            EvaluateBarForSwing(symbol, tf, i);
         }
         m_isInitializedScanDone = true;
         m_lastScannedTime = iTime(symbol, tf, swingLen);
         return;
      }

      datetime candidateTime = iTime(symbol, tf, swingLen);
      if(candidateTime != m_lastScannedTime && candidateTime > 0)
      {
         EvaluateBarForSwing(symbol, tf, swingLen);
         m_lastScannedTime = candidateTime;
      }
   }

   void EvaluateBarForSwing(string symbol, ENUM_TIMEFRAMES tf, int index)
   {
      int swingLen = m_swingDetector.SwingLength();
      double highVal = iHigh(symbol, tf, index);
      double lowVal  = iLow(symbol, tf, index);

      bool isHigh = true;
      bool isLow  = true;

      for(int k = 1; k <= swingLen; k++)
      {
         if(iHigh(symbol, tf, index - k) >= highVal || iHigh(symbol, tf, index + k) > highVal)
            isHigh = false;
         if(iLow(symbol, tf, index - k) <= lowVal || iLow(symbol, tf, index + k) < lowVal)
            isLow = false;
      }

      if(isHigh)
      {
         SBarData bar;
         bar.time  = iTime(symbol, tf, index);
         bar.high  = highVal;
         bar.low   = lowVal;
         bar.open  = iOpen(symbol, tf, index);
         bar.close = iClose(symbol, tf, index);

         SSwingPoint swing = m_swingDetector.CreateSwing(bar, index, SWING_TYPE_HIGH, tf);
         RegisterSwing(swing);
      }

      if(isLow)
      {
         SBarData bar;
         bar.time  = iTime(symbol, tf, index);
         bar.high  = highVal;
         bar.low   = lowVal;
         bar.open  = iOpen(symbol, tf, index);
         bar.close = iClose(symbol, tf, index);

         SSwingPoint swing = m_swingDetector.CreateSwing(bar, index, SWING_TYPE_LOW, tf);
         RegisterSwing(swing);
      }
   }

   /// @brief Updates current immutable SStructureSnapshot with version tracking.
   void UpdateSnapshot(const SMarketDataSnapshot &marketSnap, ENUM_BREAK_TYPE lastBreak)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)marketSnap.time + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId       = newSnapshotId;
      m_currentSnapshot.parentId         = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber   = m_snapshotSequence;
      m_currentSnapshot.currentState     = m_stateMachine.CurrentState();
      m_currentSnapshot.externalTrend    = m_externalAnalyzer.ExternalTrend();
      m_currentSnapshot.internalTrend    = m_internalAnalyzer.InternalTrend();
      m_currentSnapshot.latestSwingHigh  = m_lastMajorHigh;
      m_currentSnapshot.latestSwingLow   = m_lastMajorLow;
      m_currentSnapshot.previousSwingHigh= m_prevMajorHigh;
      m_currentSnapshot.previousSwingLow = m_prevMajorLow;

      int count = MathMin(m_cache.MajorSwingsCount(), 20);
      m_currentSnapshot.recentSwingsCount = count;
      for(int i = 0; i < count; i++)
      {
         m_cache.GetMajorSwing(i, m_currentSnapshot.recentSwings[i]);
      }

      int bosCount = MathMin(m_cache.BOSCount(), 10);
      m_currentSnapshot.recentBOSCount = bosCount;
      for(int j = 0; j < bosCount; j++)
      {
         m_cache.GetBOS(j, m_currentSnapshot.recentBOS[j]);
      }

      int chochCount = MathMin(m_cache.CHOCHCount(), 10);
      m_currentSnapshot.recentCHOCHCount = chochCount;
      for(int k = 0; k < chochCount; k++)
      {
         m_cache.GetCHOCH(k, m_currentSnapshot.recentCHOCH[k]);
      }

      m_cache.GetLatestBOS(m_currentSnapshot.latestBOS);
      m_cache.GetLatestCHOCH(m_currentSnapshot.latestCHOCH);
      m_currentSnapshot.lastBreakType    = lastBreak;

      m_currentSnapshot.structureQuality = m_stats.GetStats().structureQualityScore;
      m_currentSnapshot.timestamp        = marketSnap.time;
      m_lastSnapshotId = newSnapshotId;
   }
};
