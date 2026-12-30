"""Menschlicher Körper aus den CC0-Daten von MakeHuman/MPFB: Form, Skelett, Pose. Alles in Metern, y oben, Blick nach +z."""
import json, gzip, os
import numpy as np
D=os.environ.get('MPFB','')+'/'          # Ordner mpfb2 aus dem Paket anny
def _base():
    v=[];f=[];g=None;groups={}
    for l in open(D+'3dobjs/base.obj'):
        if l.startswith('v '): v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('g '): g=l.split()[1]
        elif l.startswith('f '):
            f.append(([int(x.split('/')[0])-1 for x in l.split()[1:]],g))
    for p,g in f: groups.setdefault(g,[]).append(p)
    return np.array(v),groups
BASE,GROUPS=_base()
def target(name):
    o=np.zeros_like(BASE)
    for l in gzip.open(D+'targets/'+name+'.target.gz','rt'):
        s=l.split()
        if len(s)==4 and s[0]!='#': o[int(s[0])]=[float(x) for x in s[1:]]
    return o
RIG=json.load(open(D+'rigs/standard/rig.default.json')); RIG=RIG.get('bones',RIG)
WEI=json.load(open(D+'rigs/standard/weights.default.json'))['weights']
CUBE={g:sorted({i for p in ps for i in p}) for g,ps in GROUPS.items() if g.startswith('joint')}
def norm(a): a=np.asarray(a,float); return a/np.linalg.norm(a)
def rot(axis,ang):
    a=norm(axis);c,s=np.cos(ang),np.sin(ang);K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]])
    return np.eye(3)+s*K+(1-c)*K@K
def between(a,b):
    a,b=norm(a),norm(b);x=np.cross(a,b);s=np.linalg.norm(x);c=a@b
    if s<1e-9: return np.eye(3)
    return rot(x,np.arctan2(s,c))
def axang(R):
    c=np.clip((np.trace(R)-1)/2,-1,1);t=np.arccos(c)
    if t<1e-7: return np.array([0,1.,0]),0.
    if t>3.13:
        w,v=np.linalg.eigh((R+R.T)/2); return v[:,-1],t
    return np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])/(2*np.sin(t)),t
class Body:
    def __init__(s,shape):
        v=BASE.copy()
        for n,w in shape.items(): v+=w*target(n)
        s.v=v*0.1
        s.head={};s.tail={}
        for b,r in RIG.items():
            for e,o in (('head',s.head),('tail',s.tail)):
                j=r[e]
                if j['strategy']=='CUBE': o[b]=s.v[CUBE[j['cube_name']]].mean(0)
                elif j['strategy']=='MEAN': o[b]=s.v[j['vertex_indices']].mean(0)
                else: o[b]=s.v[j['vertex_index']]
        s.order=[]
        def add(b):
            if b in s.order: return
            p=RIG[b]['parent']
            if p: add(p)
            s.order.append(b)
        for b in RIG: add(b)
        s.W=np.zeros((len(v),len(s.order)))
        for b,l in WEI.items():
            for i,w in l: s.W[i,s.order.index(b)]=w
        t=s.W.sum(1,keepdims=True); s.none=t[:,0]<1e-6; s.W/=np.maximum(t,1e-6)
        s.W[s.none,0]=1
    def solve(s,pose):
        """pose: Knochen -> Liste aus ('aim',richtung) | ('turn',achse(welt),grad) | ('twist',grad) | ('bend',achse im Elternraum/Ruhelage,grad), in Reihenfolge"""
        L={}      # lokale Drehung (in Ruhelage-Koordinaten): Welt = Eltern * L
        G={}
        for b in s.order:
            p=RIG[b]['parent']; P=G[p] if p else np.eye(3); R=P.copy()
            for q in pose.get(b,[]):
                rest=s.tail[b]-s.head[b]
                if q[0]=='aim': R=between(R@rest,q[1])@R
                elif q[0]=='turn': R=rot(q[1],np.radians(q[2]))@R
                elif q[0]=='twist': R=rot(R@rest,np.radians(q[1]))@R
                elif q[0]=='bend': R=R@rot(q[1],np.radians(q[2]))
            G[b]=R;L[b]=P.T@R
        return L
    def place(s,L,t=1.0,move=(0,0,0)):
        G={};T={};out=np.zeros_like(s.v)
        for i,b in enumerate(s.order):
            p=RIG[b]['parent'];a,w=axang(L[b]);l=rot(a,w*t)
            if p: G[b]=G[p]@l; T[b]=G[p]@(s.head[b]-s.head[p])+T[p]
            else: G[b]=l; T[b]=s.head[b]+np.array(move)*t
            w=s.W[:,i];k=w>0
            out[k]+=w[k,None]*((s.v[k]-s.head[b])@G[b].T+T[b])
        s.G,s.T=G,T
        return out
    def at(s,b,p): return s.G[b]@(np.asarray(p)-s.head[b])+s.T[b]
def faces(*names): return [p for n in names for p in GROUPS[n]]
def compact(v,f):
    u=sorted({i for p in f for i in p});m={a:k for k,a in enumerate(u)}
    return v[u],[[m[i] for i in p] for p in f],np.array(u)
