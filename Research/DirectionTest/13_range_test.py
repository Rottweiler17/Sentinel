# Dealing range test. Rules: docs/DEALING_RANGE_TEST.md. Simulator and random comparison come from 4_test.py.
import sys,os,json
m0=sys.argv[1]; mode=sys.argv[2] if len(sys.argv)>2 else ""
src=open(os.environ.get("BASE","4_test.py")).read().replace("ev%d.csv","rg%d.csv"); a=src.index("# ---- setups"); b=src.index("dt=t.astype("); e=src.index('if len(sys.argv)>2')
exec(src[:a]+src[b:e])
rd=E[:,15].astype(int); lo_,hi_,bt=E[:,16],E[:,17],E[:,18].astype("i8"); mid=(lo_+hi_)/2
side=np.where(rd==0,0,np.where(c<mid,1,np.where(c>mid,-1,0)))  # 1 discount, -1 premium
pr=np.r_[0,rd[:-1]]; pl=np.r_[0,lo_[:-1]]; ph=np.r_[0,hi_[:-1]]; pb=np.r_[0,bt[:-1]]
near=np.where(pr>0,ph-.618*(ph-pl),pl+.618*(ph-pl)); far=np.where(pr>0,ph-.79*(ph-pl),pl+.79*(ph-pl))
reach=(pr!=0)&np.where(pr>0,(l<=near)&(c>=far),(h>=near)&(c<=far))
ote=np.zeros(N,int); used=0
for i in np.where(reach)[0]:
    if pb[i]!=used: used=pb[i]; ote[i]=pr[i]
zone=np.where((ot==pr)|(ft==pr),pr,0)*reach
S={1:ot*(ot==side),2:ft*(ft==side),3:ot*(ot==side)*(ot==rd),4:ft*(ft==side)*(ft==rd),5:ote,6:zone,11:ot*(ot==-side),12:ft*(ft==-side)}
nm={1:"OB right side",2:"FVG right side",3:"OB right+range",4:"FVG right+range",5:"OTE first reach",6:"OTE+OB/FVG",11:"(OB wrong side)",12:"(FVG wrong side)"}
def net(T): i,D=T[:,0],T[:,1]; return np.where(D>0,RL[i],RS[i])-COST/SD[i],t[i]//86400
if mode=="check":
    # signals again from the plain rules, one candle at a time
    bad=0; done=set()
    for i in range(1,N):
        s=0 if rd[i]==0 else (1 if 2*c[i]<lo_[i]+hi_[i] else (-1 if 2*c[i]>lo_[i]+hi_[i] else 0)); q=0
        if rd[i-1]:
            u=rd[i-1]; w=hi_[i-1]-lo_[i-1]
            q=(l[i]<=hi_[i-1]-.618*w and c[i]>=hi_[i-1]-.79*w) if u==1 else (h[i]>=lo_[i-1]+.618*w and c[i]<=lo_[i-1]+.79*w)
        o5=0
        if q and bt[i-1] not in done: done.add(bt[i-1]); o5=rd[i-1]
        want=[ot[i] if ot[i]==s else 0,ft[i] if ft[i]==s else 0,ot[i] if ot[i]==s==rd[i] else 0,ft[i] if ft[i]==s==rd[i] else 0,o5,rd[i-1] if q and rd[i-1] in (ot[i],ft[i]) else 0]
        bad+=want!=[S[k][i] for k in range(1,7)]
    print("M%d signals recalculated on %d candles, different: %d"%(m,N,bad))
    fut=np.zeros(N,int); fut[:-12]=np.sign(c[12:]-c[:-12]); fut=fut*(fut==side)*(np.arange(N)%25==0); r=stat(trades(fut,ex)); print("  cheating setup net",r["net"],"p",r["p"])
    ps=[stat(trades(np.where(rng.random(N)<.01,side,0),ex),500)["p"] for _ in range(40)]; print("  random entries on the right side, p<0.05:",sum(p<.05 for p in ps),"of 40, median",np.median(ps))
else:
    for k in (1,2,3,4,5,6,11,12):
        r=stat(trades(S[k],ex)); print("M%d %2d %-17s n %5d win %.1f gross %+.3f net %+.3f random %+.3f p %.4f CI %+.3f %+.3f %s"%(m,k,nm[k],r["n"],r["win"],r["gross"],r["net"],r["rand"],r["p"],r["lo"],r["hi"],"PASS" if k<7 and r["n"]>=100 and r["net"]>0 and r["p"]<.05 else ""))
    for x,w,z in ((1,11,"OB"),(2,12,"FVG")):
        A1,d1=net(trades(S[x],ex)); A2,d2=net(trades(S[w],ex)); U=np.unique(np.r_[d1,d2]); f=lambda A_,d_:(np.bincount(np.searchsorted(U,d_),A_,len(U)),np.bincount(np.searchsorted(U,d_),minlength=len(U)))
        s1,n1=f(A1,d1); s2,n2=f(A2,d2); B=[]
        for _ in range(10):
            W_=rng.integers(0,len(U),(1000,len(U))); B.append(s1[W_].sum(1)/n1[W_].sum(1)-s2[W_].sum(1)/n2[W_].sum(1))
        B=np.concatenate(B); dif=A1.mean()-A2.mean(); print("M%d %s right minus wrong %+.3f R, 95%% %+.3f to %+.3f, two-sided p %.4f"%(m,z,dif,*np.percentile(B,[2.5,97.5]),min(1,2*min((B<=0).mean(),(B>=0).mean()))))
