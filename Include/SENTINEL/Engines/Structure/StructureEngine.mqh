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

   // Active reference swings
   SSwingPoint                 m_lastMajorHigh;
   SSwingPoint                 m_prevMajorHigh;
   SSwingPoint                 m_lastMajorLow;
   SSwingPoint                 m_prevMajorLow;

   // Latest swings of any size, used for the internal trend
   SSwingPoint                 m_lastHigh;
   SSwingPoint                 m_prevHigh;
   SSwingPoint                 m_lastLow;
   SSwingPoint                 m_prevLow;

   ulong                       m_snapshotSequence;
   ulong                       m_lastSnapshotId;

   // Closed-bar feed
   SBarData                    m_window[];        ///< Last 2*swingLength+1 closed bars, oldest first
   int                         m_windowCount;
   int                         m_barsProcessed;   ///< Also the chronological number of the next bar
   datetime                    m_lastClosedTime;
   ENUM_BREAK_TYPE             m_lastBarBreak;
   string                      m_feedSymbol;
   ENUM_TIMEFRAMES             m_feedTimeframe;
   int                         m_historyBars;
   bool                        m_isReplayingHistory;

public:
   CStructureEngine()
      : CBaseEngine("StructureEngine"), 
        m_swingDetector(5), 
        m_snapshotSequence(0), 
        m_lastSnapshotId(0),
        m_historyBars(1000),
        m_isReplayingHistory(false)
   {
      Reset();
   }

   /// @brief Initializes StructureEngine and subscribes to market events on EventBus.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      int swingLength = 5;
      if(config != NULL)
      {
         swingLength   = (int)config.GetInt("structure.swing_length", 5);
         m_historyBars = (int)config.GetInt("structure.history_bars", 1000);
      }
      SetSwingLength(swingLength);

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
         m_eventBusRef.Subscribe(EVENT_MKT_NEW_BAR, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, StringFormat("StructureEngine initialized with swing length = %d.", m_swingDetector.SwingLength()));
      return true;
   }

   /// @brief Sets the number of closed candles required on each side of a swing. Clears all state.
   void SetSwingLength(int length)
   {
      m_swingDetector.SetSwingLength(length);
      Reset();
   }

   /// @brief Clears all analytical state so the next update rebuilds it from history.
   void Reset()
   {
      ZeroMemory(m_lastMajorHigh);
      ZeroMemory(m_prevMajorHigh);
      ZeroMemory(m_lastMajorLow);
      ZeroMemory(m_prevMajorLow);
      ZeroMemory(m_lastHigh);
      ZeroMemory(m_prevHigh);
      ZeroMemory(m_lastLow);
      ZeroMemory(m_prevLow);

      ArrayResize(m_window, 2 * m_swingDetector.SwingLength() + 1);
      m_windowCount    = 0;
      m_barsProcessed  = 0;
      m_lastClosedTime = 0;
      m_lastBarBreak   = BREAK_NONE;
      m_feedSymbol     = "";
      m_feedTimeframe  = PERIOD_CURRENT;

      m_externalAnalyzer.Reset();
      m_internalAnalyzer.Reset();
      m_stateMachine.Reset();
      m_cache.Clear();
      m_stats.Reset();
      m_currentSnapshot.Reset();
   }

   /// @brief Consumes event notifications dispatched from EventBus.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Analyses any newly closed bars and refreshes the snapshot. Safe to call on every tick.
   /// @param snapshot Market snapshot; the forming candle in it is never used for detection.
   void ProcessStructure(const SMarketDataSnapshot &snapshot)
   {
      if(!m_isEnabled || snapshot.bid <= 0.0) return;

      SyncClosedBars(snapshot);
      UpdateSnapshot(snapshot.time);
   }

   /// @brief Analyses one closed bar. History and live data both go through this method, in time order.
   /// @return False if the bar is not newer than the last one processed.
   bool ProcessClosedBar(const SBarData &bar, ENUM_TIMEFRAMES tf)
   {
      if(bar.time <= m_lastClosedTime)
         return false;

      m_lastClosedTime = bar.time;
      m_lastBarBreak   = BREAK_NONE;

      // Breaks first: only swings confirmed before this bar closed may be broken by it
      DetectBreak(bar);
      PushBar(bar);
      m_barsProcessed++;
      DetectSwings(tf);

      m_stateMachine.EvaluateState(m_externalAnalyzer.ExternalTrend(),
                                   m_internalAnalyzer.InternalTrend(),
                                   m_lastBarBreak);
      return true;
   }

   /// @brief Analyses one old candle without raising events, and refreshes the snapshot.
   void ReplayClosedBar(const SBarData &bar, const string symbol, ENUM_TIMEFRAMES tf)
   {
      m_feedSymbol         = symbol;
      m_feedTimeframe      = tf;
      m_isReplayingHistory = true;
      ProcessClosedBar(bar, tf);
      m_isReplayingHistory = false;
      UpdateSnapshot(bar.time);
   }

   /// @brief Registers a newly identified swing point.
   void RegisterSwing(const SSwingPoint &swing)
   {
      if(swing.type != SWING_TYPE_HIGH && swing.type != SWING_TYPE_LOW)
         return;

      bool isHigh  = (swing.type == SWING_TYPE_HIGH);
      bool isMajor = isHigh ? CSwingClassifier::IsMajorSwing(swing, m_lastMajorHigh, m_swingDetector.SwingLength())
                            : CSwingClassifier::IsMajorSwing(swing, m_lastMajorLow, m_swingDetector.SwingLength());

      if(isHigh)
      {
         m_prevHigh = m_lastHigh;
         m_lastHigh = swing;
      }
      else
      {
         m_prevLow = m_lastLow;
         m_lastLow = swing;
      }
      m_internalAnalyzer.Update(m_lastHigh, m_prevHigh, m_lastLow, m_prevLow);

      if(isMajor)
      {
         if(isHigh)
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
         m_externalAnalyzer.OnMajorSwing(swing.type);
      }
      else
      {
         m_cache.AddMinorSwing(swing);
      }

      m_stats.RecordSwing(isMajor);

      if(m_eventBusRef != NULL && !m_isReplayingHistory)
         m_eventBusRef.Publish(CStructureEvents::CreateSwingEvent(swing));
   }

   /// @brief Rebuilds the snapshot from current state.
   void UpdateSnapshot(datetime timestamp)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)timestamp + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId       = newSnapshotId;
      m_currentSnapshot.parentId         = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber   = m_snapshotSequence;
      m_currentSnapshot.currentState     = m_stateMachine.CurrentState();
      m_currentSnapshot.externalTrend    = m_externalAnalyzer.ExternalTrend();
      m_currentSnapshot.trendStrength    = m_externalAnalyzer.TrendStrength();
      m_currentSnapshot.internalTrend    = m_internalAnalyzer.InternalTrend();
      m_currentSnapshot.latestSwingHigh  = m_lastMajorHigh;
      m_currentSnapshot.latestSwingLow   = m_lastMajorLow;
      m_currentSnapshot.previousSwingHigh= m_prevMajorHigh;
      m_currentSnapshot.previousSwingLow = m_prevMajorLow;

      int count = MathMin(m_cache.MajorSwingsCount(), ArraySize(m_currentSnapshot.recentSwings));
      m_currentSnapshot.recentSwingsCount = count;
      for(int i = 0; i < count; i++)
         m_cache.GetMajorSwing(i, m_currentSnapshot.recentSwings[i]);

      int bosCount = MathMin(m_cache.BOSCount(), ArraySize(m_currentSnapshot.recentBOS));
      m_currentSnapshot.recentBOSCount = bosCount;
      for(int j = 0; j < bosCount; j++)
         m_cache.GetBOS(j, m_currentSnapshot.recentBOS[j]);

      int chochCount = MathMin(m_cache.CHOCHCount(), ArraySize(m_currentSnapshot.recentCHOCH));
      m_currentSnapshot.recentCHOCHCount = chochCount;
      for(int k = 0; k < chochCount; k++)
         m_cache.GetCHOCH(k, m_currentSnapshot.recentCHOCH[k]);

      m_cache.GetLatestBOS(m_currentSnapshot.latestBOS);
      m_cache.GetLatestCHOCH(m_currentSnapshot.latestCHOCH);
      m_currentSnapshot.lastBreakType    = m_lastBarBreak;

      SStructureStats stats = m_stats.GetStats();
      m_currentSnapshot.totalMajorSwings = stats.majorSwingsCount;
      m_currentSnapshot.totalMinorSwings = stats.minorSwingsCount;
      m_currentSnapshot.totalBOS         = stats.totalBOSDetected;
      m_currentSnapshot.totalCHOCH       = stats.totalCHOCHDetected;
      m_currentSnapshot.barsProcessed    = m_barsProcessed;

      m_currentSnapshot.timestamp        = timestamp;
      m_currentSnapshot.timeframe        = m_feedTimeframe;
      m_lastSnapshotId = newSnapshotId;
   }

   /// @brief Gets reference or copy of current immutable StructureSnapshot.
   bool GetSnapshot(SStructureSnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SStructureSnapshot GetSnapshot() const { return m_currentSnapshot; }

private:
   /// @brief Feeds every bar closed since the last call, oldest first. The forming bar (shift 0) is never read.
   void SyncClosedBars(const SMarketDataSnapshot &snapshot)
   {
      string symbol = (snapshot.symbol != "" ? snapshot.symbol : _Symbol);
      ENUM_TIMEFRAMES tf = (snapshot.timeframe != PERIOD_CURRENT ? snapshot.timeframe : (ENUM_TIMEFRAMES)_Period);

      if(m_barsProcessed > 0 && (symbol != m_feedSymbol || tf != m_feedTimeframe))
         Reset();

      datetime newestClosed = iTime(symbol, tf, 1);
      if(newestClosed == 0 || newestClosed == m_lastClosedTime)
         return;

      int pending = 0;
      if(m_barsProcessed > 0)
      {
         int lastShift = iBarShift(symbol, tf, m_lastClosedTime, true);
         if(lastShift < 1)
            Reset(); // Broker history changed under us: rebuild rather than mix two versions
         else
            pending = lastShift - 1;
      }

      bool isBootstrap = (m_barsProcessed == 0);
      if(isBootstrap)
      {
         pending = MathMin(iBars(symbol, tf) - 1, m_historyBars);
         if(pending < 2 * m_swingDetector.SwingLength() + 1)
            return;
      }
      if(pending <= 0)
         return;

      MqlRates rates[];
      ArraySetAsSeries(rates, false); // Oldest first
      if(CopyRates(symbol, tf, 1, pending, rates) != pending)
         return; // Not synchronized yet; retried on the next tick with nothing skipped

      m_feedSymbol         = symbol;
      m_feedTimeframe      = tf;
      m_isReplayingHistory = isBootstrap;
      for(int i = 0; i < pending; i++)
      {
         SBarData bar;
         bar.time        = rates[i].time;
         bar.open        = rates[i].open;
         bar.high        = rates[i].high;
         bar.low         = rates[i].low;
         bar.close       = rates[i].close;
         bar.tick_volume = rates[i].tick_volume;
         bar.spread      = rates[i].spread;
         bar.real_volume = rates[i].real_volume;
         ProcessClosedBar(bar, tf);
      }
      m_isReplayingHistory = false;
   }

   void PushBar(const SBarData &bar)
   {
      int size = ArraySize(m_window);
      if(m_windowCount == size)
      {
         for(int i = 1; i < size; i++)
            m_window[i - 1] = m_window[i];
         m_windowCount--;
      }
      m_window[m_windowCount] = bar;
      m_windowCount++;
   }

   /// @brief Tests the middle bar of the window, which now has a full set of closed bars on both sides.
   void DetectSwings(ENUM_TIMEFRAMES tf)
   {
      int size = ArraySize(m_window);
      if(m_windowCount < size)
         return;

      int mid      = m_swingDetector.SwingLength();
      int barIndex = m_barsProcessed - 1 - mid;

      if(m_swingDetector.IsSwingHigh(m_window, mid, size))
         RegisterSwing(m_swingDetector.CreateSwing(m_window[mid], barIndex, SWING_TYPE_HIGH, tf));
      if(m_swingDetector.IsSwingLow(m_window, mid, size))
         RegisterSwing(m_swingDetector.CreateSwing(m_window[mid], barIndex, SWING_TYPE_LOW, tf));
   }

   /// @brief Reports at most one break per closed bar, and each swing at most once.
   void DetectBreak(const SBarData &bar)
   {
      ENUM_TREND_TYPE direction = m_externalAnalyzer.Direction();
      bool closedAbove = (m_lastMajorHigh.type == SWING_TYPE_HIGH && !m_lastMajorHigh.isBroken && bar.close > m_lastMajorHigh.price);
      bool closedBelow = (m_lastMajorLow.type == SWING_TYPE_LOW && !m_lastMajorLow.isBroken && bar.close < m_lastMajorLow.price);

      if(closedAbove || closedBelow)
      {
         SSwingPoint target;
         if(closedAbove) target = m_lastMajorHigh;
         else            target = m_lastMajorLow;

         SBOSData   bos;
         SCHOCHData choch;
         if(m_bosDetector.DetectBOS(bar, target, direction, bos))
         {
            m_cache.AddBOS(bos);
            m_stats.RecordBOS();
            m_lastBarBreak = bos.type;
            if(m_eventBusRef != NULL && !m_isReplayingHistory)
               m_eventBusRef.Publish(CStructureEvents::CreateBOSEvent(bos));
         }
         else if(m_chochDetector.DetectCHOCH(bar, target, direction, choch))
         {
            m_cache.AddCHOCH(choch);
            m_stats.RecordCHOCH();
            m_lastBarBreak = choch.type;
            if(m_eventBusRef != NULL && !m_isReplayingHistory)
               m_eventBusRef.Publish(CStructureEvents::CreateCHOCHEvent(choch));
         }

         if(m_lastBarBreak != BREAK_NONE)
            m_externalAnalyzer.OnBreak(m_lastBarBreak);

         if(closedAbove) MarkBroken(m_lastMajorHigh, bar.time);
         if(closedBelow) MarkBroken(m_lastMajorLow, bar.time);
      }

      // Older, superseded swings are closed out for display without raising events
      m_cache.MarkBrokenSwings(bar.close, bar.time);
   }

   void MarkBroken(SSwingPoint &swing, datetime breakTime)
   {
      swing.isBroken  = true;
      swing.breakTime = breakTime;
   }
};
