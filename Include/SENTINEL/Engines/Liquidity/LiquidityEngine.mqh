//+------------------------------------------------------------------+
//|                                              LiquidityEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/MarketDataSnapshot.mqh"
#include "../Structure/StructureSnapshot.mqh"
#include "LiquiditySnapshot.mqh"
#include "LiquidityCache.mqh"
#include "LiquidityDetector.mqh"
#include "LiquidityStatistics.mqh"
#include "LiquidityEvents.mqh"
#include "ILiquidityEngine.mqh"

/// @class CLiquidityEngine
/// @brief Master Institutional Liquidity Engine. Single source of truth for all liquidity pools, BSL/SSL, confidence scores, and sweeps.
class CLiquidityEngine : public CBaseEngine
{
private:
   CLiquidityDetector   m_detector;
   CLiquidityCache      m_cache;
   CLiquidityStatistics m_stats;
   SLiquiditySnapshot   m_currentSnapshot;

   ulong                m_snapshotSequence;
   ulong                m_lastSnapshotId;

   SSwingPoint          m_lastHigh;          ///< Newest swing high already turned into a level
   SSwingPoint          m_lastLow;
   datetime             m_lastCandleTime;    ///< Newest closed candle already applied
   SLiquiditySweep      m_latestSweep;
   int                  m_candlesSinceSweep;
   int                  m_sweepMemory;       ///< Closed candles for which a sweep still counts as recent
   string               m_feedSymbol;
   ENUM_TIMEFRAMES      m_feedTimeframe;
   bool                 m_isReplayingHistory;

public:
   CLiquidityEngine(double tolerancePips = 3.0)
      : CBaseEngine("LiquidityEngine"),
        m_detector(tolerancePips),
        m_snapshotSequence(0),
        m_lastSnapshotId(0),
        m_sweepMemory(12)
   {
      Reset();
   }

   /// @brief Forgets all levels and sweeps, for example after a symbol or timeframe change.
   void Reset()
   {
      m_cache.Clear();
      m_stats.Reset();
      ZeroMemory(m_lastHigh);
      ZeroMemory(m_lastLow);
      ZeroMemory(m_latestSweep);
      m_lastCandleTime     = 0;
      m_candlesSinceSweep  = 0;
      m_feedSymbol         = "";
      m_feedTimeframe      = PERIOD_CURRENT;
      m_isReplayingHistory = false;
      m_currentSnapshot.Reset();
   }

