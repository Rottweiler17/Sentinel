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
   bool            m_recentUp[10];      ///< Directions of the last breaks, overwritten in turn
   int             m_breakCount;

public:
   CExternalStructureAnalyzer() { Reset(); }

   void Reset()
   {
      m_direction       = TREND_UNKNOWN;
      m_highsSinceBreak = 0;
      m_lowsSinceBreak  = 0;
      m_breakCount      = 0;
      ArrayInitialize(m_recentUp, false);
   }

   void OnMajorSwing(ENUM_SWING_TYPE type)
   {
      if(type == SWING_TYPE_HIGH) m_highsSinceBreak++;
      if(type == SWING_TYPE_LOW)  m_lowsSinceBreak++;
   }

   void OnBreak(ENUM_BREAK_TYPE type)
   {
      bool bullish = (type == BREAK_BOS_BULLISH || type == BREAK_CHOCH_BULLISH);
      m_recentUp[m_breakCount % ArraySize(m_recentUp)] = bullish;
      m_breakCount++;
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

   /// @brief How many of the last 10 breaks went the trend's way, as 0 to 100. 8 of 10 gives 80.
   /// @details 0 in a range or before the first break. Always divides by 10, so a few early breaks cannot look strong.
   double TrendStrength() const
   {
      ENUM_TREND_TYPE trend = ExternalTrend();
      if(trend != TREND_BULLISH && trend != TREND_BEARISH)
         return 0.0;

      int size = ArraySize(m_recentUp), agreeing = 0;
      for(int i = 0; i < MathMin(m_breakCount, size); i++)
         if(m_recentUp[i] == (trend == TREND_BULLISH)) agreeing++;
      return 100.0 * agreeing / size;
   }
};
