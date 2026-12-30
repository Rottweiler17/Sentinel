//+------------------------------------------------------------------+
//|                                              MarketStateEngine.mqh|
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "../../Data/ClosedCandleFeed.mqh"
#include "IMarketStateEngine.mqh"
#include "MarketStateConfiguration.mqh"
#include "MarketStateCache.mqh"
#include "MarketStateAnalyzer.mqh"
#include "MarketStateClassifier.mqh"
#include "MarketStateStatistics.mqh"
#include "MarketStateEvents.mqh"

#define VOLATILITY_RECENT_CANDLES 14
#define VOLATILITY_USUAL_CANDLES  100

/// @class CMarketStateEngine
/// @brief Master Market State Classification Engine. Evaluates structural trend, candle ranges, and sweeps to classify environment states.
class CMarketStateEngine : public CBaseEngine
{
private:
   CMarketStateConfiguration  m_config;
   CMarketStateCache          m_cache;
   CMarketStateStatistics     m_stats;
   SMarketStateSnapshot       m_currentSnapshot;

   double                     m_rangeRatio;
   datetime                   m_rangeTime;     ///< Closed candle m_rangeRatio was measured on

   ulong                      m_snapshotSequence;
   ulong                      m_lastSnapshotId;

public:
   CMarketStateEngine()
      : CBaseEngine("MarketStateEngine"),
        m_rangeRatio(0.0),
        m_rangeTime(0),
        m_snapshotSequence(0),
        m_lastSnapshotId(0)
   {
      m_currentSnapshot.Reset();
   }

   /// @brief Initializes MarketStateEngine.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, "MarketStateEngine initialized.");
      return true;
   }

   /// @brief EventBus listener.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Processes state updates purely from Context snapshots.
   virtual void ProcessState(const SMarketContext &context)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0) return;

      m_stats.RecordAnalysis();
      UpdateRangeRatio(context.marketData);

      // 1. Analyze and classify current state
      ENUM_MARKET_ENVIRONMENT_STATE newState = CMarketStateClassifier::ClassifyState(context, m_config);
      ENUM_VOLATILITY_RATING volRating = CMarketStateAnalyzer::AnalyzeVolatility(m_rangeRatio, m_config);
      double trendInt = CMarketStateAnalyzer::AnalyzeTrendRating(context);

      bool isTransition = (newState != m_currentSnapshot.currentState);
      if(isTransition)
      {
         m_stats.RecordTransition();

         if(m_eventBusRef != NULL)
            m_eventBusRef.Publish(CMarketStateEvents::CreateStateChangedEvent(newState, context.marketData.time));
      }

      // 2. Update snapshot
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)context.timestamp + m_snapshotSequence;

      m_currentSnapshot.snapshotId       = newSnapshotId;
      m_currentSnapshot.parentId         = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber   = m_snapshotSequence;
      m_currentSnapshot.currentState     = newState;
      m_currentSnapshot.volatilityRating = volRating;
      m_currentSnapshot.trendRating      = trendInt;
      m_currentSnapshot.isTransitioning  = isTransition;
      m_currentSnapshot.rangeRatio       = m_rangeRatio;
      m_currentSnapshot.strength         = MathAbs(trendInt);
      m_currentSnapshot.timestamp        = context.timestamp;

      m_cache.AddSnapshot(m_currentSnapshot);
      m_lastSnapshotId = newSnapshotId;
   }

   bool GetSnapshot(SMarketStateSnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SMarketStateSnapshot GetSnapshot() const { return m_currentSnapshot; }

private:
   /// @brief Measured once per closed candle. Stays 0, and is retried, until enough history is loaded.
   void UpdateRangeRatio(const SMarketDataSnapshot &market)
   {
      if(market.previousCandle.time <= m_rangeTime) return;

      SBarData candles[];
      int    count = CClosedCandleFeed::Collect(market, 0, VOLATILITY_USUAL_CANDLES, candles);
      double usual = (count == VOLATILITY_USUAL_CANDLES) ? CClosedCandleFeed::AverageRange(candles, count - 1, count) : 0.0;
      if(usual <= 0.0)
      {
         m_rangeRatio = 0.0;
         return;
      }
      m_rangeRatio = CClosedCandleFeed::AverageRange(candles, count - 1, VOLATILITY_RECENT_CANDLES) / usual;
      m_rangeTime  = market.previousCandle.time;
   }
};
