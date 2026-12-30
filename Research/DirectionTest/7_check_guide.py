import numpy as np,sys
W=np.lib.stride_tricks.sliding_window_view
for m in (5,15,60):
    E=np.loadtxt(("mt5a" if m==5 else "mt5b")+"/MQL5/Files/act%d.csv"%m,delimiter=","); t=E[:,0].astype("i8"); h,l,v=E[:,2],E[:,3],E[:,5]; st,tr=E[:,6],E[:,7].astype(int); lev=E[:,14].astype(int); N=len(t)
    # independent score, from the written rules
    H=((t+m*60)//3600)%24; ses=np.select([(H>=15)&(H<18),(H>=18)&(H<23),(H>=10)&(H<15),(H>=2)&(H<10),(H==23)],[100,55,50,40,25],30)
    av=np.full(N,np.nan); av[20:]=W(v,20)[:N-20].mean(1); rv=v/av; vs=np.clip(rv*50,0,100)
    of=E[:,12]; ov=(st+vs+of+ses)/4; sd=np.std(np.c_[st,vs,of,ses],axis=1)
    g=np.arange(N)>=20; L=np.where(ov>=50,3,np.where(ov<30,1,2))
    print("M%d"%m,"n",N,"differences: session",(ses!=E[:,13])[g].sum(),"volume",(abs(vs-E[:,11])>.006)[g].sum(),"score",(abs(ov-E[:,9])>.006)[g].sum(),"level",(L!=lev)[g].sum())
    k=60//m if m<60 else 4; hi=np.full(N,np.nan);lo=hi.copy(); hi[:-k]=W(h,k)[1:].max(1); lo[:-k]=W(l,k)[1:].min(1); q=14400//m; D=np.convolve(h-l,np.ones(q)/q)[:N]; rel=(hi-lo)/D; rel/=np.nanmean(rel[q:]); y=t.astype("datetime64[s]").astype("datetime64[Y]").astype(int)+1970
    ok=(np.arange(N)>q)&~np.isnan(rel); print("  share quiet/normal/active",[round(100*(lev[ok]==a).mean(),1) for a in (1,2,3)])
    for Y in (2021,2022,2023,2024,2025,2026,0):
        z=ok&((y==Y)|(Y==0)); r=[rel[z&(lev==a)].mean() for a in (1,2,3)]
        adj=[np.average([rel[z&(lev==a)&(H==x)].mean()/rel[z&(H==x)].mean() for x in range(24) if (z&(lev==a)&(H==x)).sum()>=20],weights=[(z&(lev==a)&(H==x)).sum() for x in range(24) if (z&(lev==a)&(H==x)).sum()>=20]) for a in (1,2,3)]
        print("  ",Y or "all ","range quiet %.2f normal %.2f active %.2f"%tuple(r),"| same hour of day %.2f %.2f %.2f"%tuple(adj),"" if r[0]<r[1]<r[2] else "ORDER BROKEN","" if adj[0]<adj[1]<adj[2] else "ADJ ORDER BROKEN")
