//+------------------------------------------------------------------+
//|                                                ActivityGuide.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Context/MarketContext.mqh"
#include "../Features/FeatureEngine.mqh"
#include "../../Engines/Volume/VolumeEngine.mqh"
#include "../../Engines/OrderFlow/OrderFlowEngine.mqh"
#include "DecisionEngine.mqh"

/// @enum ENUM_ACTIVITY_LEVEL
/// @brief How much the market tends to move next. Says nothing about direction.
enum ENUM_ACTIVITY_LEVEL
{
   ACTIVITY_UNKNOWN = 0,
   ACTIVITY_QUIET,
   ACTIVITY_NORMAL,
   ACTIVITY_ACTIVE
};

/// @struct SActivityReading
/// @brief Activity level of the last closed candle and the scores behind it.
struct SActivityReading
{
   ENUM_ACTIVITY_LEVEL level;
   double              score;          ///< 0.0 to 100.0, average of the four below
   double              trendScore;
   double              volumeScore;
   double              orderFlowScore;
   double              sessionScore;
   datetime            candleTime;

   void Reset() { ZeroMemory(this); }
};

/// @class CActivityGuide
/// @brief Turns the Decision label into quiet, normal or active, once per closed candle.
/// @details Works on its own copy of the context, so the confluence score, which reads the same fields, is not affected.
class CActivityGuide
{
private:
   CVolumeEngine    m_volume;
   COrderFlowEngine m_orderFlow;
   CFeatureEngine   m_features;
   CDecisionEngine  m_decisions;
   SMarketContext   m_context;
   SActivityReading m_reading;

public:
   CActivityGuide()
   {
      m_context.Reset();
      m_reading.Reset();
   }

   void Initialize()
   {
      m_volume.Initialize(NULL, NULL);
      m_orderFlow.Initialize(NULL, NULL);
      m_features.Initialize(NULL, NULL);
      m_decisions.Initialize(NULL, NULL);
   }

   void Shutdown()
   {
      m_volume.Shutdown();
      m_orderFlow.Shutdown();
      m_features.Shutdown();
      m_decisions.Shutdown();
      m_reading.Reset();
   }

   /// @brief Needs market data, structure and session to be up to date. Safe to call on every tick.
   void Update(const SMarketContext &context)
   {
      datetime candleTime = context.marketData.previousCandle.time;
      if(context.marketData.bid <= 0.0 || context.structure.barsProcessed == 0 || candleTime <= m_reading.candleTime)
         return;

      m_context = context;
      m_volume.ProcessVolume(m_context);
      if(m_volume.LastCandleTime() != candleTime)
         return; // Volume history is still loading; retried on the next tick
      m_context.volume = m_volume.GetSnapshot();
      m_orderFlow.ProcessOrderFlow(m_context);
      m_context.orderFlow = m_orderFlow.GetSnapshot();
      m_features.ProcessFeatures(m_context);
      m_decisions.ProcessDecision(m_features.GetSnapshot());
      SDecisionSnapshot decision = m_decisions.GetSnapshot();

      m_reading.candleTime     = candleTime;
      m_reading.score          = decision.overallScore;
      m_reading.trendScore     = decision.trendScore;
      m_reading.volumeScore    = decision.volumeScore;
      m_reading.orderFlowScore = decision.orderFlowScore;
      m_reading.sessionScore   = decision.sessionScore;
      m_reading.level          = (m_context.volume.rollingAverageVolume > 0.0) ? LevelOf(decision.recommendation) : ACTIVITY_UNKNOWN;
   }

   SActivityReading GetReading() const { return m_reading; }

   static ENUM_ACTIVITY_LEVEL LevelOf(ENUM_GENERIC_RECOMMENDATION recommendation)
   {
      if(recommendation == RECOMMEND_FAVORABLE || recommendation == RECOMMEND_HIGH_CONFLUENCE)
         return ACTIVITY_ACTIVE;
      if(recommendation == RECOMMEND_UNFAVORABLE)
         return ACTIVITY_QUIET;
      return ACTIVITY_NORMAL;
   }

   /// @brief The guide passed its tests on these timeframes only. It failed on H1.
   static bool IsSupportedTimeframe(ENUM_TIMEFRAMES timeframe)
   {
      return timeframe == PERIOD_M5 || timeframe == PERIOD_M15;
   }

   /// @brief The guide was only measured on gold.
   static bool IsSupportedSymbol(const string symbol) { return StringFind(symbol, "XAU") >= 0; }

   static string LevelName(ENUM_ACTIVITY_LEVEL level)
   {
      switch(level)
      {
         case ACTIVITY_QUIET:  return "QUIET";
         case ACTIVITY_NORMAL: return "NORMAL";
         case ACTIVITY_ACTIVE: return "ACTIVE";
      }
      return "WAITING FOR DATA";
   }
};
