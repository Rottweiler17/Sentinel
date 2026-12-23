//+------------------------------------------------------------------+
//|                                              IContextEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Interfaces.mqh"
#include "MarketContext.mqh"

/// @interface IContextEngine
/// @brief Stable public interface contract for the Unified Market Context Engine.
class IContextEngine
{
public:
   virtual ~IContextEngine() {}
   virtual bool GetContext(SMarketContext &context) const = 0;
   virtual SMarketContext GetContext() const = 0;
   virtual void UpdateContext(const SMarketDataSnapshot &marketSnap,
                              const SStructureSnapshot &structSnap,
                              const SLiquiditySnapshot &liqSnap,
                              const SZoneSnapshot &zoneSnap,
                              const SSessionSnapshot &sessionSnap,
                              const SMarketStateSnapshot &stateSnap,
                              const SVolumeSnapshot &volumeSnap,
                              const SOrderFlowSnapshot &orderFlowSnap,
                              const SFeatureSnapshot &featuresSnap,
                              const SDecisionSnapshot &decisionsSnap,
                              const SOrderBlockSnapshot &orderBlocksSnap,
                              const SFVGSnapshot &fvgsSnap) = 0;
};
