#include "../../Include/SENTINEL/Tests/PipelineValidationTest.mqh"
#include "../../Include/SENTINEL/Engines/Session/SessionEngine.mqh"
input int TF=5;
void Run(int m,ENUM_TIMEFRAMES tf,MqlRates &r[]){ int N=ArraySize(r),sec=m*60; static SMarketContext c; c.Reset();
  SBarData q[]; ArrayResize(q,N/m+200000); int n=0; for(int i=0;i<N;i++){ datetime t=(datetime)(r[i].time/sec*sec); if(n==0||q[n-1].time!=t){ ZeroMemory(q[n]); q[n].time=t; q[n].open=r[i].open; q[n].high=r[i].high; q[n].low=r[i].low; n++; } q[n-1].high=MathMax(q[n-1].high,r[i].high); q[n-1].low=MathMin(q[n-1].low,r[i].low); q[n-1].close=r[i].close; q[n-1].tick_volume+=r[i].tick_volume; }
  CStructureEngine st; st.SetSwingLength(5); CSessionEngine se; CActivityGuide *g=new CActivityGuide(); g.Initialize();
  int o=FileOpen(StringFormat("act%d.csv",m),FILE_WRITE|FILE_TXT|FILE_ANSI);
  for(int i=0;i<n;i++){ SBarData b=q[i]; c.marketData.timeframe=tf; c.marketData.point=0.01; c.marketData.previousCandle=b; c.marketData.currentCandle=b; c.marketData.time=b.time+sec; c.marketData.bid=b.close; c.marketData.ask=b.close+0.15; c.timestamp=c.marketData.time;
    st.ProcessClosedBar(b,tf); st.UpdateSnapshot(c.timestamp); c.structure=st.GetSnapshot(); se.ProcessSession(c); c.session=se.GetSnapshot(); for(int k=0;k<2;k++) g.Update(c);
    SActivityReading r=g.GetReading(); FileWriteString(o,StringFormat("%I64d,%.3f,%.3f,%.3f,%.3f,%d,%.0f,%d,%d,%.4f,%.2f,%.2f,%.2f,%.2f,%d\r\n",(long)b.time,b.open,b.high,b.low,b.close,(int)b.tick_volume,c.structure.trendStrength,(int)c.structure.externalTrend,(int)c.session.currentSession,r.score,r.trendScore,r.volumeScore,r.orderFlowScore,r.sessionScore,(int)r.level)); }
  delete g;
  FileClose(o); }
void OnStart(){ MqlRates r[]; int f=FileOpen("gold6s.bin",FILE_READ|FILE_BIN); FileReadArray(f,r); FileClose(f); uint t0=GetTickCount(); string w=StringFormat("m1 %d sess ny %d ov %d; ",ArraySize(r),(int)SESSION_MKT_NEWYORK,(int)SESSION_MKT_OVERLAP_LDN_NY);
  if(FileIsExist("only5.txt")) Run(5,PERIOD_M5,r); else { Run(15,PERIOD_M15,r); Run(60,PERIOD_H1,r); }
  f=FileOpen("ActEvents.txt",FILE_WRITE|FILE_TXT|FILE_ANSI); FileWriteString(f,w+StringFormat("ms %d DONE\r\n",GetTickCount()-t0)); FileClose(f); }
