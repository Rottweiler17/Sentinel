# Dealing range written again from the rules, compared with the engine on every candle
import sys
R=[l.strip().split(",") for l in open(sys.argv[1])]; N=len(R); T=[int(r[0]) for r in R]; h,l,c=[[float(r[k]) for r in R] for k in (2,3,4)]
cur=None; bad=0; first=None; act=up=0; ote=0; ended=0; pos=[]; life=[]
for i in range(N):
    b=int(R[i][5])
    if b:
        px=float(R[i][6]); w=max(j for j in range(i) if abs((h if b>0 else l)[j]-px)<.004)
        seg=range(w+1,i+1); x=min(l[j] for j in seg) if b>0 else max(h[j] for j in seg); s=max(j for j in seg if (l if b>0 else h)[j]==x)
        e=max(h[s:i+1]) if b>0 else min(l[s:i+1]); et=T[s+(h if b>0 else l)[s:i+1].index(e)]; cur=[b,x,e,T[s],et,T[i]]; life.append(i)
    elif cur:
        b,x,e=cur[:3]
        if (c[i]-x)*b<0: cur=None; ended+=1
        elif b>0 and h[i]>e: cur[2],cur[4]=h[i],T[i]
        elif b<0 and l[i]<e: cur[2],cur[4]=l[i],T[i]
    g=list(map(float,R[i][7:16]))
    if cur is None: ok=g[0]==0
    else:
        b,x,e,ts,te,tb=cur; lo,hi=min(x,e),max(x,e); m=(lo+hi)/2; p=[e-b*k*(hi-lo) for k in (.618,.79)]
        ok=[g[0],g[3],g[4],g[5]]==[b,ts,te,tb] and all(abs(u-v)<.0051 for u,v in zip((g[1],g[2]),(lo,hi))) and all(abs(u-v)<1e-3 for u,v in zip(g[6:9],(m,min(p),max(p))))
        act+=1; up+=b>0; ote+=min(p)<=c[i]<=max(p); pos.append(c[i]>m)
    if not ok: bad+=1; first=first or (i,cur,g)
print("candles",N,"breaks",len(life),"disagreements",bad,first)
print("range active %.1f%% | up %.1f%% | close in premium %.1f%% | close in OTE %.1f%% | ended by a close through the start %d"%(100*act/N,100*up/act,100*sum(pos)/act,100*ote/act,ended))
