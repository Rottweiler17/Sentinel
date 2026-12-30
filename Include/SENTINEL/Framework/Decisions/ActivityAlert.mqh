//+------------------------------------------------------------------+
//|                                                ActivityAlert.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "ActivityGuide.mqh"

/// @class CActivityAlert
/// @brief Decides when a change to ACTIVE deserves an alert. Showing it is up to the caller.
class CActivityAlert
{
private:
   int                 m_waitSeconds;
   ENUM_ACTIVITY_LEVEL m_lastLevel;
   datetime            m_lastCandleTime;
   datetime            m_lastAlertTime;

public:
   CActivityAlert() { Initialize(60); }

   /// @param waitMinutes Shortest time between two alerts. 0 alerts on every change to ACTIVE.
   void Initialize(int waitMinutes)
   {
      m_waitSeconds    = 60 * MathMax(waitMinutes, 0);
      m_lastLevel      = ACTIVITY_UNKNOWN;
      m_lastCandleTime = 0;
      m_lastAlertTime  = 0;
   }

   /// @brief True once for each new alert. Safe to call on every tick.
   /// @details The first reading never alerts, so loading the indicator while the market is already active stays silent.
   bool IsDue(const SActivityReading &reading)
   {
      if(reading.level == ACTIVITY_UNKNOWN || reading.candleTime <= m_lastCandleTime)
         return false;
      bool turnedActive = (reading.level == ACTIVITY_ACTIVE && m_lastLevel != ACTIVITY_ACTIVE && m_lastLevel != ACTIVITY_UNKNOWN);
      m_lastLevel      = reading.level;
      m_lastCandleTime = reading.candleTime;

      if(!turnedActive || (m_lastAlertTime > 0 && reading.candleTime - m_lastAlertTime < m_waitSeconds))
         return false;
      m_lastAlertTime = reading.candleTime;
      return true;
   }

   static string Message(string symbol, ENUM_TIMEFRAMES timeframe, const SActivityReading &reading)
   {
      return StringFormat("SENTINEL: %s %s turned ACTIVE (score %.0f). Price may move more than usual, in either direction. Not a buy or sell signal.",
                          symbol, StringSubstr(EnumToString(timeframe), 7), reading.score);
   }
};
