// Signals for docs/NEW_IDEAS_TEST.md, made by Sentinel's own classes. Input: gold6s.bin (M1, broker time). Output: nm5.csv, nm15.csv.
#include "../../Include/SENTINEL/Tests/PipelineValidationTest.mqh"
#include "../../Include/SENTINEL/Engines/ICTModels/ICTModelEngine.mqh"

int Build(const MqlRates &r[], int minutes, SBarData &q[])
{
   int n = 0, sec = minutes * 60, N = ArraySize(r);
   ArrayResize(q, N / minutes + 200000);
   for(int i = 0; i < N; i++)
   {
      datetime t = (datetime)(r[i].time / sec * sec);
      if(n == 0 || q[n - 1].time != t)
      {
         ZeroMemory(q[n]);
         q[n].time = t; q[n].open = r[i].open; q[n].high = r[i].high; q[n].low = r[i].low;
         n++;
      }
      q[n - 1].high = MathMax(q[n - 1].high, r[i].high);
      q[n - 1].low = MathMin(q[n - 1].low, r[i].low);
      q[n - 1].close = r[i].close;
      q[n - 1].tick_volume += r[i].tick_volume;
   }
   return n;
}

void Run(int minutes, ENUM_TIMEFRAMES tf, const MqlRates &r[], const SBarData &m5[], int m5Count)
{
   SBarData q[];
   int n = Build(r, minutes, q);
   static SMarketContext c;
   c.Reset();
   CStructureEngine st; st.SetSwingLength(5);
   CFVGEngine fv; COrderBlockEngine ob; CFlippedZoneTracker zones; CDayModelTracker day;
   SVolumeProfile profile; profile.Reset();
   datetime today = 0; int m5First = 0, m5Next = 0;
   int o = FileOpen(StringFormat("nm%d.csv", minutes), FILE_WRITE | FILE_TXT | FILE_ANSI);
   for(int i = 0; i < n; i++)
   {
      SBarData b = q[i];
      c.marketData.timeframe = tf; c.marketData.point = 0.01; c.marketData.previousCandle = b; c.marketData.currentCandle = b;
      c.marketData.time = b.time + minutes * 60; c.marketData.bid = b.close; c.marketData.ask = b.close; c.timestamp = c.marketData.time;
      if(b.time / 86400 != today / 86400 || today == 0)
      {
         today = b.time;
         m5First = m5Next;
         while(m5Next < m5Count && m5[m5Next].time / 86400 < b.time / 86400) m5Next++;
         CVolumeProfileCalculator::Calculate(m5, m5First, m5Next - m5First, profile);
      }
      int flip[2] = {0, 0}; // First touch of a breaker, of an inverse gap. Newest zone first
      for(int k = zones.Count() - 1; k >= 0; k--)
      {
         SFlippedZone z; zones.Get(k, z);
         if(!z.isFlipped || z.touchCount > 0 || flip[(int)z.isGap] != 0) continue;
         if(z.isUp ? (b.low <= z.upperPrice && b.close >= z.lowerPrice) : (b.high >= z.lowerPrice && b.close <= z.upperPrice))
            flip[(int)z.isGap] = z.isUp ? 1 : -1;
      }
      int ce = 0;
      SFVGSnapshot fs = fv.GetSnapshot();
      for(int k = 0; k < fs.activeGapsCount && ce == 0; k++)
      {
         SFairValueGap x = fs.activeGaps[k];
         bool up = (x.direction == FVG_BULLISH);
         if(x.fillPercentage < 50.0 && (up ? (b.low <= x.midPrice && b.close >= x.lowerPrice) : (b.high >= x.midPrice && b.close <= x.upperPrice))) ce = up ? 1 : -1;
      }
      SICTModelSnapshot before, s;
      before.Reset(); s.Reset();
      day.Fill(before);
      st.ProcessClosedBar(b, tf); st.UpdateSnapshot(c.timestamp); c.structure = st.GetSnapshot();
      ob.ProcessOrderBlocks(c); fv.ProcessFVGs(c);
      zones.ApplyCandle(b); zones.AddNew(ob.GetSnapshot(), fv.GetSnapshot(), 0);
      day.ApplyCandle(b, minutes * 60, 0.01);
      day.Fill(s);
      int judas  = (s.day.judasTime == b.time) ? s.day.judasDirection : 0;
      int expand = (s.day.expansionTime == b.time) ? s.day.judasDirection : 0;
      int soup   = (s.turtleSoup.time == b.time) ? s.turtleSoup.direction : 0;
      bool isBulletHeld = (s.silverBullet.direction > 0) ? b.close >= s.silverBullet.lowerPrice : b.close <= s.silverBullet.upperPrice;
      int bullet = (s.silverBullet.touchTime == b.time && isBulletHeld) ? s.silverBullet.direction : 0;
      FileWriteString(o, StringFormat("%I64d,%.3f,%.3f,%.3f,%.3f,%I64d,%d,%d,%d,%d,%d,%d,%d,%.4f,%.4f,%.4f\r\n", (long)b.time, b.open, b.high, b.low, b.close, b.tick_volume,
                      flip[0], flip[1], ce, judas, expand, soup, bullet, profile.pointOfControl, profile.valueLow, profile.valueHigh));
   }
   FileClose(o);
}

void OnStart()
{
   MqlRates r[];
   int f = FileOpen("gold6s.bin", FILE_READ | FILE_BIN);
   FileReadArray(f, r);
   FileClose(f);
   uint started = GetTickCount();
   SBarData m5[];
   int m5Count = Build(r, 5, m5);
   if(FileIsExist("only5.txt")) Run(5, PERIOD_M5, r, m5, m5Count);
   else                         Run(15, PERIOD_M15, r, m5, m5Count);
   f = FileOpen("ModelEvents.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   FileWriteString(f, StringFormat("m1 %d ms %d DONE\r\n", ArraySize(r), GetTickCount() - started));
   FileClose(f);
}
