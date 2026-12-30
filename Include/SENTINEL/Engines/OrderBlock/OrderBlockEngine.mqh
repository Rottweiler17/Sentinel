//+------------------------------------------------------------------+
//|                                             OrderBlockEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/ClosedCandleFeed.mqh"
#include "IOrderBlockEngine.mqh"
#include "OrderBlockConfiguration.mqh"
#include "OrderBlockCache.mqh"
#include "OrderBlockDetector.mqh"
#include "OrderBlockLifecycleManager.mqh"
#include "OrderBlockRepository.mqh"
#include "OrderBlockStatistics.mqh"
#include "OrderBlockValidator.mqh"
#include "OrderBlockEvents.mqh"

#define ORDERBLOCK_STORED_CANDLES 300

/// @class COrderBlockEngine
/// @brief Master Order Block Engine. Each structure break marks the candle it started from; the block is then followed until it is used up, broken or too old.
class COrderBlockEngine : public CBaseEngine
{
private:
   COrderBlockConfiguration m_config;
   COrderBlockCache         m_cache;
   COrderBlockRepository    m_repository;       ///< Standing blocks only
   COrderBlockStatistics    m_stats;
   SOrderBlockSnapshot      m_currentSnapshot;

   SBarData                 m_candles[];        ///< Newest closed candles, oldest first
   datetime                 m_lastCandleTime;
   string                   m_feedSymbol;
   ENUM_TIMEFRAMES          m_feedTimeframe;

   ulong                    m_snapshotSequence;
   ulong                    m_lastSnapshotId;

public:
   COrderBlockEngine()
      : CBaseEngine("OrderBlockEngine"),
        m_snapshotSequence(0),
        m_lastSnapshotId(0)
   {
      Reset();
   }

   /// @brief Forgets all blocks, for example after a symbol or timeframe change.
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

   /// @brief Initializes OrderBlockEngine.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      if(config != NULL)
      {
         m_config.SetMinStrength(config.GetDouble("orderblock.min_strength", 50.0));
         m_config.SetRetestLimit((int)config.GetInt("orderblock.retest_limit", 3));
         m_config.SetMaxAgeCandles((int)config.GetInt("orderblock.max_age_candles", 500));
      }

      if(m_eventBusRef != NULL)
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));

      CLogger::Info(m_engineName, "OrderBlockEngine initialized successfully.");
      return true;
   }

   /// @brief EventBus subscriber logic.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Applies every newly closed candle once. Safe to call on every tick. Structure must be updated first.
   /// @details The start-up replay only knows the breaks still listed in the structure snapshot (newest 10 of each kind).
   virtual void ProcessOrderBlocks(const SMarketContext &context)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0) return;

      if(m_lastCandleTime > 0 && (context.marketData.symbol != m_feedSymbol || context.marketData.timeframe != m_feedTimeframe))
         Reset();
      m_feedSymbol    = context.marketData.symbol;
      m_feedTimeframe = context.marketData.timeframe;

      SBarData candles[];
      int  count   = 0;
      bool isFirst = (m_lastCandleTime == 0);
      if(!isFirst || context.structure.barsProcessed > 0) // Starting before structure is ready would skip the replay
         count = CClosedCandleFeed::Collect(context.marketData, m_lastCandleTime, m_config.MaxAgeCandles() + ORDERBLOCK_STORED_CANDLES, candles);
      for(int i = 0; i < count; i++)
         ApplyCandle(candles[i], context, isFirst && i < count - 1);

      UpdateSnapshot(context, count > 0);
   }

   virtual bool GetSnapshot(SOrderBlockSnapshot &snapshot) const
   {
      snapshot = m_currentSnapshot;
      return true;
   }

   virtual SOrderBlockSnapshot GetSnapshot() const
   {
      return m_currentSnapshot;
   }

   /// @brief Totals since start-up, replayed candles included.
   COrderBlockStatistics Statistics() const { return m_stats; }

private:
   void ApplyCandle(const SBarData &candle, const SMarketContext &context, bool isReplay)
   {
      for(int i = m_repository.Count() - 1; i >= 0; i--)
      {
         SOrderBlock block;
         if(!m_repository.Get(i, block)) continue;
         COrderBlockLifecycleManager::UpdateLifecycle(candle, m_config, block);
         if(block.IsStanding())
         {
            m_repository.Update(i, block);
            continue;
         }
         m_stats.RecordFinished(block.lifecycleState);
         m_repository.RemoveAt(i);
      }

      if(ArraySize(m_candles) >= ORDERBLOCK_STORED_CANDLES)
         ArrayRemove(m_candles, 0, 1);
      int size = ArraySize(m_candles) + 1;
      ArrayResize(m_candles, size, ORDERBLOCK_STORED_CANDLES);
      m_candles[size - 1] = candle;
      m_lastCandleTime    = candle.time;

      bool   isBullish;
      double swingPrice;
      if(!FindBreak(context.structure, candle.time, isBullish, swingPrice))
         return;

      SOrderBlock block;
      if(!COrderBlockDetector::Detect(m_candles, isBullish, swingPrice, context.marketData.point, block) || !COrderBlockValidator::IsValidBlock(block))
         return;
      if(block.strength < m_config.MinStrength() || m_repository.Contains(block.creationTime, block.direction))
         return;

      m_repository.Add(block);
      m_stats.RecordDetection();
      if(m_eventBusRef != NULL && !isReplay)
         m_eventBusRef.Publish(COrderBlockEvents::CreateCreatedEvent(block, context.marketData.time));
   }

   /// @brief Looks up the structure break, BOS or CHOCH, made by the candle at `time`. There is at most one per candle.
   static bool FindBreak(const SStructureSnapshot &structure, datetime time, bool &isBullish, double &swingPrice)
   {
      for(int i = 0; i < structure.recentBOSCount; i++)
      {
         if(structure.recentBOS[i].time != time) continue;
         isBullish  = (structure.recentBOS[i].type == BREAK_BOS_BULLISH);
         swingPrice = structure.recentBOS[i].brokenSwingPrice;
         return true;
      }
      for(int i = 0; i < structure.recentCHOCHCount; i++)
      {
         if(structure.recentCHOCH[i].time != time) continue;
         isBullish  = (structure.recentCHOCH[i].type == BREAK_CHOCH_BULLISH);
         swingPrice = structure.recentCHOCH[i].brokenSwingPrice;
         return true;
      }
      return false;
   }

   void UpdateSnapshot(const SMarketContext &context, bool isNewCandle)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)context.marketData.time + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId        = newSnapshotId;
      m_currentSnapshot.parentId          = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber    = m_snapshotSequence;
      m_currentSnapshot.timestamp         = context.timestamp;
      m_currentSnapshot.activeBlocksCount = MathMin(m_repository.Count(), MAX_ACTIVE_ORDERBLOCKS);
      for(int i = 0; i < m_currentSnapshot.activeBlocksCount; i++)
         m_repository.Get(m_repository.Count() - 1 - i, m_currentSnapshot.activeBlocks[i]);

      if(isNewCandle)
         m_cache.AddSnapshot(m_currentSnapshot);
      m_lastSnapshotId = newSnapshotId;
   }
};
