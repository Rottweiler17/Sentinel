import numpy as np, datetime as d
from collections import Counter
T=np.dtype([("t","<i8"),("o","<f8"),("h","<f8"),("l","<f8"),("c","<f8"),("v","<i8"),("s","<i4"),("r","<i8")])
b=np.fromfile("m1.bin",T); g=np.where((np.diff(b["t"])>1800)&(np.diff(b["t"])<14400))[0]
C={}
for k in g: C.setdefault(str(d.datetime.utcfromtimestamp(int(b["t"][k])).date()),[]).append(d.datetime.utcfromtimestamp(int(b["t"][k+1])).strftime("%H:%M"))
last=None
for k,v in C.items():
    if v!=last: print("3-month file reopens",k,v); last=v
a=np.fromfile("gold6.bin",T)
def nth(y,m,n):
    x=d.datetime(y,m,1,tzinfo=d.timezone.utc); return x+d.timedelta(days=(6-x.weekday())%7+7*(n-1))
off=np.full(len(a),7200,"i8")
for y in range(2021,2027):
    s=int((nth(y,3,2)+d.timedelta(hours=7)).timestamp()); e=int((nth(y,11,1)+d.timedelta(hours=6)).timestamp()); off[(a["t"]>=s)&(a["t"]<e)]=10800
a["t"]+=off; assert (np.diff(a["t"])>0).all()
g=np.where((np.diff(a["t"])>1800))[0]+1; print("converted file reopen hours",Counter((a["t"][g]//3600%24).tolist()).most_common(8))
a.tofile("gold6s.bin"); print(len(a))
