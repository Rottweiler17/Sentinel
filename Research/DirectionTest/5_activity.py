import numpy as np
E=np.loadtxt("ev5.csv",delimiter=","); t=E[:,0].astype("i8"); h,l=E[:,2],E[:,3]; se=E[:,9].astype(int); fav=E[:,10].astype(int); N=len(t)
y=t.astype("datetime64[s]").astype("datetime64[Y]").astype(int)+1970
nm={0:"outside",1:"Asian",2:"London",3:"NewYork",4:"Sydney",5:"overlap LDN/NY",6:"overlap Asia/LDN"}
hi=np.full(N,np.nan);lo=hi.copy(); W=np.lib.stride_tricks.sliding_window_view; hi[:-12]=W(h,12)[1:].max(1); lo[:-12]=W(l,12)[1:].min(1); R=hi-lo
D=np.convolve(h-l,np.ones(2880)/2880)[:N]; rel=R/D   # against the last ~10 days, so rising gold prices do not matter
ok=(y<=2024)&(np.arange(N)>2880)&~np.isnan(R)
r1=(h-l)/D
import re
src=open("build/Include/SENTINEL/Engines/Session/SessionTypes.mqh").read(); print(re.findall(r"SESSION_MKT_\w+[^,\n]*",src)[:9])
mx=max(r1[ok&(se==k)].mean() for k in set(se))
for k in sorted(set(se)):
    a=[100*r1[ok&(se==k)&(y==q)].mean()/max(r1[ok&(se==z)&(y==q)].mean() for z in set(se) if (ok&(se==z)&(y==q)).any()) for q in (2021,2022,2023,2024)]
    print(k,"n",(ok&(se==k)).sum(),"activity %.0f"%(100*r1[ok&(se==k)].mean()/mx),"by year",np.round(a))
print("favourable share %.1f%%"%(100*fav[ok].mean()))
for q in (2021,2022,2023,2024,0):
    z=ok&((y==q)|(q==0)); a,b=rel[z&(fav==1)].mean(),rel[z&(fav==0)].mean(); print(q or "all","next-hour range favourable/other %.2f"%(a/b), "same-hour-of-day adjusted %.2f"%np.mean([rel[z&(fav==1)&(t//3600%24==H)].mean()/rel[z&(fav==0)&(t//3600%24==H)].mean() for H in range(1,24) if (z&(fav==1)&(t//3600%24==H)).sum()>30]))
