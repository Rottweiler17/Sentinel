# New ideas test. Rules: docs/NEW_IDEAS_TEST.md. Simulator and random comparison come from 4_test.py. Input: nm5.csv or nm15.csv from 15_model_events.mq5.
# Use: python 16_model_test.py 5|15 [check]
import sys,os
mode=sys.argv[2] if len(sys.argv)>2 else ""
src=open(os.environ.get("BASE","4_test.py")).read().replace("ev%d.csv","nm%d.csv"); a=src.index("# ---- setups"); b=src.index("dt=t.astype("); e=src.index('if len(sys.argv)>2')
exec(src[:a]+src[b:e])
flip,inv,ce,jud,po3,soup,bul=[E[:,k].astype(int) for k in range(6,13)]; vol=E[:,5]; poc,val,vah=E[:,13:16].T
day=t//86400; first=np.r_[True,day[1:]!=day[:-1]]; D0=np.where(first)[0]; di=np.cumsum(first)-1
dh=np.maximum.reduceat(h,D0); dl=np.minimum.reduceat(l,D0); dopen=o[D0][di]; pc=np.r_[0,c[:-1]]
gap=np.zeros(N,int); pa=np.r_[1e9,A[:-1]]; q=first&(np.arange(N)>20)&(abs(o-pc)>=.5*pa); gap[q]=np.sign(pc-o)[q]
def once(cond,s): # first True per day
    r=np.zeros(N,int); i=np.where(cond)[0]; u=np.unique(di[i],return_index=True)[1]; r[i[u]]=s[i[u]]; return r
