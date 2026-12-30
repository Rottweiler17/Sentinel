//+------------------------------------------------------------------+
//|                                              SessionDetector.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "SessionTypes.mqh"
#include "SessionConfiguration.mqh"

/// @class CSessionDetector
/// @brief Detects active trading session and overlaps based on current broker timestamp.
class CSessionDetector
{
public:
   /// @brief Evaluates session type from current hour.
   static ENUM_MARKET_SESSION DetectSession(datetime timeVal, const CSessionConfiguration &config)
   {
      MqlDateTime dt;
      TimeToStruct(timeVal, dt);
      int hour = dt.hour;

      // 1. London - New York Overlap (usually 13:00 to 16:00 GMT depending on offset)
      if(hour >= config.NewYorkStart() && hour < config.LondonEnd())
         return SESSION_MKT_OVERLAP_LDN_NY;

      // 2. Asian - London Overlap
      if(hour >= config.LondonStart() && hour < config.AsianEnd())
         return SESSION_MKT_OVERLAP_ASIA_LDN;

      // 3. New York Session
      if(hour >= config.NewYorkStart() || hour < config.NewYorkEnd())
      {
         if(config.NewYorkStart() < config.NewYorkEnd())
         {
            if(hour >= config.NewYorkStart() && hour < config.NewYorkEnd()) return SESSION_MKT_NEWYORK;
         }
         else
         {
            if(hour >= config.NewYorkStart() || hour < config.NewYorkEnd()) return SESSION_MKT_NEWYORK;
         }
      }

      // 4. London Session
      if(hour >= config.LondonStart() && hour < config.LondonEnd())
         return SESSION_MKT_LONDON;

      // 5. Asian Session
      if(hour >= config.AsianStart() && hour < config.AsianEnd())
         return SESSION_MKT_ASIAN;

      // 6. Sydney Session
      if(hour >= config.SydneyStart() || hour < config.SydneyEnd())
      {
         if(config.SydneyStart() < config.SydneyEnd())
         {
            if(hour >= config.SydneyStart() && hour < config.SydneyEnd()) return SESSION_MKT_SYDNEY;
         }
         else
         {
            if(hour >= config.SydneyStart() || hour < config.SydneyEnd()) return SESSION_MKT_SYDNEY;
         }
      }

      return SESSION_MKT_UNKNOWN;
   }

   /// @brief Hour the session running at `timeVal` began, 0 outside all sessions.
   static datetime SessionStart(datetime timeVal, const CSessionConfiguration &config)
   {
      ENUM_MARKET_SESSION session = DetectSession(timeVal, config);
      if(session == SESSION_MKT_UNKNOWN) return 0;

      datetime hour = timeVal - timeVal % 3600;
      for(int i = 0; i < 23 && DetectSession(hour - 3600, config) == session; i++)
         hour -= 3600;
      return hour;
   }

   /// @brief Hour the session running at `timeVal` ends, 0 outside all sessions.
   static datetime SessionEnd(datetime timeVal, const CSessionConfiguration &config)
   {
      ENUM_MARKET_SESSION session = DetectSession(timeVal, config);
      if(session == SESSION_MKT_UNKNOWN) return 0;

      datetime hour = timeVal - timeVal % 3600 + 3600;
      for(int i = 0; i < 23 && DetectSession(hour, config) == session; i++)
         hour += 3600;
      return hour;
   }

   static string SessionName(ENUM_MARKET_SESSION session)
   {
      switch(session)
      {
         case SESSION_MKT_ASIAN:            return "Asian";
         case SESSION_MKT_LONDON:           return "London";
         case SESSION_MKT_NEWYORK:          return "New York";
         case SESSION_MKT_SYDNEY:           return "Sydney";
         case SESSION_MKT_OVERLAP_LDN_NY:   return "London + New York";
         case SESSION_MKT_OVERLAP_ASIA_LDN: return "Asian + London";
      }
      return "None";
   }
};
