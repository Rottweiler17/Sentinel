//+------------------------------------------------------------------+
//|                                                  BOSDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"
#include "StructureValidator.mqh"

/// @class CBOSDetector
/// @brief Detects Break of Structure (BOS) events in trend continuation direction.
class CBOSDetector
{
private:
   ulong m_nextBOSId;

public:
   CBOSDetector() : m_nextBOSId(1) {}

   /// @brief Evaluates a CLOSED bar against the active swing for BOS.
   /// @note With no established trend (TREND_UNKNOWN) the first break sets the direction and is reported as BOS.
   bool DetectBOS(const SBarData &closedBar, const SSwingPoint &lastSwing, ENUM_TREND_TYPE currentTrend, SBOSData &outBOS)
   {
      if(!CStructureValidator::IsValidSwing(lastSwing) || lastSwing.isBroken) return false;

      // Bullish Continuation BOS
      if(currentTrend != TREND_BEARISH && lastSwing.type == SWING_TYPE_HIGH && closedBar.close > lastSwing.price)
      {
         outBOS.id               = m_nextBOSId++;
         outBOS.type             = BREAK_BOS_BULLISH;
         outBOS.time             = closedBar.time;
         outBOS.breakPrice       = closedBar.close;
         outBOS.brokenSwingPrice = lastSwing.price;
         outBOS.timeframe        = lastSwing.timeframe;
         outBOS.isMajor          = true;
         return true;
      }

      // Bearish Continuation BOS
      if(currentTrend != TREND_BULLISH && lastSwing.type == SWING_TYPE_LOW && closedBar.close < lastSwing.price)
      {
         outBOS.id               = m_nextBOSId++;
         outBOS.type             = BREAK_BOS_BEARISH;
         outBOS.time             = closedBar.time;
         outBOS.breakPrice       = closedBar.close;
         outBOS.brokenSwingPrice = lastSwing.price;
         outBOS.timeframe        = lastSwing.timeframe;
         outBOS.isMajor          = true;
         return true;
      }

      return false;
   }
};