ready=di>0; out=np.where(dopen>vah,-1,np.where(dopen<val,1,0)); vaR=once(ready&(out!=0)&(c<vah)&(c>val),out)
reach=ready&(l<=poc)&(h>=poc); f=once(reach,np.where((o>poc)&(c>poc),1,np.where((o<poc)&(c<poc),-1,2))); pocR=np.where(f==2,0,f)
H20=np.full(len(D0),np.inf); L20=np.full(len(D0),-np.inf)
for k in range(20,len(D0)): H20[k]=dh[k-20:k].max(); L20[k]=dl[k-20:k].min()
dn=once((h>H20[di])&(c<H20[di]),-np.ones(N,int)); up=once((l<L20[di])&(c>L20[di]),np.ones(N,int)); ipda=np.where((dn!=0)&(up!=0),0,dn+up)
S=[("Breaker",flip),("Inverse gap",inv),("Middle of gap (CE)",ce),("Judas swing",jud),("Power of 3",po3),("Turtle Soup",soup),("Silver Bullet",bul),("Opening gap",gap),("Value area return",vaR),("Point of control",pocR),("20-day range",ipda)]
if mode=="check":
    # The time-of-day signals and the profile again, straight from the written rules
    bad=dict(judas=0,po3=0,soup=0,bullet=0,inverse=0,profile=0)
    for k in range(1,len(D0)):
        s=D0[k]; z=D0[k+1] if k+1<len(D0) else N; hr_=(t[s:z]%86400)//3600; as_=np.where((hr_>=2)&(hr_<10))[0]+s; wj=np.zeros(z-s,int); wp=np.zeros(z-s,int)
        if len(as_):
            ah,al=h[as_].max(),l[as_].min(); ph=pl=False; J=None
            for i in range(as_[-1]+1,z):
                hh=hr_[i-s]
                if J is None:
                    if hh>=15: break
                    ph|=h[i]>ah; pl|=l[i]<al
                    if ph and pl: break
                    if (ph or pl) and al<=c[i]<=ah: J=-1 if ph else 1; wj[i-s]=J
                elif hh<23 and (c[i]>ah if J==1 else c[i]<al): wp[i-s]=J; break
        bad["judas"]+=(wj!=jud[s:z]).sum(); bad["po3"]+=(wp!=po3[s:z]).sum()
        wb=np.zeros(z-s,int)
        for w in (10,17,21):
            g=None
            for i in np.where(hr_==w)[0]+s:
                if g is None:
                    if i>=2 and t[i]-t[i-2]==2*sec:
                        if l[i]-h[i-2]>.0999: g=(1,h[i-2],l[i])
                        elif l[i-2]-h[i]>.0999: g=(-1,h[i],l[i-2])
                elif (l[i]<=g[2] if g[0]==1 else h[i]>=g[1]):
                    if (c[i]>=g[1] if g[0]==1 else c[i]<=g[2]): wb[i-s]=g[0]
                    break
        bad["bullet"]+=(wb!=bul[s:z]).sum()
    for i in range(20,N):
        w=h[i-20:i]; v=l[i-20:i]; a_=20-1-np.argmax(w[::-1]); b_=20-1-np.argmin(v[::-1]); d1=20-a_>=4 and h[i]>w.max() and c[i]<w.max(); u1=20-b_>=4 and l[i]<v.min() and c[i]>v.min()
        bad["soup"]+=(int(u1)-int(d1) if d1!=u1 else 0)!=soup[i]
    # inverse gaps: births from the three-candle rule, newest first
    Z=[]
    for i in range(N):
        w=0
        for z_ in reversed(Z):
            if z_[3] and not z_[5] and w==0 and ((l[i]<=z_[2] and c[i]>=z_[1]) if z_[0]==1 else (h[i]>=z_[1] and c[i]<=z_[2])): w=z_[0]
        bad["inverse"]+=w!=inv[i]; K=[]
        for z_ in Z:
            z_[4]+=1
            if (c[i]<z_[1] if z_[0]==1 else c[i]>z_[2]):
                if z_[3]: continue
                z_[3]=1; z_[0]=-z_[0]; z_[4]=0; K.append(z_); continue
            if z_[4]>=500: continue
            if z_[3] and (l[i]<=z_[2] if z_[0]==1 else h[i]>=z_[1]): z_[5]=1
            K.append(z_)
        Z=K
        if i>=2 and t[i]-t[i-2]==2*sec:
            if l[i]-h[i-2]>.0999: Z.append([1,h[i-2],l[i],0,0,0])
            elif l[i-2]-h[i]>.0999: Z.append([-1,h[i],l[i-2],0,0,0])
        if i>60000: break
    M5=np.loadtxt("nm5.csv",delimiter=",",usecols=(0,2,3,5),max_rows=150000) if m!=5 else E[:150000][:,[0,2,3,5]]; md=(M5[:,0]//86400).astype(int); cnt=0
    for k in range(1,len(D0)):
        X=M5[md==day[D0[k-1]]]
        if not len(X) or day[D0[k]]>=md[-1]: continue
        lo_,hi_=X[:,2].min(),X[:,1].max(); edge=np.linspace(lo_,hi_,101); V=np.zeros(100)
        for _,hh,ll,vv in X:
            if hh>ll: V+=vv*np.clip(np.minimum(hh,edge[1:])-np.maximum(ll,edge[:-1]),0,None)/(hh-ll)
            else: V[min(99,int((hh-lo_)/(edge[1]-edge[0])))]+=vv
        p_=int(V.argmax()); lo2=hi2=p_; s_=V[p_]
        while s_<.7*X[:,3].sum() and (lo2>0 or hi2<99):
            ab=V[hi2+1] if hi2<99 else -1; be=V[lo2-1] if lo2>0 else -1
            if ab>=be: hi2+=1; s_+=ab
            else: lo2-=1; s_+=be
        cnt+=1; j=D0[k]; bad["profile"]+=max(abs((edge[p_]+edge[p_+1])/2-poc[j]),abs(edge[lo2]-val[j]),abs(edge[hi2+1]-vah[j]))>.001
    print("M%d recalculated on %d candles (inverse gaps %d, profiles %d days), different:"%(m,N,min(N,60001),cnt),{k:int(v) for k,v in bad.items()})
    fut=np.zeros(N,int); fut[:-12]=np.sign(c[12:]-c[:-12]); fut[np.arange(N)%25!=0]=0; r=stat(trades(fut,ex)); print("  cheating setup net",r["net"],"p",r["p"])
else:
    for k,(nm,g) in enumerate(S,1):
        T_=trades(g,ex)
        if len(T_)<10: print("M%d %2d %s only %d trades"%(m,k,nm,len(T_))); continue
        r=stat(T_); print("| M%d | %d %s | %s | %.1f%% | %+.3f | %+.3f | %+.3f | %.4f |%s"%(m,k,nm,format(r["n"],","),r["win"],r["gross"],r["net"],r["rand"],r["p"]," PASS" if r["n"]>=100 and r["net"]>0 and r["p"]<.05 else ""),flush=True)
