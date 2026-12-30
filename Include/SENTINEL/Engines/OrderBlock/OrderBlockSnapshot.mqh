//+------------------------------------------------------------------+
//|                                           OrderBlockSnapshot.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "OrderBlockTypes.mqh"

#define MAX_ACTIVE_ORDERBLOCKS 50

/// @struct SOrderBlockSnapshot
/// @brief Immutable snapshot representing current active order blocks.
struct SOrderBlockSnapshot
{
   // Snapshot Versioning & Lineage Metadata
   ulong             snapshotId;
   ulong             parentId;
   ulong             sequenceNumber;

   // Block Array
   SOrderBlock       activeBlocks[MAX_ACTIVE_ORDERBLOCKS]; ///< Newest first
   int               activeBlocksCount;
   datetime          timestamp;

   /// @brief Resets the snapshot data.
   void Reset()
   {
      snapshotId        = 0;
      parentId          = 0;
      sequenceNumber    = 0;
      activeBlocksCount = 0;
      timestamp         = 0;

      for(int i = 0; i < MAX_ACTIVE_ORDERBLOCKS; i++)
      {
         activeBlocks[i].Reset();
      }
   }
};
