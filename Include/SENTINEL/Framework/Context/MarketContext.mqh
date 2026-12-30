//+------------------------------------------------------------------+
//|                                                MarketContext.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Data/MarketDataSnapshot.mqh"
#include "../../Engines/Structure/StructureSnapshot.mqh"
#include "../../Engines/Liquidity/LiquiditySnapshot.mqh"
#include "../Zones/ZoneSnapshot.mqh"
#include "../../Engines/Session/SessionSnapshot.mqh"
#include "../../Engines/State/MarketStateSnapshot.mqh"
#include "../../Engines/Volume/VolumeSnapshot.mqh"
#include "../../Engines/OrderFlow/OrderFlowSnapshot.mqh"
#include "../../Framework/Features/FeatureSnapshot.mqh"
#include "../../Framework/Decisions/DecisionSnapshot.mqh"
#include "../../Engines/OrderBlock/OrderBlockSnapshot.mqh"
#include "../../Engines/FVG/FVGSnapshot.mqh"
#include "../../Engines/Confluence/ConfluenceSnapshot.mqh"
#include "../../Engines/DealingRange/DealingRangeTypes.mqh"
#include "../../Engines/ICTModels/ICTModelTypes.mqh"

/// @struct SMarketContext
/// @brief Unified, immutable snapshot representing the complete market state at a specific moment.
struct SMarketContext
{
   // Context Versioning & Lineage Metadata
   ulong                contextId;        ///< Unique identifier for this context
   ulong                parentId;         ///< Identifier of previous context
   ulong                sequenceNumber;   ///< Monotonically increasing sequence number
   datetime             timestamp;

   // Aggregated Snapshots (by value copy to guarantee immutability)
   SMarketDataSnapshot  marketData;
   SStructureSnapshot   structure;
   SLiquiditySnapshot   liquidity;
   SZoneSnapshot        zones;
   SSessionSnapshot     session;
   SMarketStateSnapshot state;
   SVolumeSnapshot      volume;
   SOrderFlowSnapshot   orderFlow;
   SFeatureSnapshot     features;
   SDecisionSnapshot    decisions;
   SOrderBlockSnapshot  orderBlocks;
   SFVGSnapshot         fairValueGaps;
   SConfluenceSnapshot  confluence;
   SDealingRange        dealingRange;     ///< Shown on the chart only, no score uses it
   SICTModelSnapshot    ictModels;        ///< Shown on the chart only, no score uses it

   /// @brief Resets all aggregated snapshots to clean zero state.
   void Reset()
   {
      contextId      = 0;
      parentId       = 0;
      sequenceNumber = 0;
      timestamp      = 0;
      marketData.Reset();
      structure.Reset();
      liquidity.Reset();
      zones.Reset();
      session.Reset();
      state.Reset();
      volume.Reset();
      orderFlow.Reset();
      features.Reset();
      decisions.Reset();
      orderBlocks.Reset();
      fairValueGaps.Reset();
      confluence.Reset();
      dealingRange.Reset();
      ictModels.Reset();
   }
};
