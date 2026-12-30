import numpy as np,datetime
dt=np.dtype([("t","<i8"),("o","<f8"),("h","<f8"),("l","<f8"),("c","<f8"),("v","<i8"),("s","<i4"),("r","<i8")])
b=open("C:/Users/nagar/AppData/Roaming/MetaQuotes/Terminal/056E42FAFD7E87C95919E1A6431CD090/bases/VantageMarkets-Demo/history/XAUUSD/2026.hcc","rb").read()
# records can start at any byte: test every offset
T0=int(datetime.datetime(2026,1,1,tzinfo=datetime.timezone.utc).timestamp()); T1=T0+366*86400
out=[]
for off in range(60):
    a=np.frombuffer(b[off:off+(len(b)-off)//60*60],dt)
    with np.errstate(all="ignore"):
        k=(a["t"]>=T0)&(a["t"]<T1)&(a["t"]%60==0)&(a["o"]>1000)&(a["h"]<9000)&(a["l"]>1000)&(a["h"]>=np.maximum(a["o"],a["c"]))&(a["l"]<=np.minimum(a["o"],a["c"]))&(a["v"]>0)&(a["v"]<10**6)&(a["s"]>=0)&(a["s"]<10**5)
    if k.any(): out.append(a[k])
a=np.concatenate(out); a=a[np.argsort(a["t"],kind="stable")]; dup=len(a)-len(np.unique(a["t"])); a=a[np.r_[True,np.diff(a["t"])>0]]
D=a["t"]//86400; f=lambda t:datetime.datetime.utcfromtimestamp(int(t))
print("bars",len(a),"duplicates",dup,f(a["t"][0]),f(a["t"][-1])); u,c=np.unique(D,return_counts=True)
print([(f(x*86400).strftime("%a %d%b"),int(n)) for x,n in zip(u[-22:],c[-22:])])
old=np.fromfile("m1.bin",dt); com,i,j=np.intersect1d(a["t"],old["t"],return_indices=True); print("overlap with 3-month file",len(com),"close equal %.4f volume equal %.4f"%((a["c"][i]==old["c"][j]).mean(),(a["v"][i]==old["v"][j]).mean()),f(com[0]),f(com[-1]))
a.tofile("fresh.bin")
