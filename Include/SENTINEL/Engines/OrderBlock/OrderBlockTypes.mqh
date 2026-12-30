//+------------------------------------------------------------------+
//|                                             OrderBlockTypes.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @enum ENUM_ORDERBLOCK_DIRECTION
/// @brief Direction of order block levels.
enum ENUM_ORDERBLOCK_DIRECTION
{
   ORDERBLOCK_BULLISH = 0,
   ORDERBLOCK_BEARISH
};

/// @enum ENUM_ORDERBLOCK_LIFECYCLE
/// @brief Lifecycle tracking state for order blocks.
enum ENUM_ORDERBLOCK_LIFECYCLE
{
   ORDERBLOCK_STATE_CREATED = 0,
   ORDERBLOCK_STATE_VALIDATED,
   ORDERBLOCK_STATE_ACTIVE,
   ORDERBLOCK_STATE_RETESTED,
   ORDERBLOCK_STATE_MITIGATED,
   ORDERBLOCK_STATE_INVALIDATED,
   ORDERBLOCK_STATE_EXPIRED
};

/// @struct SOrderBlock
/// @brief Structure representing a concrete detected order block zone.
struct SOrderBlock
{
   ulong                     id;
   ENUM_ORDERBLOCK_DIRECTION direction;
   datetime                  creationTime;      ///< Time of the block's own candle, not of the later break
   
   double                    upperPrice;
   double                    lowerPrice;
   double                    midPrice;
   
   double                    strength;          ///< Largest candle body of the move away; 100 = twice the average candle range or more
   double                    confidence;        ///< Always 0: nothing measures it yet
   double                    freshness;         ///< 100 until the first retest, then lower with each one
   int                       retestCount;       ///< Separate visits; staying inside for several candles is one visit
   int                       ageCandles;        ///< Closed candles since the structure break that confirmed the block
   bool                      isTouching;        ///< The newest closed candle reached into the block
   bool                      isMitigated;       ///< Price came back to the middle of the block, so it is used up
   ENUM_ORDERBLOCK_LIFECYCLE lifecycleState;

   void Reset()
   {
      ZeroMemory(this);
      lifecycleState = ORDERBLOCK_STATE_INVALIDATED;
   }

   bool IsStanding() const
   {
      return (lifecycleState == ORDERBLOCK_STATE_CREATED || lifecycleState == ORDERBLOCK_STATE_VALIDATED ||
              lifecycleState == ORDERBLOCK_STATE_ACTIVE || lifecycleState == ORDERBLOCK_STATE_RETESTED);
   }
};
