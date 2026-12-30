#include "../../Include/SENTINEL/Tests/PipelineValidationTest.mqh"
#include "../../Include/SENTINEL/Engines/Session/SessionEngine.mqh"
input int TF=5;
void Run(int m,ENUM_TIMEFRAMES tf,MqlRates &r[]){ int N=ArraySize(r),sec=m*60; static SMarketContext c; c.Reset();
  SBarData q[]; ArrayResize(q,N/m+200000); int n=0; for(int i=0;i<N;i++){ datetime t=(datetime)(r[i].time/sec*sec); if(n==0||q[n-1].time!=t){ ZeroMemory(q[n]); q[n].time=t; q[n].open=r[i].open; q[n].high=r[i].high; q[n].low=r[i].low; n++; } q[n-1].high=MathMax(q[n-1].high,r[i].high); q[n-1].low=MathMin(q[n-1].low,r[i].low); q[n-1].close=r[i].close; q[n-1].tick_volume+=r[i].tick_volume; }
  CStructureEngine st; st.SetSwingLength(5); CLiquidityEngine lq; CFVGEngine fv; COrderBlockEngine ob; CSessionEngine se; CVolumeEngine vo; COrderFlowEngine of; CFeatureEngine fe; CDecisionEngine de; datetime bornCreated[],bornBreak[]; int bornKind[];
  int o=FileOpen(StringFormat("ev%d.csv",m),FILE_WRITE|FILE_TXT|FILE_ANSI); int found=0;
  for(int i=0;i<n;i++){ SBarData b=q[i]; c.marketData.timeframe=tf; c.marketData.point=0.01; c.marketData.previousCandle=b; c.marketData.currentCandle=b; c.marketData.time=b.time+sec; c.marketData.bid=b.close; c.marketData.ask=b.close+0.15; c.timestamp=c.marketData.time;
    int ot=0; long otBreak=0; int otKind=0; SOrderBlockSnapshot os=ob.GetSnapshot(); for(int k=0;k<os.activeBlocksCount&&ot==0;k++){ SOrderBlock x=os.activeBlocks[k]; if(x.retestCount>0) continue; bool up=x.direction==ORDERBLOCK_BULLISH; if(up? (b.low<=x.upperPrice&&b.close>=x.lowerPrice):(b.high>=x.lowerPrice&&b.close<=x.upperPrice)){ ot=up?1:-1; for(int z=ArraySize(bornCreated)-1;z>=0;z--) if(bornCreated[z]==x.creationTime){ otBreak=(long)bornBreak[z]; otKind=bornKind[z]; break; } } }
    int ft=0; SFVGSnapshot fs=fv.GetSnapshot(); for(int k=0;k<fs.activeGapsCount&&ft==0;k++){ SFairValueGap x=fs.activeGaps[k]; if(x.touchCount>0) continue; bool up=x.direction==FVG_BULLISH; if(up? (b.low<=x.upperPrice&&b.close>=x.lowerPrice):(b.high>=x.lowerPrice&&b.close<=x.upperPrice)) ft=up?1:-1; }
    st.ProcessClosedBar(b,tf); st.UpdateSnapshot(c.timestamp); c.structure=st.GetSnapshot(); lq.ProcessLiquidity(c.marketData,c.structure); c.liquidity=lq.GetSnapshot(); se.ProcessSession(c); c.session=se.GetSnapshot(); vo.ProcessVolume(c); c.volume=vo.GetSnapshot(); of.ProcessOrderFlow(c); c.orderFlow=of.GetSnapshot(); fe.ProcessFeatures(c); de.ProcessDecision(fe.GetSnapshot()); ob.ProcessOrderBlocks(c); fv.ProcessFVGs(c);
    int br=0; ENUM_BREAK_TYPE bt=c.structure.lastBreakType; if(bt==BREAK_BOS_BULLISH) br=1; if(bt==BREAK_BOS_BEARISH) br=-1; if(bt==BREAK_CHOCH_BULLISH) br=2; if(bt==BREAK_CHOCH_BEARISH) br=-2;
    int d=ob.Statistics().TotalDetected(); if(d>found){ found=d; int z=ArraySize(bornCreated); ArrayResize(bornCreated,z+1,20000); ArrayResize(bornBreak,z+1,20000); ArrayResize(bornKind,z+1,20000); bornCreated[z]=ob.GetSnapshot().activeBlocks[0].creationTime; bornBreak[z]=b.time; bornKind[z]=br; }
    int sw=0; if(c.liquidity.latestSweep.sweepType!=SWEEP_NONE&&c.liquidity.latestSweep.sweepTime==b.time) sw=(c.liquidity.latestSweep.sweepType==SWEEP_BULLISH)?1:-1;
    int tr=(c.structure.externalTrend==TREND_BULLISH)?1:((c.structure.externalTrend==TREND_BEARISH)?-1:0);
    int rec=(int)de.GetSnapshot().recommendation; bool fav=(rec==(int)RECOMMEND_FAVORABLE||rec==(int)RECOMMEND_HIGH_CONFLUENCE);
    FileWriteString(o,StringFormat("%I64d,%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%.0f,%d,%d,%d,%I64d,%d,%d\r\n",(long)b.time,b.open,b.high,b.low,b.close,br,sw,tr,c.structure.trendStrength,(int)c.session.currentSession,(int)fav,ot,otBreak,otKind,ft)); }
  FileClose(o); }
void OnStart(){ MqlRates r[]; int f=FileOpen("gold6s.bin",FILE_READ|FILE_BIN); FileReadArray(f,r); FileClose(f); uint t0=GetTickCount(); string w=StringFormat("m1 %d sess ny %d ov %d; ",ArraySize(r),(int)SESSION_MKT_NEWYORK,(int)SESSION_MKT_OVERLAP_LDN_NY);
  if(FileIsExist("only5.txt")) Run(5,PERIOD_M5,r); else { Run(15,PERIOD_M15,r); Run(60,PERIOD_H1,r); }
  f=FileOpen("DirEvents.txt",FILE_WRITE|FILE_TXT|FILE_ANSI); FileWriteString(f,w+StringFormat("ms %d DONE\r\n",GetTickCount()-t0)); FileClose(f); }
