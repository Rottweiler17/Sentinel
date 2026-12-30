//+------------------------------------------------------------------+
//|                                               ICTModelEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Data/ClosedCandleFeed.mqh"
#include "../../Framework/Context/MarketContext.mqh"
#include "FlippedZoneTracker.mqh"
#include "DayModelTracker.mqh"

#define ICT_MODEL_BACKFILL 1500 ///< Used only when no history replay ran before the first tick

/// @class CICTModelEngine
/// @brief Describes breakers, inverse gaps, the day's models, the previous day's volume profile and the 20-day range.
/// None of these beat random entries in docs/NEW_IDEAS_TEST.md, so they feed no score and no alert.
class CICTModelEngine : public CBaseEngine
{
private:
   CFlippedZoneTracker m_zones;
   CDayModelTracker    m_dayModel;
   SICTModelSnapshot   m_snapshot;
   datetime            m_lastCandleTime;
   datetime            m_referenceDay;    ///< Day for which the profile and 20-day range are complete
   string              m_feedSymbol;
   ENUM_TIMEFRAMES     m_feedTimeframe;

public:
   CICTModelEngine() : CBaseEngine("ICTModelEngine") { Reset(); }

   void Reset()
   {
      m_zones.Reset();
      m_dayModel.Reset();
      m_snapshot.Reset();
      m_lastCandleTime = 0;
      m_referenceDay   = 0;
      m_feedSymbol     = "";
      m_feedTimeframe  = PERIOD_CURRENT;
   }

   /// @brief Safe to call on every tick. Order blocks and gaps must be updated first.
   /// @param isReplay Skips the previous day's levels: they belong to the present, not to the replayed candle.
   void ProcessModels(const SMarketContext &context, bool isReplay = false)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0) return;

      if(m_lastCandleTime > 0 && (context.marketData.symbol != m_feedSymbol || context.marketData.timeframe != m_feedTimeframe))
         Reset();
      m_feedSymbol    = context.marketData.symbol;
      m_feedTimeframe = context.marketData.timeframe;

      SBarData candles[];
      int count = CClosedCandleFeed::Collect(context.marketData, m_lastCandleTime, ICT_MODEL_BACKFILL, candles);
      for(int i = 0; i < count; i++)
      {
         m_zones.ApplyCandle(candles[i]);
         m_zones.AddNew(context.orderBlocks, context.fairValueGaps, count - 1 - i);
         m_dayModel.ApplyCandle(candles[i], PeriodSeconds(m_feedTimeframe), context.marketData.point);
         m_lastCandleTime = candles[i].time;
      }
      if(count > 0)
      {
         m_zones.Fill(m_snapshot);
         m_dayModel.Fill(m_snapshot);
      }
      if(!isReplay)
         UpdateReferences(context, count > 0);
      m_snapshot.timestamp = context.timestamp;
   }

   SICTModelSnapshot GetSnapshot() const { return m_snapshot; }

private:
   /// @brief Once per day, and again on each new candle while the history is still loading.
   void UpdateReferences(const SMarketContext &context, bool isNewCandle)
   {
      datetime today = context.marketData.time - context.marketData.time % 86400;
      if(m_feedSymbol == "" || m_referenceDay == today) return;
      if(!isNewCandle && m_snapshot.previousDay.isReady) return;

      MqlRates days[];
      ArraySetAsSeries(days, true);
      int count = CopyRates(m_feedSymbol, PERIOD_D1, today - 1, 20, days);
      if(count <= 0) return;
      m_snapshot.high20 = 0.0;
      m_snapshot.low20  = 0.0;
      if(count == 20)
      {
         m_snapshot.high20 = days[0].high;
         m_snapshot.low20  = days[0].low;
         for(int i = 1; i < count; i++)
         {
            m_snapshot.high20 = MathMax(m_snapshot.high20, days[i].high);
            m_snapshot.low20  = MathMin(m_snapshot.low20, days[i].low);
         }
      }

      MqlRates rates[];
      ArraySetAsSeries(rates, false);
      int size = CopyRates(m_feedSymbol, PERIOD_M5, days[0].time, days[0].time + 86399, rates);
      if(size <= 0) return;
      SBarData candles[];
      ArrayResize(candles, size);
      for(int i = 0; i < size; i++)
      {
         ZeroMemory(candles[i]);
         candles[i].time        = rates[i].time;
         candles[i].high        = rates[i].high;
         candles[i].low         = rates[i].low;
         candles[i].close       = rates[i].close;
         candles[i].tick_volume = rates[i].tick_volume;
      }
      CVolumeProfileCalculator::Calculate(candles, 0, size, m_snapshot.previousDay);

      bool isComplete = (count == 20 && m_snapshot.previousDay.isReady && MathAbs(m_snapshot.previousDay.high - days[0].high) < context.marketData.point &&
                         MathAbs(m_snapshot.previousDay.low - days[0].low) < context.marketData.point);
      if(isComplete)
         m_referenceDay = today;
   }
};
