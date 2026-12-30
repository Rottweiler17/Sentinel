//+------------------------------------------------------------------+
//|                                                     FVGTypes.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @enum ENUM_FVG_DIRECTION
/// @brief Direction of Fair Value Gaps.
enum ENUM_FVG_DIRECTION
{
   FVG_BULLISH = 0,
   FVG_BEARISH
};

/// @enum ENUM_FVG_LIFECYCLE
/// @brief Lifecycle tracking state for Fair Value Gaps.
enum ENUM_FVG_LIFECYCLE
{
   FVG_STATE_CREATED = 0,
   FVG_STATE_VALIDATED,
   FVG_STATE_ACTIVE,
   FVG_STATE_PARTIALLY_FILLED,
   FVG_STATE_COMPLETELY_FILLED,
   FVG_STATE_INVALIDATED,
   FVG_STATE_EXPIRED
};

/// @struct SFairValueGap
/// @brief Structure representing a detected Fair Value Gap zone.
struct SFairValueGap
{
   ulong               id;
   ENUM_FVG_DIRECTION  direction;
   
   double              upperPrice;
   double              lowerPrice;
   double              midPrice;
   double              gapSize;
   
   datetime            creationTime;
   
   double              strength;          ///< Gap size against the average candle range before it, 100 = one full candle or more
   double              confidence;        ///< Always 0: nothing measures it yet
   double              freshness;         ///< Part of the gap still unfilled, 0.0 to 100.0%
   double              fillPercentage;    ///< 0.0 to 100.0%
   int                 touchCount;        ///< Separate visits; staying inside for several candles is one visit
   int                 ageCandles;        ///< Closed candles since the gap was completed
   bool                isTouching;        ///< The newest closed candle reached into the gap
   ENUM_FVG_LIFECYCLE  lifecycleState;

   void Reset()
   {
      ZeroMemory(this);
      lifecycleState = FVG_STATE_INVALIDATED;
   }

   bool IsOpen() const
   {
      return (lifecycleState == FVG_STATE_CREATED || lifecycleState == FVG_STATE_VALIDATED ||
              lifecycleState == FVG_STATE_ACTIVE || lifecycleState == FVG_STATE_PARTIALLY_FILLED);
   }
};
