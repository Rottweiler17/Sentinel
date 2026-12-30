//+------------------------------------------------------------------+
//|                                                    FVGEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/ClosedCandleFeed.mqh"
#include "IFVGEngine.mqh"
#include "FVGConfiguration.mqh"
#include "FVGCache.mqh"
#include "FVGDetector.mqh"
#include "FVGLifecycleManager.mqh"
#include "FVGRepository.mqh"
#include "FVGStatistics.mqh"
#include "FVGValidator.mqh"
#include "FVGEvents.mqh"

#define FVG_AVERAGE_CANDLES 20

/// @class CFVGEngine
/// @brief Master FVG Engine. Finds three-candle gaps on closed candles and follows each one until it is filled or too old.
class CFVGEngine : public CBaseEngine
{
private:
   CFVGConfiguration m_config;
   CFVGCache         m_cache;
   CFVGRepository    m_repository;       ///< Open gaps only
   CFVGStatistics    m_stats;
   SFVGSnapshot      m_currentSnapshot;

   SBarData          m_candles[];        ///< Newest closed candles, oldest first
   datetime          m_lastCandleTime;
   string            m_feedSymbol;
   ENUM_TIMEFRAMES   m_feedTimeframe;

   ulong             m_snapshotSequence;
   ulong             m_lastSnapshotId;

public:
   CFVGEngine()
      : CBaseEngine("FVGEngine"),
        m_snapshotSequence(0),
        m_lastSnapshotId(0)
   {
      Reset();
   }

   /// @brief Forgets all gaps, for example after a symbol or timeframe change.
   void Reset()
   {
      m_repository.Clear();
      m_stats.Reset();
      m_cache.Clear();
      ArrayResize(m_candles, 0);
      m_lastCandleTime = 0;
      m_feedSymbol     = "";
      m_feedTimeframe  = PERIOD_CURRENT;
      m_currentSnapshot.Reset();
   }

   /// @brief Initializes FVGEngine.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      if(config != NULL)
      {
         m_config.SetMinGapSizePoints(config.GetDouble("fvg.min_gap_size_points", 10.0));
         m_config.SetMaxAgeCandles((int)config.GetInt("fvg.max_age_candles", 500));
      }

      if(m_eventBusRef != NULL)
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));

      CLogger::Info(m_engineName, "FVGEngine initialized successfully.");
      return true;
   }

   /// @brief EventBus subscriber handler.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Applies every newly closed candle once. Safe to call on every tick.
   /// @details The start-up replay covers the maximum age of a gap, so a reload gives the same gaps as running all along.
   virtual void ProcessFVGs(const SMarketContext &context)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0) return;

      if(m_lastCandleTime > 0 && (context.marketData.symbol != m_feedSymbol || context.marketData.timeframe != m_feedTimeframe))
         Reset();
      m_feedSymbol    = context.marketData.symbol;
      m_feedTimeframe = context.marketData.timeframe;

      SBarData candles[];
      bool isFirst = (m_lastCandleTime == 0);
      int  count   = CClosedCandleFeed::Collect(context.marketData, m_lastCandleTime, m_config.MaxAgeCandles() + FVG_AVERAGE_CANDLES + 2, candles);
      for(int i = 0; i < count; i++)
         ApplyCandle(candles[i], context.marketData, isFirst && i < count - 1);

      UpdateSnapshot(context, count > 0);
   }

   virtual bool GetSnapshot(SFVGSnapshot &snapshot) const
   {
      snapshot = m_currentSnapshot;
      return true;
   }

   virtual SFVGSnapshot GetSnapshot() const
   {
      return m_currentSnapshot;
   }

   /// @brief Totals since start-up, replayed candles included.
   CFVGStatistics Statistics() const { return m_stats; }

private:
   void ApplyCandle(const SBarData &candle, const SMarketDataSnapshot &market, bool isReplay)
   {
      // Older gaps first: the candle that completes a gap cannot also fill it
      for(int i = m_repository.Count() - 1; i >= 0; i--)
      {
         SFairValueGap gap;
         if(!m_repository.Get(i, gap)) continue;
         CFVGLifecycleManager::UpdateLifecycle(candle, m_config, gap);
         if(gap.IsOpen())
         {
            m_repository.Update(i, gap);
            continue;
         }
         if(gap.lifecycleState == FVG_STATE_COMPLETELY_FILLED) m_stats.RecordFill();
         else                                                  m_stats.RecordExpiry();
         m_repository.RemoveAt(i);
      }

      int size = ArraySize(m_candles);
      if(size >= FVG_AVERAGE_CANDLES + 2)
         ArrayRemove(m_candles, 0, 1);
      size = ArraySize(m_candles) + 1;
      ArrayResize(m_candles, size, FVG_AVERAGE_CANDLES + 2);
      m_candles[size - 1] = candle;
      m_lastCandleTime    = candle.time;

      if(size < 3 || !AreConsecutive(m_candles[size - 3].time, candle.time, market.timeframe))
         return;

      SFairValueGap gap;
      double averageRange = CClosedCandleFeed::AverageRange(m_candles, size - 3, FVG_AVERAGE_CANDLES);
      if(!CFVGDetector::Detect(candle, m_candles[size - 2], m_candles[size - 3], market.point, averageRange, m_config, gap) || !CFVGValidator::IsValidGap(gap))
         return;

      m_repository.Add(gap);
      m_stats.RecordDetection();
      if(m_eventBusRef != NULL && !isReplay)
         m_eventBusRef.Publish(CFVGEvents::CreateCreatedEvent(gap, market.time));
   }

   /// @brief A price jump over a market close is not a fair value gap. Daily and larger candles always span closes.
   static bool AreConsecutive(datetime oldest, datetime newest, ENUM_TIMEFRAMES timeframe)
   {
      int seconds = PeriodSeconds(timeframe);
      return (seconds >= 86400 || newest - oldest == 2 * seconds);
   }

   void UpdateSnapshot(const SMarketContext &context, bool isNewCandle)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)context.marketData.time + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId      = newSnapshotId;
      m_currentSnapshot.parentId        = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber  = m_snapshotSequence;
      m_currentSnapshot.timestamp       = context.timestamp;
      m_currentSnapshot.activeGapsCount = MathMin(m_repository.Count(), MAX_ACTIVE_FVGS);
      for(int i = 0; i < m_currentSnapshot.activeGapsCount; i++)
         m_repository.Get(m_repository.Count() - 1 - i, m_currentSnapshot.activeGaps[i]);

      if(isNewCandle)
         m_cache.AddSnapshot(m_currentSnapshot);
      m_lastSnapshotId = newSnapshotId;
   }
};
