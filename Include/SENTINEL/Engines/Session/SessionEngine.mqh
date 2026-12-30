//+------------------------------------------------------------------+
//|                                                SessionEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Core/BaseEngine.mqh"
#include "../../Events/EventBus.mqh"
#include "ISessionEngine.mqh"
#include "SessionConfiguration.mqh"
#include "SessionCache.mqh"
#include "SessionDetector.mqh"
#include "SessionStatistics.mqh"
#include "SessionEvents.mqh"

/// @class CSessionEngine
/// @brief Master Session Engine. Tracks current trading sessions, statistics, and historical daily/weekly/monthly reference levels.
class CSessionEngine : public CBaseEngine
{
private:
   CSessionConfiguration   m_config;
   CSessionCache           m_cache;
   CSessionStatistics      m_stats;
   SSessionSnapshot        m_currentSnapshot;

   datetime                m_levelsDay;     ///< Day the reference levels were read for, 0 = read them again

   ulong                   m_snapshotSequence;
   ulong                   m_lastSnapshotId;

public:
   CSessionEngine()
      : CBaseEngine("SessionEngine"),
        m_levelsDay(0),
        m_snapshotSequence(0),
        m_lastSnapshotId(0)
   {
      m_currentSnapshot.Reset();
   }

   /// @brief Initializes SessionEngine.
   virtual bool Initialize(CConfigEngine *config, CEventBus *bus) override
   {
      if(!CBaseEngine::Initialize(config, bus))
         return false;

      int brokerOffset = 2;
      if(config != NULL)
         brokerOffset = (int)config.GetInt("session.broker_offset_hours", 2);
      m_config.SetBrokerOffsetHours(brokerOffset);

      if(m_eventBusRef != NULL)
      {
         m_eventBusRef.Subscribe(EVENT_MKT_TICK, (IEventListener*)GetPointer(this));
      }

      CLogger::Info(m_engineName, "SessionEngine initialized.");
      return true;
   }

   /// @brief EventBus subscriber handler.
   virtual void OnEvent(const SSentinelEvent &event) override
   {
      if(!m_isEnabled) return;
   }

   /// @brief Core session and reference level updating process.
   virtual void ProcessSession(const SMarketContext &context)
   {
      if(!m_isEnabled || context.marketData.bid <= 0.0) return;

      datetime curTime = context.marketData.time;
      double curPrice = context.marketData.bid;

      // 1. Detect current session hour transitions
      ENUM_MARKET_SESSION newSession = CSessionDetector::DetectSession(curTime, m_config);
      if(newSession != m_currentSnapshot.currentSession)
      {
         m_stats.RecordSessionEnd();
         m_stats.Reset();

         if(m_eventBusRef != NULL)
            m_eventBusRef.Publish(CSessionEvents::CreateSessionEvent(newSession, curTime));
      }

      m_stats.Update(curPrice, curTime);

      // 2. Previous day, week and month, once per day
      datetime dayStart = curTime - curTime % 86400;
      if(dayStart != m_levelsDay && ReadReferenceLevels(context.marketData.symbol, dayStart, curTime, m_currentSnapshot.referenceLevels))
         m_levelsDay = dayStart;

      // 3. Emit Snapshot
      UpdateSnapshot(context, newSession);
   }

   bool GetSnapshot(SSessionSnapshot &snapshot) const { snapshot = m_currentSnapshot; return true; }
   SSessionSnapshot GetSnapshot() const { return m_currentSnapshot; }

private:
   /// @brief Fills the levels from finished candles. A period without history stays 0, and false asks for a retry.
   static bool ReadReferenceLevels(const string symbol, datetime dayStart, datetime now, SReferenceLevels &levels)
   {
      ZeroMemory(levels);
      if(symbol == "") return true; // Nothing to read from

      MqlDateTime dt;
      TimeToStruct(now, dt);
      bool day   = ReadPeriod(symbol, PERIOD_D1,  dayStart,                          now, levels.prevDayHigh,   levels.prevDayLow,   levels.currentDayOpen);
      bool week  = ReadPeriod(symbol, PERIOD_W1,  dayStart - dt.day_of_week * 86400, now, levels.prevWeekHigh,  levels.prevWeekLow,  levels.currentWeekOpen);
      bool month = ReadPeriod(symbol, PERIOD_MN1, dayStart - (dt.day - 1) * 86400,   now, levels.prevMonthHigh, levels.prevMonthLow, levels.currentMonthOpen);
      return (day && week && month);
   }

   /// @param periodStart Rejects a candle older than this: MT5 has not built the current one yet.
   static bool ReadPeriod(const string symbol, ENUM_TIMEFRAMES tf, datetime periodStart, datetime now, double &prevHigh, double &prevLow, double &open)
   {
      MqlRates rates[]; // Oldest first
      if(CopyRates(symbol, tf, now, 2, rates) != 2 || rates[1].time < periodStart)
         return false;
      prevHigh = rates[0].high;
      prevLow  = rates[0].low;
      open     = rates[1].open;
      return true;
   }

   /// @brief Updates current immutable SSessionSnapshot with version tracking.
   void UpdateSnapshot(const SMarketContext &context, ENUM_MARKET_SESSION session)
   {
      m_snapshotSequence++;
      ulong newSnapshotId = (ulong)context.timestamp + m_snapshotSequence;

      m_currentSnapshot.snapshotId     = newSnapshotId;
      m_currentSnapshot.parentId       = m_lastSnapshotId;
      m_currentSnapshot.sequenceNumber = m_snapshotSequence;
      m_currentSnapshot.currentSession = session;
      m_currentSnapshot.sessionOpenTime  = CSessionDetector::SessionStart(context.marketData.time, m_config);
      m_currentSnapshot.sessionCloseTime = CSessionDetector::SessionEnd(context.marketData.time, m_config);
      m_currentSnapshot.elapsedSeconds   = (session == SESSION_MKT_UNKNOWN) ? 0 : (long)(context.marketData.time - m_currentSnapshot.sessionOpenTime);
      m_currentSnapshot.remainingSeconds = (session == SESSION_MKT_UNKNOWN) ? 0 : (long)(m_currentSnapshot.sessionCloseTime - context.marketData.time);
      m_currentSnapshot.stats          = m_stats.GetStats();
      m_currentSnapshot.timestamp      = context.timestamp;

      m_cache.AddSnapshot(m_currentSnapshot);
      m_lastSnapshotId = newSnapshotId;
   }
};
