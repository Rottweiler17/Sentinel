//+------------------------------------------------------------------+
//|                                                HistoryReplay.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Data/ClosedCandleFeed.mqh"
#include "../../Engines/Structure/StructureEngine.mqh"
#include "../../Engines/Liquidity/LiquidityEngine.mqh"
#include "../../Engines/OrderBlock/OrderBlockEngine.mqh"
#include "../../Engines/FVG/FVGEngine.mqh"
#include "../../Engines/ICTModels/ICTModelEngine.mqh"

#define REPLAY_MIN_CANDLES 11 ///< Fewest candles that can hold one swing

/// @class CHistoryReplay
/// @brief Feeds old candles to Structure, Liquidity, Order Blocks, gaps and ICT models together, one at a time, as if they had arrived live.
/// Structure's snapshot lists only its newest swings and breaks. An engine that starts from it alone misses older levels.
class CHistoryReplay
{
public:
   /// @brief Call once, before the engines see their first tick.
   /// @param context Holds the current tick. It is not changed.
   /// @return False if history is not ready. Nothing was changed, so try again on the next tick.
   static bool Run(const SMarketContext &context, int maxCandles, CStructureEngine &structure, CLiquidityEngine &liquidity,
                   COrderBlockEngine &orderBlocks, CFVGEngine &gaps, CICTModelEngine &models)
   {
      SBarData candles[];
      int count = CClosedCandleFeed::Collect(context.marketData, 0, maxCandles, candles);
      if(count < REPLAY_MIN_CANDLES)
         return false;

      SMarketContext past;
      past.Reset();
      past.marketData = context.marketData;
      for(int i = 0; i < count; i++)
      {
         past.marketData.previousCandle = candles[i];
         past.marketData.time           = candles[i].time;
         past.marketData.bid            = candles[i].close;
         past.timestamp                 = candles[i].time;

         structure.ReplayClosedBar(candles[i], past.marketData.symbol, past.marketData.timeframe);
         past.structure = structure.GetSnapshot();
         liquidity.ProcessLiquidity(past.marketData, past.structure);
         orderBlocks.ProcessOrderBlocks(past);
         gaps.ProcessFVGs(past);
         past.orderBlocks   = orderBlocks.GetSnapshot();
         past.fairValueGaps = gaps.GetSnapshot();
         models.ProcessModels(past, true);
      }
      return true;
   }
};
