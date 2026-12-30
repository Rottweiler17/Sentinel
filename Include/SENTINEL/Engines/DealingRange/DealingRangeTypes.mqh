//+------------------------------------------------------------------+
//|                                            DealingRangeTypes.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Structure/StructureTypes.mqh"

#define OTE_SHALLOW 0.618 ///< Pullback where the optimal trade entry zone starts
#define OTE_DEEP    0.79  ///< Pullback where it ends

/// @enum ENUM_RANGE_AREA
/// @brief Where a price sits in the dealing range.
enum ENUM_RANGE_AREA
{
   RANGE_AREA_NONE = 0,
   RANGE_AREA_BELOW,
   RANGE_AREA_DISCOUNT,
   RANGE_AREA_EQUILIBRIUM,
   RANGE_AREA_PREMIUM,
   RANGE_AREA_ABOVE
};

/// @struct SDealingRange
/// @brief The price move behind the latest structure break. Describes where price is, not where it will go.
struct SDealingRange
{
   bool            isActive;
   ENUM_TREND_TYPE direction;     ///< Direction of the break
   double          high;
   double          low;
   datetime        startTime;     ///< Candle the move started from: the low of a rising range, the high of a falling one
   datetime        extremeTime;   ///< Candle of the furthest point reached since
   datetime        breakTime;

   void Reset() { ZeroMemory(this); }

   double Equilibrium() const { return (high + low) / 2.0; }

   /// @brief Price after giving back `share` of the move, 0 to 1.
   double PullbackPrice(double share) const
   {
      return (direction == TREND_BULLISH) ? high - share * (high - low) : low + share * (high - low);
   }

   double OTELower() const { return MathMin(PullbackPrice(OTE_SHALLOW), PullbackPrice(OTE_DEEP)); }
   double OTEUpper() const { return MathMax(PullbackPrice(OTE_SHALLOW), PullbackPrice(OTE_DEEP)); }
   bool   IsInOTE(double price) const { return isActive && price >= OTELower() && price <= OTEUpper(); }

   /// @brief 0 at the low, 100 at the high. Outside the range it goes below 0 or above 100.
   double PositionPercent(double price) const { return isActive ? 100.0 * (price - low) / (high - low) : 0.0; }

   ENUM_RANGE_AREA AreaOf(double price) const
   {
      if(!isActive)              return RANGE_AREA_NONE;
      if(price < low)            return RANGE_AREA_BELOW;
      if(price > high)           return RANGE_AREA_ABOVE;
      if(price < Equilibrium())  return RANGE_AREA_DISCOUNT;
      if(price > Equilibrium())  return RANGE_AREA_PREMIUM;
      return RANGE_AREA_EQUILIBRIUM;
   }
};
