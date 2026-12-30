import sys,struct,datetime as d,collections
e=d.date(1970,1,1).toordinal(); day={}; prev=0; bad=collections.Counter(); yr=collections.Counter(); sp=collections.defaultdict(list); gaps=collections.Counter(); n=0; pc=None; jumps=[]
ref={}
for t,o,h,l,c,v,s,r in struct.iter_unpack("<q4dqiq",open("m1.bin","rb").read()): ref[t]=(o,h,l,c)
diff=[]; out=open("gold6.bin","wb"); buf=[]
f=open(sys.argv[1]); next(f)
for line in f:
    a=line.split("\t"); D=a[0]
    if D not in day: day[D]=(d.date(int(D[:4]),int(D[5:7]),int(D[8:10])).toordinal()-e)*86400
    H=a[1]; t=day[D]+int(H[:2])*3600+int(H[3:5])*60; O,Hh,L,C=map(float,a[2:6])
    if D<"2021.07": bad["before 2021-07"]+=1; continue
    if t<=prev: bad["time order"]+=1; continue
    if Hh<max(O,C) or L>min(O,C) or L<=0: bad["ohlc"]+=1; continue
    if prev:
        g=(t-prev)//60
        gaps["1" if g==1 else "2-5" if g<=5 else "6-90" if g<=90 else "90+"]+=1
    if pc and abs(O/pc-1)>.01: jumps.append((D,H,pc,O))
    pc=C; prev=t; yr[D[:4]]+=1; s=int(a[8]); sp[D[:4]].append(s)
    if t in ref: diff.append(abs(C-ref[t][3]))
    buf.append(struct.pack("<q4dqiq",t,O,Hh,L,C,int(a[6]),s,0)); n+=1
out.write(b"".join(buf)); out.close()
print(n,dict(yr),"rejected",dict(bad),"gaps",dict(gaps)); print("jumps>1%",len(jumps),jumps[:12])
for y in sp: q=sorted(sp[y]); print(y,"spread median/90/99",q[len(q)//2],q[len(q)*9//10],q[len(q)*99//100])
diff.sort(); print("overlap with 3-month file",len(diff),diff and (diff[len(diff)//2],diff[len(diff)*99//100],diff[-1]))
