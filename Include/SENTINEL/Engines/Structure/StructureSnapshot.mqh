//+------------------------------------------------------------------+
//|                                            StructureSnapshot.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"
#include "MarketStateMachine.mqh"

/// @struct SStructureSnapshot
/// @brief Immutable market structure state snapshot consumed by future engines with versioning & state machine metadata.
struct SStructureSnapshot
{
   // Snapshot Versioning & Lineage Metadata
   ulong             snapshotId;       ///< Unique identifier for this snapshot
   ulong             parentId;         ///< Identifier of previous structure snapshot
   ulong             sequenceNumber;   ///< Monotonically increasing sequence number

   // State Machine & Trend Metrics
   ENUM_MARKET_STATE currentState;     ///< Cycle state (Accumulation, Uptrend, Pullback, Continuation, Distribution)
   ENUM_TREND_TYPE   externalTrend;
   ENUM_TREND_TYPE   internalTrend;
   double            trendStrength;

   // Key Swings
   SSwingPoint       latestSwingHigh;
   SSwingPoint       latestSwingLow;
   SSwingPoint       previousSwingHigh;
   SSwingPoint       previousSwingLow;

   // Recent Swings & Structural Breaks Buffer for Visualization
   SSwingPoint       recentSwings[20];
   int               recentSwingsCount;
   SBOSData          recentBOS[10];
   int               recentBOSCount;
   SCHOCHData        recentCHOCH[10];
   int               recentCHOCHCount;

   // Structural Break State
   SBOSData          latestBOS;
   SCHOCHData        latestCHOCH;
   ENUM_BREAK_TYPE   lastBreakType;    ///< Break on the most recently closed bar, else BREAK_NONE

   // Totals since the engine was (re)initialized. The recent* buffers above hold only the newest few.
   int               totalMajorSwings;
   int               totalMinorSwings;
   int               totalBOS;
   int               totalCHOCH;
   int               barsProcessed;    ///< Closed bars analysed, history included
   datetime          timestamp;
   ENUM_TIMEFRAMES   timeframe;

   /// @brief Resets snapshot fields.
   void Reset()
   {
      snapshotId        = 0;
      parentId          = 0;
      sequenceNumber    = 0;
      currentState      = STATE_UNKNOWN;
      externalTrend     = TREND_UNKNOWN;
      internalTrend     = TREND_UNKNOWN;
      trendStrength     = 0.0;
      recentSwingsCount = 0;
      recentBOSCount    = 0;
      recentCHOCHCount  = 0;
      lastBreakType     = BREAK_NONE;
      totalMajorSwings  = 0;
      totalMinorSwings  = 0;
      totalBOS          = 0;
      totalCHOCH        = 0;
      barsProcessed     = 0;
      ZeroMemory(latestSwingHigh);
      ZeroMemory(latestSwingLow);
      ZeroMemory(previousSwingHigh);
      ZeroMemory(previousSwingLow);
      ZeroMemory(latestBOS);
      ZeroMemory(latestCHOCH);
      timestamp         = 0;
      timeframe         = PERIOD_CURRENT;
   }
};
