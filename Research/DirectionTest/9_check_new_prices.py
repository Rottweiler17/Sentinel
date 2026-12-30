import numpy as np,datetime
W=np.lib.stride_tricks.sliding_window_view; ts=lambda *x:datetime.datetime(2026,*x,tzinfo=datetime.timezone.utc).timestamp(); rng=np.random.default_rng(1)
for m,d in ((5,"mt5a"),(15,"mt5b"),(60,"mt5b")):
    E=np.loadtxt("%s/MQL5/Files/act%d.csv"%(d,m),delimiter=","); t=E[:,0]; h,l=E[:,2],E[:,3]; lev=E[:,14].astype(int); N=len(t); H=((t+m*60)//3600%24).astype(int)
    k=60//m if m<60 else 4; f=np.full(N,np.nan); f[:-k]=W(h,k)[1:].max(1)-W(l,k)[1:].min(1); q=14400//m; rel=f/np.convolve(h-l,np.ones(q)/q)[:N]; rel[:q]=np.nan
    ok=~np.isnan(rel)&(t>=ts(12,14)); rel=rel/rel[ok].mean(); day=(t//86400).astype(int); days=np.unique(day[ok])
    n=[int((ok&(lev==a)).sum()) for a in (1,2,3)]; r=[rel[ok&(lev==a)].mean() for a in (1,2,3)]
    B=[]
    for _ in range(4000):
        w=np.bincount(np.searchsorted(days,rng.choice(days,len(days))),minlength=len(days)); ww=np.zeros(N); ww[ok]=w[np.searchsorted(days,day[ok])]
        s=[(ww[lev==a]*np.nan_to_num(rel[lev==a])).sum()/max(ww[lev==a].sum(),1e-9) for a in (1,2,3)]; B.append((s[2]/s[1],s[0]/s[1]))
    B=np.array(B); hh=[x for x in range(24) if (ok&(H==x)&(lev==3)).sum()>=5 and (ok&(H==x)&(lev!=3)).sum()>=5]; wt=[(ok&(H==x)&(lev==3)).sum() for x in hh]
    adj=np.average([rel[ok&(H==x)&(lev==3)].mean()/rel[ok&(H==x)&(lev!=3)].mean() for x in hh],weights=wt) if hh else np.nan
    print("M%d days %d candles Q/N/A %s range %.2f %.2f %.2f"%(m,len(days),n,*r),"PASS" if r[0]<r[1]<r[2] else "FAIL","| active/normal 95%% %.2f-%.2f quiet/normal %.2f-%.2f | active vs same hour %.2f"%(*np.percentile(B[:,0],[2.5,97.5]),*np.percentile(B[:,1],[2.5,97.5]),adj))
    print("  days ACTIVE beat other candles:",sum(rel[ok&(day==x)&(lev==3)].mean()>rel[ok&(day==x)&(lev!=3)].mean() for x in days if (ok&(day==x)&(lev==3)).any() and (ok&(day==x)&(lev!=3)).any()),"of",sum(bool((ok&(day==x)&(lev==3)).any()) for x in days))
