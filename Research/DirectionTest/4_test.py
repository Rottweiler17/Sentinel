import numpy as np, sys, json, datetime as d
m=int(sys.argv[1]); sec=m*60; COST=.30; rng=np.random.default_rng(20261230)
T=np.dtype([("t","<i8"),("o","<f8"),("h","<f8"),("l","<f8"),("c","<f8"),("v","<i8"),("s","<i4"),("r","<i8")])
M=np.fromfile("gold6s.bin",T); mt,mo,mh,ml,mc=[M[k].copy() for k in "tohlc"]
E=np.loadtxt("ev%d.csv"%m,delimiter=","); t=E[:,0].astype("i8"); o,h,l,c=E[:,1:5].T; br,sw,tr,st,se,fav,ot=[E[:,k].astype(int) for k in range(5,12)]; ob=E[:,12].astype("i8"); ok=E[:,13].astype(int); ft=E[:,14].astype(int); N=len(t)
# M5 candles rebuilt here must equal the script's
fi=np.searchsorted(mt,t); assert (mt[fi]//sec*sec==t).all() and np.allclose(mo[fi],o,atol=.0006)
A=np.convolve(h-l,np.ones(20)/20)[:N]; H=48
elig=np.zeros(N,bool); elig[20:N-H-1]=(t[21:N-H]==t[20:N-H-1]+sec)
I=np.where(elig)[0]
def outcome(D):
    R=np.full(N,np.nan); X=np.zeros(N,"i8"); a=I.copy(); e=fi[a+1]; end=fi[a+H+1]; px=mo[e]; S=2*A[a]; stop=px-D*S; tgt=px+D*1.5*S; k=0
    while len(a):
        j=e+k; op,hi,lo=mo[j],mh[j],ml[j]
        hs=(lo<=stop) if D>0 else (hi>=stop); ht=(hi>=tgt) if D>0 else (lo<=tgt)
        fill=np.where((op-stop)*D<0,op,stop); lastb=(j+1>=end)
        r=np.where(hs,(fill-px)*D/S,np.where(ht,1.5,(mc[j]-px)*D/S)); done=hs|ht|lastb
        R[a[done]]=r[done]; X[a[done]]=j[done]; z=~done; a,e,end,px,S,stop,tgt=[q[z] for q in (a,e,end,px,S,stop,tgt)]; k+=1
    return R,X
RL,XL=outcome(1); RS,XS=outcome(-1); SD=2*A
# ---- setups
g=np.zeros((13,N),int); s1=np.sign(br)*(abs(br)==1); s2=np.sign(br)*(abs(br)==2)
g[1]=s1; g[2]=s2; g[3]=sw; g[4]=sw*(sw==tr); g[5]=ot; g[6]=ot*(ot==tr); g[7]=ft; g[8]=ft*(ft==tr)
last={1:-99,-1:-99}; ch={}
for i in range(N):
    if sw[i]: last[sw[i]]=i
    if s2[i] and i-last[s2[i]]<=12: g[9][i]=s2[i]; ch[t[i]]=i
    if ot[i] and abs(ok[i])==2 and ob[i] in ch and i-ch[ob[i]]<=48: g[10][i]=ot[i]
g[11]=s1*(st>=60)*np.isin(se,(3,5)); g[12][1:]=tr[1:]*((fav[1:]==1)&(fav[:-1]==0))
names=["","BOS","CHOCH","Sweep","Sweep+trend","OB touch","OB touch+trend","FVG touch","FVG touch+trend","Sweep>CHOCH","Sweep>CHOCH>OB","Strong BOS NY","Decision favourable"]
dt=t.astype("datetime64[s]"); mon=(dt.astype("datetime64[M]").astype(int)); hr=(t//3600%24); y=dt.astype("datetime64[Y]").astype(int)+1970
key=mon*24+hr; order=I[np.argsort(key[I],kind="stable")]; sk=key[order]
def trades(sig,mask):
    out=[];busy=-1
    for i in np.where((sig!=0)&elig&mask)[0]:
        e=fi[i+1]
        if e<=busy: continue
        D=sig[i]; out.append((i,D)); busy=XL[i] if D>0 else XS[i]
    return np.array(out,int).reshape(-1,2)
def stat(tr_,B=2000):
    i,D=tr_[:,0],tr_[:,1]; g0=np.where(D>0,RL[i],RS[i]); net=g0-COST/SD[i]
    lo=np.searchsorted(sk,key[i]); hi=np.searchsorted(sk,key[i],"right"); tot=np.zeros(B)
    for a in range(0,len(i),500):
        L,U,DD=lo[a:a+500],hi[a:a+500],D[a:a+500]; p=order[(L+(rng.random((B,len(L)))*(U-L)).astype("i8"))]
        tot+=(np.where(DD>0,RL[p],RS[p])-COST/SD[p]).sum(1)
    rm=tot/len(i); day=t[i]//86400; u,inv=np.unique(day,return_inverse=True); sm=np.bincount(inv,net); ct=np.bincount(inv); w=rng.integers(0,len(u),(1000,len(u))); bs=np.sort(sm[w].sum(1)/ct[w].sum(1))
    return dict(n=len(i),win=round(100*(net>0).mean(),1),gross=round(g0.mean(),3),c15=round((g0-.15/SD[i]).mean(),3),net=round(net.mean(),3),rand=round(rm.mean(),3),p=round((1+(rm>=net.mean()).sum())/(B+1),4),lo=round(bs[25],3),hi=round(bs[974],3),cost=round((COST/SD[i]).mean(),3))
ex=y<=2024
if len(sys.argv)>2 and sys.argv[2]=="check":
    fut=np.zeros(N,int); fut[:-12]=np.sign(c[12:]-c[:-12]); fut[np.arange(N)%25!=0]=0; print(m,"cheating setup",stat(trades(fut,ex)))
    ps=[]
    for _ in range(40):
        z=rng.integers(-1,2,N)*(rng.random(N)<min(.05,1500/ex.sum()*1.5)); ps.append(stat(trades(z,ex),500)["p"])
    print(m,"random setups p<0.05:",sum(p<.05 for p in ps),"of 40, median p",np.median(ps))
    # second simulator, plain loop straight from the written rules
    mis=0; worst=0; pick=rng.choice(I,2500,replace=False)
    for i in pick:
        for D,R,X in ((1,RL,XL),(-1,RS,XS)):
            i=int(i); av=sum(float(h[q])-float(l[q]) for q in range(i-19,i+1))/20; start=int(t[i])+sec; q=int(np.searchsorted(mt,start)); en=float(mo[q]); s=2*av; r=None; lim=int(t[i+48])+sec; n=q
            while r is None:
                if D==1: stp=en-s; tp=en+3*av; bad=ml[n]<=stp; good=mh[n]>=tp; f=min(stp,mo[n])
                else: stp=en+s; tp=en-3*av; bad=mh[n]>=stp; good=ml[n]<=tp; f=max(stp,mo[n])
                if bad: r=(f-en)*D/s
                elif good: r=1.5
                elif n+1>=len(mt) or mt[n+1]>=lim: r=(mc[n]-en)*D/s
                n+=1
            e=abs(r-R[i]); worst=max(worst,e); mis+=e>1e-6 or n-1!=X[i]
    print(m,"second simulator: 5000 trades, disagreements",mis,"largest",worst)
else:
    res=[dict(tf=m,k=k,name=names[k],**stat(trades(g[k],ex))) for k in range(1,13)]
    json.dump(res,open("explore%d.json"%m,"w"))
    print("TF",m,"candles",N,"avg cost share see 'cost' (in R)")
    for r in res: print(r["k"],r["name"].ljust(20),"n",r["n"],"win%",r["win"],"gross",r["gross"],"net15",r["c15"],"net30",r["net"],"random",r["rand"],"p",r["p"],"CI",r["lo"],r["hi"],"cost",r["cost"],"PASS" if r["n"]>=100 and r["net"]>0 and r["p"]<.05 else "")
