//+------------------------------------------------------------------+
//|                                                ICTModelTypes.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Common/Types.mqh"
#include "../Structure/StructureTypes.mqh"
#include "../Volume/VolumeProfile.mqh"

#define MAX_FLIPPED_SHOWN 3 ///< Newest breakers and newest inverse gaps in the snapshot, each

/// @struct SFlippedZone
/// @brief An order block or gap that price closed through. It now counts the other way: a breaker, or an inverse gap.
struct SFlippedZone
{
   bool     isGap;
   bool     isUp;         ///< Direction it counts for now: opposite to the original after the flip
   bool     isFlipped;
   double   upperPrice;
   double   lowerPrice;
   datetime creationTime;
   datetime flipTime;
   int      ageCandles;   ///< Since creation, and from the flip onwards since the flip
   int      touchCount;   ///< Separate visits since the flip
   bool     isTouching;

   void Reset() { ZeroMemory(this); }
};

/// @enum ENUM_DAY_PHASE
/// @brief Where the day stands in the accumulation, manipulation, expansion model (Power of 3).
enum ENUM_DAY_PHASE
{
   DAY_PHASE_UNKNOWN = 0,
   DAY_PHASE_BEFORE,       ///< Before the Asian range
   DAY_PHASE_ACCUMULATION, ///< Asian range is forming
   DAY_PHASE_WAITING,      ///< Range complete, no side passed yet
   DAY_PHASE_MANIPULATION, ///< Price is beyond one side
   DAY_PHASE_JUDAS,        ///< It closed back inside: a Judas swing
   DAY_PHASE_EXPANSION,    ///< It then closed beyond the opposite side
   DAY_PHASE_NO_PATTERN    ///< Both sides were passed, or time ran out
};

/// @struct SOpeningGap
/// @brief Difference between the last close and the first open of a new day (NDOG) or week (NWOG).
struct SOpeningGap
{
   datetime time;
   double   previousClose;
   double   open;
   bool     isFilled;     ///< Price came back to the previous close

   void Reset() { ZeroMemory(this); }
};

/// @struct SDayModel
/// @brief State of the current broker day.
struct SDayModel
{
   datetime       dayStart;
   bool           isWhole;       ///< The day was followed from its first candle
   double         asianHigh;
   double         asianLow;
   ENUM_DAY_PHASE phase;
   bool           passedHigh;
   bool           passedLow;
   int            judasDirection; ///< 1 up, -1 down, 0 none
   datetime       judasTime;
   double         judasLevel;     ///< The side of the Asian range that was passed
   datetime       expansionTime;
   SOpeningGap    dayGap;
   SOpeningGap    weekGap;

   void Reset() { ZeroMemory(this); }
};

/// @struct SModelMark
/// @brief One marked candle.
struct SModelMark
{
   int      direction; ///< 1 up, -1 down, 0 none
   datetime time;
   double   price;

   void Reset() { ZeroMemory(this); }
};

/// @struct SSilverBullet
/// @brief First gap completed inside a Silver Bullet hour.
struct SSilverBullet
{
   datetime windowStart; ///< 0 when no gap was found yet
   int      direction;   ///< 1 up, -1 down
   double   upperPrice;
   double   lowerPrice;
   datetime gapTime;     ///< Candle that completed the gap
   datetime touchTime;   ///< First return to it within the same hour, 0 if none

   void Reset() { ZeroMemory(this); }
};

/// @struct SICTModelSnapshot
/// @brief Descriptions for the chart and the panel. No score or alert uses them.
struct SICTModelSnapshot
{
   datetime       timestamp;
   SFlippedZone   flipped[2 * MAX_FLIPPED_SHOWN]; ///< Breakers first, newest first
   int            flippedCount;
   int            breakerCount;                   ///< Standing now, shown or not
   int            inverseGapCount;
   SDayModel      day;
   SModelMark     turtleSoup;                     ///< Latest failed break of the last 20 candles
   SSilverBullet  silverBullet;
   SVolumeProfile previousDay;
   double         high20;                         ///< 20 finished days (IPDA range), 0 = not known
   double         low20;

   void Reset()
   {
      ZeroMemory(this);
   }
};
