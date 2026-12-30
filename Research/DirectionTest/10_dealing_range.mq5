#include "../../Include/SENTINEL/Tests/PipelineValidationTest.mqh"
string G(CDealingRangeEngine &e){ SDealingRange r=e.GetRange(); if(!r.isActive) return "0,0,0,0,0,0,0,0,0"; return StringFormat("%d,%.2f,%.2f,%I64d,%I64d,%I64d,%.4f,%.4f,%.4f",(r.direction==TREND_BULLISH?1:-1),r.low,r.high,(long)r.startTime,(long)r.extremeTime,(long)r.breakTime,r.Equilibrium(),r.OTELower(),r.OTEUpper()); }
void OnStart(){ string S="XAUUSD_REAL"; MqlRates r[]; int f=FileOpen("m1.bin",FILE_READ|FILE_BIN); FileReadArray(f,r); FileClose(f); int N=ArraySize(r);
  CustomSymbolCreate(S,"Custom"); CustomSymbolSetInteger(S,SYMBOL_DIGITS,2); CustomSymbolSetDouble(S,SYMBOL_POINT,0.01); CustomSymbolSetDouble(S,SYMBOL_TRADE_TICK_SIZE,0.01); SymbolSelect(S,true); CustomRatesUpdate(S,r);
  int z=0; while(iTime(S,PERIOD_M5,0)!=(datetime)(r[N-1].time/300*300) && z++<200) Sleep(20);
  MqlRates q[]; ArraySetAsSeries(q,false); int n=CopyRates(S,PERIOD_M5,0,100000,q);
  CStructureEngine st; st.SetSwingLength(5); CDealingRangeEngine dr; CDealingRangeEngine *rr=NULL; static SMarketContext c; c.Reset(); int rl=0,cmp=0,bad=0; ulong used=0,worst=0;
  int o=FileOpen("range.csv",FILE_WRITE|FILE_TXT|FILE_ANSI);
  for(int i=0;i<n-1;i++){ SBarData b; ZeroMemory(b); b.time=q[i].time;b.open=q[i].open;b.high=q[i].high;b.low=q[i].low;b.close=q[i].close;b.tick_volume=q[i].tick_volume;
    c.marketData.symbol=S; c.marketData.timeframe=PERIOD_M5; c.marketData.point=0.01; c.marketData.previousCandle=b; c.marketData.time=q[i+1].time; c.marketData.bid=q[i+1].open; c.marketData.ask=c.marketData.bid+0.15; c.timestamp=c.marketData.time;
    st.ProcessClosedBar(b,PERIOD_M5); st.UpdateSnapshot(c.timestamp); c.structure=st.GetSnapshot();
    ulong t0=GetMicrosecondCount(); for(int k=0;k<3;k++) dr.ProcessDealingRange(c); t0=GetMicrosecondCount()-t0; used+=t0; worst=MathMax(worst,t0);
    if(i>=2000&&i%700==0){ if(rr!=NULL) delete rr; rr=new CDealingRangeEngine(); rl++; }
    string g=G(dr); if(rr!=NULL){ rr.ProcessDealingRange(c); cmp++; if(G(rr)!=g) bad++; }
    int br=0; double sp=0; if(c.structure.latestBOS.time==b.time){ br=(c.structure.latestBOS.type==BREAK_BOS_BULLISH)?1:-1; sp=c.structure.latestBOS.brokenSwingPrice; } else if(c.structure.latestCHOCH.time==b.time){ br=(c.structure.latestCHOCH.type==BREAK_CHOCH_BULLISH)?1:-1; sp=c.structure.latestCHOCH.brokenSwingPrice; }
    FileWriteString(o,StringFormat("%I64d,%.2f,%.2f,%.2f,%.2f,%d,%.2f,%s\r\n",(long)b.time,b.open,b.high,b.low,b.close,br,sp,g)); }
  FileClose(o); if(rr!=NULL) delete rr; f=FileOpen("RangeReal.txt",FILE_WRITE|FILE_TXT|FILE_ANSI); FileWriteString(f,StringFormat("bars %d, avg us per candle %.0f worst %d; reloads %d compared %d different %d\r\nDONE\r\n",n-1,(double)used/(n-1),(int)worst,rl,cmp,bad)); FileClose(f); }
