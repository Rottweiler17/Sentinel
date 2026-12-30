//+------------------------------------------------------------------+
//|                                           OrderBlockDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "OrderBlockTypes.mqh"
#include "../../Data/ClosedCandleFeed.mqh"

#define ORDERBLOCK_AVERAGE_CANDLES 20

/// @class COrderBlockDetector
/// @brief Finds the candle a structure break started from.
class COrderBlockDetector
{
private:
   static ulong m_idSeq;

public:
   /// @brief Bullish: the last down candle before price turned up from the lowest point between the broken high and the break.
   ///        Bearish is the mirror image.
   /// @param candles Closed candles, oldest first. The last one made the break.
   /// @param swingPrice Price of the swing that was broken.
   static bool Detect(const SBarData &candles[], bool isBullish, double swingPrice, double point, SOrderBlock &outBlock)
   {
      int breakIndex = ArraySize(candles) - 1;
      int swing = breakIndex - 1;
      while(swing >= 0 && MathAbs((isBullish ? candles[swing].high : candles[swing].low) - swingPrice) > point / 2.0)
         swing--;
      if(swing < 0)
         return false; // The broken swing is older than the stored candles

      int turn = swing;
      for(int i = swing + 1; i < breakIndex; i++)
         if(isBullish ? candles[i].low <= candles[turn].low : candles[i].high >= candles[turn].high)
            turn = i;

      int origin = turn;
      while(origin >= swing && (isBullish ? candles[origin].close >= candles[origin].open : candles[origin].close <= candles[origin].open))
         origin--;
      if(origin < swing)
         return false;

      double largestBody = 0.0;
      for(int i = origin + 1; i <= breakIndex; i++)
         largestBody = MathMax(largestBody, isBullish ? candles[i].close - candles[i].open : candles[i].open - candles[i].close);
      double averageRange = CClosedCandleFeed::AverageRange(candles, origin, ORDERBLOCK_AVERAGE_CANDLES);

      // The block reaches to the turning point even when a later candle made it
      outBlock.Reset();
      outBlock.id             = ++m_idSeq;
      outBlock.direction      = isBullish ? ORDERBLOCK_BULLISH : ORDERBLOCK_BEARISH;
      outBlock.creationTime   = candles[origin].time;
      outBlock.upperPrice     = isBullish ? candles[origin].high : candles[turn].high;
      outBlock.lowerPrice     = isBullish ? candles[turn].low : candles[origin].low;
      outBlock.midPrice       = (outBlock.lowerPrice + outBlock.upperPrice) / 2.0;
      outBlock.strength       = (averageRange > 0.0) ? MathMin(100.0, 50.0 * largestBody / averageRange) : 0.0;
      outBlock.freshness      = 100.0;
      outBlock.lifecycleState = ORDERBLOCK_STATE_CREATED;
      return true;
   }
};

ulong COrderBlockDetector::m_idSeq = 0;
