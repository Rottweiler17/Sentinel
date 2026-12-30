//+------------------------------------------------------------------+
//|                                              DayModelTracker.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "ICTModelTypes.mqh"
#include "../FVG/FVGDetector.mqh"

// Broker hours (New York + 7)
#define DAY_ASIA_START      2
#define DAY_ASIA_END        10
#define DAY_JUDAS_END       15
#define DAY_EXPANSION_END   23
#define TURTLE_SOUP_CANDLES 20
#define TURTLE_SOUP_MIN_AGE 4

/// @class CDayModelTracker
/// @brief Follows the time-of-day models on closed candles: Asian range, Judas swing, Power of 3, opening gaps, Silver Bullet and Turtle Soup.
/// Works up to H1. Larger candles do not fit the hours.
class CDayModelTracker
{
private:
   SDayModel         m_day;
   SModelMark        m_turtleSoup;
   SSilverBullet     m_silverBullet;
   SBarData          m_candles[];   ///< Newest closed candles, oldest first
   CFVGConfiguration m_gapConfig;

public:
   CDayModelTracker() { Reset(); }

   void Reset()
   {
      m_day.Reset();
      m_turtleSoup.Reset();
      m_silverBullet.Reset();
      ArrayResize(m_candles, 0);
   }

   static bool IsSupported(int periodSeconds) { return periodSeconds > 0 && periodSeconds <= 3600; }

   void ApplyCandle(const SBarData &candle, int periodSeconds, double point)
   {
      if(!IsSupported(periodSeconds)) return;

      datetime dayStart = candle.time - candle.time % 86400;
      if(dayStart != m_day.dayStart)
         StartDay(candle, dayStart);
      UpdateGap(candle, m_day.dayGap);
      UpdateGap(candle, m_day.weekGap);
      UpdatePhase(candle);
      FindTurtleSoup(candle);

      if(ArraySize(m_candles) >= TURTLE_SOUP_CANDLES)
         ArrayRemove(m_candles, 0, 1);
      int size = ArraySize(m_candles) + 1;
      ArrayResize(m_candles, size, TURTLE_SOUP_CANDLES);
      m_candles[size - 1] = candle;

      UpdateSilverBullet(candle, periodSeconds, point);
   }

   void Fill(SICTModelSnapshot &snapshot) const
   {
      snapshot.day          = m_day;
      snapshot.turtleSoup   = m_turtleSoup;
      snapshot.silverBullet = m_silverBullet;
   }

   static int HourOf(datetime time) { return (int)(time % 86400) / 3600; }

   /// @brief 03, 10 and 14 New York.
   static bool IsSilverBulletHour(int hour) { return hour == 10 || hour == 17 || hour == 21; }

private:
   void StartDay(const SBarData &candle, datetime dayStart)
   {
      SOpeningGap weekGap = m_day.weekGap;
      int         size    = ArraySize(m_candles);
      double      close   = (size > 0) ? m_candles[size - 1].close : 0.0;
      bool        isNewWeek = (size > 0 && WeekOf(m_candles[size - 1].time) != WeekOf(dayStart));

      m_day.Reset();
      m_day.dayStart = dayStart;
      m_day.isWhole  = (size > 0); // Otherwise the first candle seen may be in the middle of the day
      m_day.phase    = m_day.isWhole ? DAY_PHASE_BEFORE : DAY_PHASE_UNKNOWN;
      m_day.weekGap  = weekGap;
      if(size == 0) return;

      m_day.dayGap.time          = candle.time;
      m_day.dayGap.previousClose = close;
      m_day.dayGap.open          = candle.open;
      if(isNewWeek)
      {
         m_day.weekGap          = m_day.dayGap;
         m_day.weekGap.isFilled = false;
      }
   }

   /// @brief Weeks start on Monday. 1 January 1970 was a Thursday.
   static int WeekOf(datetime time) { return (int)((time / 86400 + 3) / 7); }

   static void UpdateGap(const SBarData &candle, SOpeningGap &gap)
   {
      if(gap.time == 0 || gap.isFilled) return;
      gap.isFilled = (gap.open >= gap.previousClose) ? candle.low <= gap.previousClose : candle.high >= gap.previousClose;
   }

