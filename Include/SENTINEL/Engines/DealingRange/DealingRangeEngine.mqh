//+------------------------------------------------------------------+
//|                                           DealingRangeEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Data/ClosedCandleFeed.mqh"
#include "../../Framework/Context/MarketContext.mqh"
#include "DealingRangeDetector.mqh"

#define DEALING_RANGE_STORED_CANDLES 1500

/// @class CDealingRangeEngine
/// @brief Keeps the dealing range of the latest structure break up to date, once per closed candle.
class CDealingRangeEngine : public CBaseEngine
{
private:
   SBarData        m_candles[];       ///< Newest closed candles, oldest first
   datetime        m_lastCandleTime;
   datetime        m_lastBreakTime;
   string          m_feedSymbol;
   ENUM_TIMEFRAMES m_feedTimeframe;
   SDealingRange   m_range;

public:
   CDealingRangeEngine() : CBaseEngine("DealingRangeEngine") { Reset(); }

   /// @brief Forgets everything, for example after a symbol or timeframe change.
   void Reset()
   {
      ArrayResize(m_candles, 0);
      m_lastCandleTime = 0;
      m_lastBreakTime  = 0;
      m_feedSymbol     = "";
      m_feedTimeframe  = PERIOD_CURRENT;
      m_range.Reset();
   }

   /// @brief Safe to call on every tick. Structure must be updated first.
   void ProcessDealingRange(const SMarketContext &context)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0 || context.structure.barsProcessed == 0) return;

      if(m_lastCandleTime > 0 && (context.marketData.symbol != m_feedSymbol || context.marketData.timeframe != m_feedTimeframe))
         Reset();
      m_feedSymbol    = context.marketData.symbol;
      m_feedTimeframe = context.marketData.timeframe;

      SBarData candles[];
      int count = CClosedCandleFeed::Collect(context.marketData, m_lastCandleTime, DEALING_RANGE_STORED_CANDLES, candles);
      if(count > 0)
         Store(candles, count);

      SBOSData   bos       = context.structure.latestBOS;
      SCHOCHData choch     = context.structure.latestCHOCH;
      bool       isBOS     = (bos.time > choch.time);
      datetime   breakTime = isBOS ? bos.time : choch.time;
      if(count <= 0 && breakTime == m_lastBreakTime)
         return; // Nothing new
      m_lastBreakTime = breakTime;
      m_range.Reset();
      if(breakTime == 0)
         return;

      bool   isUp       = isBOS ? (bos.type == BREAK_BOS_BULLISH) : (choch.type == BREAK_CHOCH_BULLISH);
      double swingPrice = isBOS ? bos.brokenSwingPrice : choch.brokenSwingPrice;
      CDealingRangeDetector::Detect(m_candles, isUp ? TREND_BULLISH : TREND_BEARISH, breakTime, swingPrice, context.marketData.point, m_range);
   }

   SDealingRange GetRange() const { return m_range; }

private:
   void Store(const SBarData &candles[], int count)
   {
      int excess = ArraySize(m_candles) + count - DEALING_RANGE_STORED_CANDLES;
      if(excess > 0)
         ArrayRemove(m_candles, 0, MathMin(excess, ArraySize(m_candles)));
      int size = ArraySize(m_candles);
      ArrayResize(m_candles, size + count, DEALING_RANGE_STORED_CANDLES);
      for(int i = 0; i < count; i++)
         m_candles[size + i] = candles[i];
      m_lastCandleTime = candles[count - 1].time;
   }
};
