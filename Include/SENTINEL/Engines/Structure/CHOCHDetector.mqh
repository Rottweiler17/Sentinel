//+------------------------------------------------------------------+
//|                                                CHOCHDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"
#include "StructureValidator.mqh"

/// @class CCHOCHDetector
/// @brief Detects Change of Character (CHOCH) trend reversal events.
class CCHOCHDetector
{
private:
   ulong m_nextCHOCHId;

public:
   CCHOCHDetector() : m_nextCHOCHId(1) {}

   /// @brief Evaluates a CLOSED bar against the active counter-trend swing for CHOCH.
   bool DetectCHOCH(const SBarData &closedBar, const SSwingPoint &lastSwing, ENUM_TREND_TYPE currentTrend, SCHOCHData &outCHOCH)
   {
      if(!CStructureValidator::IsValidSwing(lastSwing) || lastSwing.isBroken) return false;

      // Bullish CHOCH (Price breaks above last Swing High during Bearish Trend)
      if(currentTrend == TREND_BEARISH && lastSwing.type == SWING_TYPE_HIGH && closedBar.close > lastSwing.price)
      {
         outCHOCH.id               = m_nextCHOCHId++;
         outCHOCH.type             = BREAK_CHOCH_BULLISH;
         outCHOCH.time             = closedBar.time;
         outCHOCH.breakPrice       = closedBar.close;
         outCHOCH.brokenSwingPrice = lastSwing.price;
         outCHOCH.timeframe        = lastSwing.timeframe;
         return true;
      }

      // Bearish CHOCH (Price breaks below last Swing Low during Bullish Trend)
      if(currentTrend == TREND_BULLISH && lastSwing.type == SWING_TYPE_LOW && closedBar.close < lastSwing.price)
      {
         outCHOCH.id               = m_nextCHOCHId++;
         outCHOCH.type             = BREAK_CHOCH_BEARISH;
         outCHOCH.time             = closedBar.time;
         outCHOCH.breakPrice       = closedBar.close;
         outCHOCH.brokenSwingPrice = lastSwing.price;
         outCHOCH.timeframe        = lastSwing.timeframe;
         return true;
      }

      return false;
   }
};
