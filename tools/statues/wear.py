import os,sys,time,pickle; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from cloth import *; from figs import *
def ix(b,*names): return [b.order.index(n) for n in b.order if any(n.startswith(q) for q in names)]
def loose(v,f,amount): return v+normals(v,f)*np.asarray(amount).reshape(-1,1)
def smooth01(a,lo,hi): t=np.clip((a-lo)/(hi-lo),0,1); return t*t*(3-2*t)
which=sys.argv[-1]; b,p=globals()[which]()
leg=ix(b,'upperleg','lowerleg','foot','toe','pelvis','root'); arm=ix(b,'upperarm','lowerarm','wrist','finger','metacarpal'); low=ix(b,'lowerarm','wrist','finger','metacarpal'); hand=ix(b,'wrist','finger','metacarpal')
waist=b.head['spine04'][1]+0.02; ankle=b.head['foot.L'][1]; neck=b.head['neck01'][1]; elb=b.head['lowerarm01.L']; sh=b.head['upperarm01.L']; wr=b.head['wrist.L']
def along(v,a,c):      # Lage entlang eines gespiegelten Arms, 0 bei a, 1 bei c
    q=v*np.array([1,1,1.]);q=q.copy();q[...,0]=np.abs(q[...,0]);d=c-a; return (q-a)@d/(d@d)
print('Taille',waist,'Hals',neck)
G={}
def EDGES(f): return {(min(a,b),max(a,b)) for p in f for a,b in zip(p,p[1:]+p[:1])}
def shirt(cut,lo,sub=2,calm=0,**o):
    """cut: Ärmelende als Anteil von Schulter->Ellbogen (bis 1) und weiter zum Handgelenk (bis 2)"""
    def t(v,w):
        if v[1]>neck+0.045 or v[1]<waist-0.06 and w[arm].sum()<0.3: return False
        if w[leg].sum()>0.75: return False
        if w[arm].sum()>0.5:
            a=along(v,sh,elb) if w[low].sum()<0.5 else 1+along(v,elb,wr)
            return a<cut
        return True
    v,f,W=pick(b,'helper-tights',t,sub)
    for _ in range(calm):      # Jacke liegt nicht hauteng an
        s=np.zeros_like(v);n=np.zeros(len(v))
        for i,j in EDGES(f): s[i]+=v[j];s[j]+=v[i];n[i]+=1;n[j]+=1
        k=(n>=4)&(W[:,arm].sum(1)<0.5); v[k]+=0.5*(s[k]/n[k,None]-v[k])
    A=W[:,arm].sum(1); a=np.where(W[:,low].sum(1)<0.5,along(v,sh,elb),1+along(v,elb,wr))
    v=loose(v,f,lo[0]*(1-A)+lo[1]*A)
    pin=np.maximum.reduce([smooth01(v[:,1],neck+0.0,neck+0.03)*(A<0.5),smooth01(-v[:,1],-(waist-0.015),-(waist-0.045))*(A<0.3),smooth01(a,cut-0.12,cut-0.04)*(A>0.5)])
    G['shirt']=(v,f,W,pin,o); 
def trousers(end,lo,sub=2,**o):
    def t(v,w): return v[1]<waist+0.0 and w[arm].sum()<0.2 and v[1]>end
    v,f,W=pick(b,'helper-tights',t,sub); q=smooth01(-v[:,1],-(waist-0.1),-(waist-0.45)); v=loose(v,f,lo[0]*(1-q)+lo[1]*q)
    pin=np.maximum(smooth01(v[:,1],waist-0.075,waist-0.045),smooth01(-v[:,1],-(end+0.06),-(end+0.03)))
    G['trousers']=(v,f,W,pin,o)
def skirt(flare,sub=2,**o):
    v,f,W=pick(b,'helper-skirt',lambda v,w:True,sub); top=v[:,1].max(); q=np.clip((top-v[:,1])/(top-v[:,1].min()),0,1)
    c=np.array([0,0,0.0]); v=v.copy(); k=1+flare*q**0.8; zc=v[:,2].mean(); v[:,0]*=k; v[:,2]=zc+(v[:,2]-zc)*k; v=loose(v,f,0.012)
    # unten hängt der Rock an beiden Beinen gleich viel, damit er nicht einklemmt
    pin=smooth01(-q,-0.10,-0.04); print('Rock',top,v[:,1].min())
    G['skirt']=(v,f,W,pin,o)
wind=None
if which=='builder':
    shirt(0.80,(0.016,0.018),shrink=-0.10,bend=0.12); trousers(ankle+0.20,(0.010,0.026),shrink=-0.10,bend=0.2)
if which=='guard':
    shirt(1.93,(0.017,0.013),shrink=-0.03,bend=1.6,calm=110); skirt(1.05,shrink=-0.03,bend=0.04,mass=0.2,air=2,ten=12); wind=((0.30,0.16,-1),1000,3.0)
t=time.time(); 
for k,g in G.items(): print(k,len(g[0]),len(g[1]))
R=simulate(b,p,G,wind); print('Zeit',time.time()-t)
pickle.dump({'body':b.place(p.L,1,p.move),'ground':b.ground,'G':{k:(R[k],g[1]) for k,g in G.items()},'haft':getattr(b,'haft',None)},open(WORK+'/%s.pkl'%which,'wb'))
clear(); mat=clay(); c=clay((0.45,0.5,0.62)); d=clay((0.5,0.42,0.35)); V=b.place(p.L,1,p.move)
x,f,_=compact(V,GROUPS['body']); o=mesh('b',x,f); o.data.materials.append(mat)
for k,g in G.items(): o=mesh(k,R[k],g[1]); o.data.materials.append(c if k=='shirt' else d)
cy=b.ground+0.95
if __name__=='__main__': shots(WORK+'/%s_try.png'%which,[((0.6,cy+0.1,4),(0,cy,0),30),((-3.4,cy+0.1,2.0),(0,cy,0),30),((3.2,cy+.1,-2.4),(0,cy,0),30)],size=(420,660),samples=12)
