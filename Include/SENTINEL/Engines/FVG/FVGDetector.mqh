//+------------------------------------------------------------------+
//|                                                  FVGDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"
#include "FVGTypes.mqh"
#include "FVGConfiguration.mqh"

/// @class CFVGDetector
/// @brief Scans a 3-candle history sequence to identify Fair Value Gaps.
class CFVGDetector
{
private:
   static ulong m_idSeq;

public:
   /// @brief Scans 3 consecutive closed bars to detect FVG.
   /// @param bar0 The most recently closed bar (Candle i-1)
   /// @param bar1 The middle bar (Candle i-2)
   /// @param bar2 The oldest bar (Candle i-3)
   /// @param averageRange Average candle range before the move, used only for the strength.
   static bool Detect(const SBarData &bar0, const SBarData &bar1, const SBarData &bar2, double point,
                      double averageRange, const CFVGConfiguration &config, SFairValueGap &outGap)
   {
      if(point <= 0.0) point = 0.00001;
      double minimum = config.MinGapSizePoints() * point - point * 0.001; // Prices are not exact in binary

      bool isBullish = (bar0.low > bar2.high && bar0.low - bar2.high >= minimum);
      bool isBearish = (bar2.low > bar0.high && bar2.low - bar0.high >= minimum);
      if(!isBullish && !isBearish)
         return false;

      outGap.Reset();
      outGap.id             = ++m_idSeq;
      outGap.direction      = isBullish ? FVG_BULLISH : FVG_BEARISH;
      outGap.lowerPrice     = isBullish ? bar2.high : bar0.high;
      outGap.upperPrice     = isBullish ? bar0.low : bar2.low;
      outGap.midPrice       = (outGap.lowerPrice + outGap.upperPrice) / 2.0;
      outGap.gapSize        = outGap.upperPrice - outGap.lowerPrice;
      outGap.creationTime   = bar1.time;
      outGap.strength       = (averageRange > 0.0) ? MathMin(100.0, 100.0 * outGap.gapSize / averageRange) : 0.0;
      outGap.freshness      = 100.0;
      outGap.lifecycleState = FVG_STATE_CREATED;
      return true;
   }
};

ulong CFVGDetector::m_idSeq = 0;
