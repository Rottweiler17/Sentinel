//+------------------------------------------------------------------+
//|                                      ExternalStructureAnalyzer.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"

/// @class CExternalStructureAnalyzer
/// @brief Tracks the external trend from structural breaks.
/// @details Direction changes only when a candle closes through an active major swing. The published trend
///          becomes NEUTRAL (range) once two major highs and two major lows form with no break between them;
///          the underlying direction is kept, so the next break is still labelled BOS or CHOCH correctly.
class CExternalStructureAnalyzer
{
private:
   ENUM_TREND_TYPE m_direction;
   int             m_highsSinceBreak;
   int             m_lowsSinceBreak;

public:
   CExternalStructureAnalyzer() { Reset(); }

   void Reset()
   {
      m_direction       = TREND_UNKNOWN;
      m_highsSinceBreak = 0;
      m_lowsSinceBreak  = 0;
   }

   void OnMajorSwing(ENUM_SWING_TYPE type)
   {
      if(type == SWING_TYPE_HIGH) m_highsSinceBreak++;
      if(type == SWING_TYPE_LOW)  m_lowsSinceBreak++;
   }

   void OnBreak(ENUM_BREAK_TYPE type)
   {
      bool bullish = (type == BREAK_BOS_BULLISH || type == BREAK_CHOCH_BULLISH);
      m_direction       = bullish ? TREND_BULLISH : TREND_BEARISH;
      m_highsSinceBreak = 0;
      m_lowsSinceBreak  = 0;
   }

   /// @brief Direction of the last break, ignoring ranges.
   ENUM_TREND_TYPE Direction() const { return m_direction; }

   ENUM_TREND_TYPE ExternalTrend() const
   {
      if(m_highsSinceBreak >= 2 && m_lowsSinceBreak >= 2)
         return TREND_NEUTRAL;
      return m_direction;
   }
};
