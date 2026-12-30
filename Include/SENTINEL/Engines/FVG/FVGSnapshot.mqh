//+------------------------------------------------------------------+
//|                                                     FVGSnapshot.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "FVGTypes.mqh"

#define MAX_ACTIVE_FVGS 50

/// @struct SFVGSnapshot
/// @brief Immutable snapshot representing current active Fair Value Gaps.
struct SFVGSnapshot
{
   // Snapshot Versioning & Lineage Metadata
   ulong             snapshotId;
   ulong             parentId;
   ulong             sequenceNumber;

   // Gap Array
   SFairValueGap     activeGaps[MAX_ACTIVE_FVGS]; ///< Newest first
   int               activeGapsCount;
   datetime          timestamp;

   /// @brief Resets the snapshot data.
   void Reset()
   {
      snapshotId      = 0;
      parentId       = 0;
      sequenceNumber  = 0;
      activeGapsCount = 0;
      timestamp       = 0;

      for(int i = 0; i < MAX_ACTIVE_FVGS; i++)
      {
         activeGaps[i].Reset();
      }
   }
};