   /// @brief Initializes LiquidityEngine and subscribes to events on EventBus.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      double tolerance = 3.0;
      if(config != NULL)
      {
         tolerance     = config.GetDouble("liquidity.tolerance_pips", 3.0);
         m_sweepMemory = (int)config.GetInt("liquidity.sweep_memory_candles", 12);
      }
      m_detector.SetTolerance(tolerance);

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
         m_eventBusRef.Subscribe(EVENT_MKT_SWING_FOUND, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, StringFormat("LiquidityEngine initialized with tolerance = %.1f pips.", tolerance));
      return true;
   }

   /// @brief Consumes event notifications dispatched from EventBus.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Primary liquidity calculation method consuming MarketDataSnapshot and StructureSnapshot.
   /// @details Each major swing makes one level. A level ends once, on a closed candle: swept if the wick goes
   ///          through and the close comes back, broken if the close is beyond it. Safe to call on every tick.
   void ProcessLiquidity(const SMarketDataSnapshot &marketSnap, const SStructureSnapshot &structSnap)
   {
      if(!m_isEnabled || marketSnap.bid <= 0.0) return;

      if(m_lastCandleTime > 0 && (marketSnap.symbol != m_feedSymbol || marketSnap.timeframe != m_feedTimeframe))
         Reset();
      m_feedSymbol    = marketSnap.symbol;
      m_feedTimeframe = marketSnap.timeframe;

      SyncClosedCandles(marketSnap, structSnap);
      UpdateSnapshot(marketSnap);
   }

   /// @brief Gets reference or copy of current immutable LiquiditySnapshot.
   bool GetSnapshot(SLiquiditySnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SLiquiditySnapshot GetSnapshot() const { return m_currentSnapshot; }

private:
   /// @brief Applies every closed candle not seen yet, in time order. At start-up this replays from the oldest known swing.
   void SyncClosedCandles(const SMarketDataSnapshot &marketSnap, const SStructureSnapshot &structSnap)
   {
      datetime newest = marketSnap.previousCandle.time;
      if(newest <= m_lastCandleTime)
         return;

      bool     isFirst = (m_lastCandleTime == 0);
      if(isFirst && structSnap.latestSwingHigh.type != SWING_TYPE_HIGH && structSnap.latestSwingLow.type != SWING_TYPE_LOW)
         return; // No swings yet. Starting now would skip the replay once structure history arrives

      datetime from    = m_lastCandleTime + 1;
      if(isFirst)
         from = (structSnap.recentSwingsCount > 0) ? structSnap.recentSwings[structSnap.recentSwingsCount - 1].time : newest;

      if(marketSnap.symbol != "" && from < newest && (isFirst || newest - m_lastCandleTime > PeriodSeconds(marketSnap.timeframe)))
      {
         MqlRates rates[];
         ArraySetAsSeries(rates, false); // Oldest first
         int count = CopyRates(marketSnap.symbol, marketSnap.timeframe, from, newest, rates);
         if(count <= 0)
            return; // History not ready; retried on the next tick with nothing skipped

         m_isReplayingHistory = isFirst;
         for(int i = 0; i < count; i++)
         {
            if(rates[i].time >= newest) break;
            SBarData candle;
            ZeroMemory(candle);
            candle.time  = rates[i].time;
            candle.open  = rates[i].open;
            candle.high  = rates[i].high;
            candle.low   = rates[i].low;
            candle.close = rates[i].close;
            ApplyCandle(candle, structSnap, marketSnap.point);
         }
         m_isReplayingHistory = false;
      }
      ApplyCandle(marketSnap.previousCandle, structSnap, marketSnap.point);
   }

   void ApplyCandle(const SBarData &candle, const SStructureSnapshot &structSnap, double point)
   {
      // Oldest first. The candles that confirm a swing never trade beyond it, so adding it early changes nothing
      for(int i = structSnap.recentSwingsCount - 1; i >= 0; i--)
         AddLevel(structSnap.recentSwings[i], candle.time, point);
      AddLevel(structSnap.latestSwingHigh, candle.time, point);
      AddLevel(structSnap.latestSwingLow, candle.time, point);

      m_candlesSinceSweep++;
      bool closedUp = (candle.close >= candle.open);
      FinishLevels(candle, closedUp, point);  // When one candle sweeps both sides, the side it closed away from
      FinishLevels(candle, !closedUp, point); // is recorded last and becomes the latest sweep
      m_cache.MoveConsumedPools();
      m_lastCandleTime = candle.time;
   }

   /// @brief Turns a swing into one level. A swing equal to the one before it strengthens that level if it still holds.
   void AddLevel(const SSwingPoint &swing, datetime candleTime, double point)
   {
      bool isHigh = (swing.type == SWING_TYPE_HIGH);
      if((!isHigh && swing.type != SWING_TYPE_LOW) || swing.time >= candleTime)
         return;

      SSwingPoint previous;
      if(isHigh) previous = m_lastHigh;
      else       previous = m_lastLow;
      if(swing.time <= previous.time)
         return;
      if(isHigh) m_lastHigh = swing;
      else       m_lastLow  = swing;

      SLiquidityPool pool;
      pool.Reset();
      bool isEqual = isHigh ? m_detector.EQH().DetectEQH(swing, previous, point, pool)
                            : m_detector.EQL().DetectEQL(swing, previous, point, pool);
      int existing = isEqual ? m_cache.FindActivePool(isHigh, previous.time) : -1;

      if(existing >= 0)
      {
         SLiquidityPool old;
         m_cache.GetActivePool(existing, old);
         pool.id         = old.id;
         pool.touchCount = old.touchCount + 1;
         pool.priceLevel = isHigh ? MathMax(old.priceLevel, pool.priceLevel) : MathMin(old.priceLevel, pool.priceLevel);
         m_cache.SetActivePool(existing, pool);
      }
      else
      {
         if(!isEqual)
         {
            if(isHigh) m_detector.BSL().CreateBSLFromSwing(swing, pool);
            else       m_detector.SSL().CreateSSLFromSwing(swing, pool);
         }
         m_cache.AddActivePool(pool);
         m_stats.RecordPoolDetected();
      }

      if(m_eventBusRef != NULL && !m_isReplayingHistory)
         m_eventBusRef.Publish(CLiquidityEvents::CreatePoolEvent(pool));
   }

   /// @brief Ends every level on one side that the candle went through. Several swept together make one sweep.
   void FinishLevels(const SBarData &candle, bool buySide, double point)
   {
      SLiquidityPool outermost;
      outermost.Reset();
      for(int i = 0; i < m_cache.ActivePoolsCount(); i++)
      {
         SLiquidityPool pool;
         if(!m_cache.GetActivePool(i, pool) || pool.isConsumed || pool.IsBuySide() != buySide)
            continue;
         if(buySide ? candle.high <= pool.priceLevel : candle.low >= pool.priceLevel)
            continue;

         bool swept = buySide ? candle.close <= pool.priceLevel : candle.close >= pool.priceLevel;
         if(swept && (outermost.type == LIQUIDITY_TYPE_NONE || (buySide ? pool.priceLevel > outermost.priceLevel : pool.priceLevel < outermost.priceLevel)))
            outermost = pool;

         pool.isConsumed      = true;
         pool.isSwept         = swept;
         pool.lifecycleState  = swept ? LIQUIDITY_STATE_SWEPT : LIQUIDITY_STATE_CONSUMED;
         pool.consumptionTime = candle.time;
         m_cache.SetActivePool(i, pool);
         m_stats.RecordFinished(swept);
      }

      SLiquiditySweep sweep;
      if(outermost.type == LIQUIDITY_TYPE_NONE || !m_detector.Sweep().DetectSweep(candle, outermost, point, sweep))
         return;

      m_cache.AddSweep(sweep);
      m_latestSweep       = sweep;
      m_candlesSinceSweep = 0;
      if(m_eventBusRef != NULL && !m_isReplayingHistory)
         m_eventBusRef.Publish(CLiquidityEvents::CreateSweepEvent(sweep));
   }

   /// @brief Updates current immutable SLiquiditySnapshot with version tracking & confidence scores.
   void UpdateSnapshot(const SMarketDataSnapshot &marketSnap)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)marketSnap.time + m_snapshotSequence;

      m_currentSnapshot.Reset();
      m_currentSnapshot.snapshotId            = newSnapshotId;
      m_currentSnapshot.parentId              = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber        = m_snapshotSequence;

      // Find nearest BSL and SSL relative to current price
      m_cache.FindNearestBSL(marketSnap.bid, m_currentSnapshot.nearestBSL);
      m_cache.FindNearestSSL(marketSnap.bid, m_currentSnapshot.nearestSSL);

      // Populate confidence metrics for Decision Engine
      if(m_currentSnapshot.nearestBSL.type != LIQUIDITY_TYPE_NONE)
      {
         m_currentSnapshot.overallConfidence = m_currentSnapshot.nearestBSL.confidenceScore;
         m_currentSnapshot.confidenceSource  = m_currentSnapshot.nearestBSL.sourceDescription;
      }
      else
      {
         m_currentSnapshot.overallConfidence = 80.0;
         m_currentSnapshot.confidenceSource  = "Price Structure Base";
      }

      m_cache.GetLatestOfType(LIQUIDITY_TYPE_EQUAL_HIGHS, m_currentSnapshot.latestEQH);
      m_cache.GetLatestOfType(LIQUIDITY_TYPE_EQUAL_LOWS, m_currentSnapshot.latestEQL);

      // The latest sweep stays available; its direction only counts while it is recent
      if(m_latestSweep.sweepType != SWEEP_NONE)
      {
         m_currentSnapshot.latestSweep   = m_latestSweep;
         m_currentSnapshot.sweepStrength = m_latestSweep.sweepStrength;
         if(m_candlesSinceSweep < m_sweepMemory)
            m_currentSnapshot.sweepDirection = m_latestSweep.sweepType;
      }

      m_currentSnapshot.activePoolsCount      = m_cache.ActivePoolsCount();
      m_currentSnapshot.sweptPoolsCount       = m_stats.GetStats().totalSweepsDetected;
      m_currentSnapshot.liquidityQualityScore = m_stats.GetStats().liquidityQualityScore;
      m_currentSnapshot.timestamp             = marketSnap.time;
      m_currentSnapshot.timeframe             = marketSnap.timeframe;

      m_lastSnapshotId = newSnapshotId;
   }
};