   void UpdatePhase(const SBarData &candle)
   {
      if(!m_day.isWhole) return;

      int hour = HourOf(candle.time);
      if(hour < DAY_ASIA_START) return;
      if(hour < DAY_ASIA_END)
      {
         m_day.asianHigh = MathMax(m_day.asianHigh, candle.high);
         m_day.asianLow  = (m_day.asianLow == 0.0) ? candle.low : MathMin(m_day.asianLow, candle.low);
         m_day.phase     = DAY_PHASE_ACCUMULATION;
         return;
      }
      if(m_day.asianHigh == 0.0 || m_day.phase == DAY_PHASE_NO_PATTERN || m_day.phase == DAY_PHASE_EXPANSION) return;

      if(m_day.phase == DAY_PHASE_JUDAS)
      {
         bool isBeyond = (m_day.judasDirection > 0) ? candle.close > m_day.asianHigh : candle.close < m_day.asianLow;
         if(hour < DAY_EXPANSION_END && isBeyond)
         {
            m_day.phase         = DAY_PHASE_EXPANSION;
            m_day.expansionTime = candle.time;
         }
         return;
      }

      if(hour >= DAY_JUDAS_END)
      {
         m_day.phase = DAY_PHASE_NO_PATTERN;
         return;
      }
      m_day.passedHigh = (m_day.passedHigh || candle.high > m_day.asianHigh);
      m_day.passedLow  = (m_day.passedLow || candle.low < m_day.asianLow);
      if(m_day.passedHigh && m_day.passedLow)
         m_day.phase = DAY_PHASE_NO_PATTERN;
      else if(!m_day.passedHigh && !m_day.passedLow)
         m_day.phase = DAY_PHASE_WAITING;
      else if(candle.close > m_day.asianHigh || candle.close < m_day.asianLow)
         m_day.phase = DAY_PHASE_MANIPULATION;
      else
      {
         m_day.phase          = DAY_PHASE_JUDAS;
         m_day.judasDirection = m_day.passedHigh ? -1 : 1;
         m_day.judasTime      = candle.time;
         m_day.judasLevel     = m_day.passedHigh ? m_day.asianHigh : m_day.asianLow;
      }
   }

   void FindTurtleSoup(const SBarData &candle)
   {
      int size = ArraySize(m_candles);
      if(size < TURTLE_SOUP_CANDLES) return;

      int highest = 0, lowest = 0;
      for(int i = 1; i < size; i++)
      {
         if(m_candles[i].high >= m_candles[highest].high) highest = i;
         if(m_candles[i].low <= m_candles[lowest].low)    lowest = i;
      }
      double high   = m_candles[highest].high;
      double low    = m_candles[lowest].low;
      bool   isDown = (size - highest >= TURTLE_SOUP_MIN_AGE && candle.high > high && candle.close < high);
      bool   isUp   = (size - lowest >= TURTLE_SOUP_MIN_AGE && candle.low < low && candle.close > low);
      if(isDown == isUp) return;

      m_turtleSoup.direction = isUp ? 1 : -1;
      m_turtleSoup.time      = candle.time;
      m_turtleSoup.price     = isUp ? low : high;
   }

   void UpdateSilverBullet(const SBarData &candle, int periodSeconds, double point)
   {
      datetime window = candle.time - candle.time % 3600;
      if(!IsSilverBulletHour(HourOf(candle.time))) return;

      if(m_silverBullet.windowStart == window)
      {
         bool isUp      = (m_silverBullet.direction > 0);
         bool isTouched = isUp ? candle.low <= m_silverBullet.upperPrice : candle.high >= m_silverBullet.lowerPrice;
         if(isTouched && m_silverBullet.touchTime == 0)
            m_silverBullet.touchTime = candle.time;
         return;
      }

      int size = ArraySize(m_candles);
      SFairValueGap gap;
      if(size < 3 || candle.time - m_candles[size - 3].time != 2 * periodSeconds) return;
      if(!CFVGDetector::Detect(candle, m_candles[size - 2], m_candles[size - 3], point, 0.0, m_gapConfig, gap)) return;
      m_silverBullet.Reset();
      m_silverBullet.windowStart = window;
      m_silverBullet.direction   = (gap.direction == FVG_BULLISH) ? 1 : -1;
      m_silverBullet.upperPrice  = gap.upperPrice;
      m_silverBullet.lowerPrice  = gap.lowerPrice;
      m_silverBullet.gapTime     = candle.time;
   }
};
