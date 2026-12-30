//+------------------------------------------------------------------+
//|                                                 SessionTypes.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

/// @enum ENUM_MARKET_SESSION
/// @brief Major global trading sessions.
enum ENUM_MARKET_SESSION
{
   SESSION_MKT_UNKNOWN = 0,
   SESSION_MKT_ASIAN,
   SESSION_MKT_LONDON,
   SESSION_MKT_NEWYORK,
   SESSION_MKT_SYDNEY,
   SESSION_MKT_OVERLAP_LDN_NY,
   SESSION_MKT_OVERLAP_ASIA_LDN
};

/// @struct SSessionStats
/// @brief Price statistics of the current session, from ticks seen since loading only.
struct SSessionStats
{
   double   high;
   double   low;
   double   midpoint;
   double   range;
   double   openPrice;
   double   closePrice;
   datetime highTime;
   datetime lowTime;
};

/// @struct SReferenceLevels
/// @brief Previous day, week and month, from candle history. 0 = not known.
struct SReferenceLevels
{
   double prevDayHigh;
   double prevDayLow;
   double prevWeekHigh;
   double prevWeekLow;
   double prevMonthHigh;
   double prevMonthLow;
   double currentDayOpen;
   double currentWeekOpen;
   double currentMonthOpen;
};
