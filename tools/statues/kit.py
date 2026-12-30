"""Zubehör der Statuen: Haare, Mützen, Stiefel, Gürtel. Alles entsteht in der Ruhelage am Körper und wandert mit dessen Gewichten in die Pose."""
from cloth import *
from mathutils.bvhtree import BVHTree
from mathutils import Vector
rng=np.random.default_rng(4)
def bvh(v,f): return BVHTree.FromPolygons([tuple(a) for a in v],[tuple(p) for p in f])
class Dress:
    def __init__(s,b,p):
        s.b,s.p=b,p; s.v,s.f,s.u=compact(b.v,GROUPS['body']); s.W=b.W[s.u]; s.tree=bvh(s.v,s.f); s.out=[]      # (name,v,f)
        s.posed=b.place(p.L,1,p.move)
        from mathutils.kdtree import KDTree
        s.kd=KDTree(len(s.v)); [s.kd.insert(tuple(a),i) for i,a in enumerate(s.v)]; s.kd.balance()
    def pose(s,v,bone=None,k=4):
        v=np.asarray(v,float)
        if bone: return (v-s.b.head[bone])@s.b.G[bone].T+s.b.T[bone]
        W=np.zeros((len(v),s.W.shape[1]))
        for i,a in enumerate(v):
            for _,j,d in s.kd.find_n(tuple(a),k): W[i]+=s.W[j]/(d+0.004)
        W/=W.sum(1,keepdims=True); return Skin(s.b,v,W).at(s.p.L,1,s.p.move)
    def add(s,name,v,f,bone=None): s.out.append((name,s.pose(v,bone),f))
    def raw(s,name,v,f): s.out.append((name,np.asarray(v,float),f))
def grid(P,close_u=False,close_v=False):
    n,m=P.shape[:2]; f=[]
    for i in range(n-(0 if close_u else 1)):
        for j in range(m-(0 if close_v else 1)):
            a,b_=(i+1)%n,(j+1)%m; f.append([i*m+j,i*m+b_,a*m+b_,a*m+j])
    return P.reshape(-1,3),f
def ends(v,f,n,m):      # Deckel für eine Röhre aus n Ringen zu m Punkten
    c0=len(v); v=np.concatenate([v,[v[:m].mean(0),v[(n-1)*m:n*m].mean(0)]])
    f=f+[[c0,(j+1)%m,j] for j in range(m)]+[[c0+1,(n-1)*m+j,(n-1)*m+(j+1)%m] for j in range(m)]; return v,f
def tube(path,rad,m=12,flat=1.0,nor=None,groove=0.0,twist=0.0,taper=True):
    """Röhre mit flachem Querschnitt, nor: wohin die flache Seite schaut"""
    path=np.asarray(path,float); n=len(path); T=np.gradient(path,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)
    rad=np.broadcast_to(np.asarray(rad,float),(n,)); P=np.zeros((n,m,3)); up=np.array([0,1,0.]) if nor is None else None; last=None
    for i in range(n):
        if nor is not None: N=nor[i]
        else: N=last if last is not None else (up if abs(T[i]@up)<0.9 else np.array([1,0,0.]))
        N=norm(N-T[i]*(N@T[i])); last=N; B=np.cross(T[i],N)
        for j in range(m):
            a=2*np.pi*j/m+twist*i/n; r=rad[i]*(1-groove*(0.5+0.5*np.cos(a*3+1)))
            P[i,j]=path[i]+N*np.sin(a)*r*flat+B*np.cos(a)*r
    v,f=grid(P,False,True); return ends(v,f,n,m)
def spline(pts,n):
    pts=np.asarray(pts,float); k=len(pts); t=np.linspace(0,k-1,n); out=[]
    for x in t:
        i=min(int(x),k-2); u=x-i; a,b,c,d=pts[max(i-1,0)],pts[i],pts[i+1],pts[min(i+2,k-1)]
        out.append(0.5*((2*b)+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3))
    return np.array(out)
def box(c,s,R=np.eye(3),ch=0.004):
    """Quader mit gefasten Kanten"""
    h=np.asarray(s)/2; P=[]; idx={}
    for x in(-1,1):
        for y in(-1,1):
            for z in(-1,1):
                for a in range(3):
                    q=np.array([x,y,z])*(h-ch); q[a]=[x,y,z][a]*h[a]; idx[(x,y,z,a)]=len(P); P.append(np.asarray(c)+R@q)
    f=[]
    def quad(l):
        q=np.array([P[i] for i in l]); n=np.cross(q[1]-q[0],q[2]-q[0]); f.append(l if n@(q.mean(0)-np.asarray(c))>0 else l[::-1])
    for a in range(3):
        o=[i for i in range(3) if i!=a]
        for s_ in(-1,1):
            l=[]
            for u,w in((-1,-1),(1,-1),(1,1),(-1,1)):
                k=[0,0,0];k[a]=s_;k[o[0]]=u;k[o[1]]=w; l.append(idx[(*k,a)])
            quad(l)
        for u in(-1,1):
            for w in(-1,1):
                k=[0,0,0];k[o[0]]=u;k[o[1]]=w; k0=k[:];k1=k[:];k0[a]=-1;k1[a]=1
                quad([idx[(*k0,o[0])],idx[(*k1,o[0])],idx[(*k1,o[1])],idx[(*k0,o[1])]])
    for x in(-1,1):
        for y in(-1,1):
            for z in(-1,1): quad([idx[(x,y,z,a)] for a in range(3)])
    return np.array(P),f
def lathe(prof,m=32,c=(0,0,0),R=np.eye(3)):
    """prof: [(radius, höhe)] entlang y"""
    P=np.array([[[r*np.sin(a),h,r*np.cos(a)] for a in np.arange(m)*2*np.pi/m] for r,h in prof]); v,f=grid(P,False,True); v,f=ends(v,f,len(prof),m); return v@np.asarray(R).T+np.asarray(c),f
def frame(y,z):
    y=norm(y); z=norm(np.asarray(z)-y*(np.asarray(z)@y)); return np.stack([np.cross(y,z),y,z],1)
def ring(tree,c,axis,front,n=72,far=0.5,start=0.0,off=0.0,hmin=None):
    """Punkte rings um eine Achse auf der Oberfläche, von innen gesehen. Lücken werden geglättet."""
    R=frame(axis,front); r=np.full(n,np.nan)
    for i in range(n):
        a=2*np.pi*i/n; d=R@np.array([np.sin(a),0,np.cos(a)]); h=tree.ray_cast(Vector(np.asarray(c)+d*start),Vector(d),far)
        if h[0] is not None: r[i]=start+h[3]
    ok=np.isfinite(r); r=np.interp(np.arange(n),np.arange(n)[ok],r[ok],period=n); r=r+off
    return R,r
def smooth_ring(r,k):
    for _ in range(k): r=(np.roll(r,1)+2*r+np.roll(r,-1))/4
    return r
def band(tree,c,axis,front,h,thick=0.006,off=0.001,n=72,smooth=4,hull=True,start=0.0,tilt=0.0,far=0.5):
    """Gürtel, Bündchen: ein Band auf der Oberfläche"""
    ys=np.linspace(-h/2,h/2,5); A=norm(axis); rs=[]
    for y in ys:
        R,r=ring(tree,np.asarray(c)+A*y,axis,front,n,far,start); rs.append(r)
    r=np.maximum.reduce([smooth_ring(q,1) for q in rs]); r=np.maximum(smooth_ring(r,smooth),r-0.004)+off
    a=np.arange(n)*2*np.pi/n; D=np.stack([np.sin(a),0*a,np.cos(a)],1)@R.T
    prof=[(0-0.004,-h/2),(thick*0.7,-h/2),(thick,-h/2+0.003),(thick*0.8,-h/2+0.007),(thick*0.8,h/2-0.007),(thick,h/2-0.003),(thick*0.7,h/2),(-0.004,h/2)]
    P=np.array([np.asarray(c)+D*(r+q)[:,None]+A*y for q,y in prof]); return grid(P[::-1],True,True), (R,r)
# --- Kopf ---
class Head:
    def __init__(s,d):
        s.d=d; b=d.b; s.eye=(b.head['eye.L']+b.head['eye.R'])/2; hv=d.v[d.W[:,b.order.index('head')]>0.8]; s.top=hv[:,1].max(); back=d.v[(d.v[:,1]>s.eye[1])][:,2].min()
        s.c=np.array([0,s.eye[1]+0.028,(back+s.eye[2])/2+0.004]); s.h=s.top-s.eye[1]
    def dir(s,az,el): a,e=np.radians(az),np.radians(el); return np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
    def at(s,az,el,off=0.0):
        d=s.dir(az,el); h=s.d.tree.ray_cast(Vector(s.c+d*0.3),Vector(-d)); p=np.array(h[0]) if h[0] else s.c+d*0.1
        return p+d*off
    def lock(s,name,way,w,off=0.004,flat=0.42,groove=0.35,n=16,lift=0.0):
        """way: [(az,el[,off])]"""
        pts=spline([s.at(q[0],q[1],q[2] if len(q)>2 else off) for q in way],n); nor=[norm(p-s.c) for p in pts]; u=np.linspace(0,1,n)
        pts=pts+np.array(nor)*(np.sin(u*np.pi)*lift)[:,None]
        r=w*np.minimum(1,np.minimum((u+0.03)*6,(1.03-u)*4))**0.6; v,f=tube(pts,r,14,flat,nor,groove,twist=rng.uniform(-0.8,0.8)); s.d.add(name,v,f,'head')
    def cap(s,kind):
        tilt={'peaked':(-6,4),'flat':(-7,-5)}[kind]; A=rot((1,0,0),np.radians(tilt[0]))@rot((0,0,1),np.radians(tilt[1]))@np.array([0,1.,0])
        c=s.c+np.array([0,0.030,0]); n=72; R,r=ring(s.d.tree,c,A,(0,0,1),n); r=smooth_ring(r,6)+0.010
        a=np.arange(n)*2*np.pi/n; D=np.stack([np.sin(a),0*a,np.cos(a)],1); el=np.cos(a)
        if kind=='peaked': prof=[(-0.004,-0.004,0),(0.002,-0.004,0),(0.004,-0.002,0),(0.003,0.002,0),(0.003,0.030,0),(0.005,0.032,0),(0.005,0.035,0),(0.004,0.037,0),(0.009,0.045,.003),(0.017,0.055,.008),(0.020,0.060,.010),(0.018,0.064,.011),(-0.004,0.067,.010),(-0.04,0.069,.007),(-0.075,0.070,0.003),(-0.2,0.070,0.0)]
        else: prof=[(-0.004,-0.006,0),(0.002,-0.006,0),(0.004,-0.003,0),(0.003,0.012,0),(0.012,0.022,0.004),(0.024,0.034,0.006),(0.026,0.044,0.004),(0.018,0.056,-0.002),(0.0,0.066,-0.008),(-0.035,0.074,-0.012),(-0.07,0.077,-0.012),(-0.2,0.078,-0.012)]
        P=[]
        for o,h,fw in prof:
            w=0.0
            if kind=='flat' and h>0.015: w=0.0035*np.sin(a*9+h*60)*np.clip(o*40+0.2,0,1)+0.004*np.sin(a*5+1)
            P.append(c+(D*np.maximum(r+o+w,0.0005)[:,None]+np.array([0,1,0])*(h+(fw*el if kind=='peaked' else (-0.016*np.clip(el,0,1)*(h>0.03)+0*fw)))[:,None]+np.array([0,0,1])*(0.010*(h>0.03) if kind=='flat' else 0))@R.T)
        v,f=grid(np.array(P)[::-1],False,True); v,f=ends(v,f,len(prof),n); s.d.add('cap',v,f,'head')
        # Schirm
        span=np.radians(62); k=33; aa=np.linspace(-span,span,k); rr=np.interp(aa%(2*np.pi),a,r,period=2*np.pi); Q=[]
        for u,th in((0,1),(0.35,1),(0.7,1),(0.95,1),(1,0),(0.95,-1),(0.7,-1),(0.35,-1),(0,-1)):
            o=(0.048 if kind=='peaked' else 0.040)*np.cos(aa/span*np.pi/2)**0.55*u; q=np.stack([np.sin(aa)*(rr+0.001)+0*o,0.0*aa,np.cos(aa)*(rr+0.001)+o],1); q[:,1]=0.004-0.030*u*(0.35+0.65*np.cos(aa/span*np.pi/2))-0.018*(np.abs(aa)/span)**2*1.0+th*0.0025; Q.append(c+q@R.T)
        v,f=grid(np.array(Q),True,False); s.d.add('peak',v,f,'head'); s.capR=R;s.capc=c;s.capr=r
    def eyes(s):
        for x in 'lr':
            v,f,_=compact(s.d.b.v,GROUPS['helper-%s-eye'%x]); c=(v.min(0)+v.max(0))/2; rad=(v[:,0].max()-v[:,0].min())/2; q=v-c; 
            v,f,_=subdiv(v,f,np.zeros((len(v),1)),2); q=v-c; l=np.linalg.norm(q,axis=1); ang=np.degrees(np.arccos(np.clip((q@norm((0,-0.05,1)))/np.maximum(l,1e-9),-1,1)))
            r=rad-0.0022*np.exp(-((ang-25)/3.5)**2)-0.0050*np.clip(1-ang/13,0,1)**0.4; s.d.add('eye',c+q/np.maximum(l,1e-9)[:,None]*r[:,None],f,'head')
def boots(d,top,side,heel=0.022,off=0.009,cuff=True):
    """Stiefel aus der glatten Strumpfhose. top: Höhe des Schafts über dem Knöchel"""
    b=d.b; an=b.head['foot.L'][1]; s=1 if side=='L' else -1
    v,f,W=pick(b,'helper-tights',lambda v,w:v[1]<an+top and v[0]*s>0.02,2); n=normals(v,f); q=np.clip((v[:,1]-an)/top,0,1)
    v=v+n*(off+0.006*q+0.0035*np.sin(v[:,1]*95+2*np.sin(v[:,2]*30))*np.exp(-((v[:,1]-an-0.035)/0.035)**2))[:,None]
    g=b.v[CUBE['joint-ground']].mean(0)[1]; P=Skin(b,v,W).at(d.p.L,1,d.p.move); w_,g_=thick(P,f,0.006); d.raw('boot',w_,g_)
    fv=v[v[:,1]<an-0.02]; hull=fv[:,[0,2]]; c=hull.mean(0); m=48; R=[]
    ax=norm(np.array([b.tail['toe3-1.'+side][0]-b.head['foot.'+side][0],b.tail['toe3-1.'+side][2]-b.head['foot.'+side][2]])); ay=np.array([-ax[1],ax[0]]); X=(hull-c)@ax; Y=(hull-c)@ay
    for i in range(m):
        a=2*np.pi*i/m; e=np.array([np.cos(a),np.sin(a)]); R.append((X*e[0]+Y*e[1]).max())
    R=np.array(R); a=np.arange(m)*2*np.pi/m
    # Umriss aus der Stützfunktion
    dR=np.gradient(np.concatenate([R[-2:],R,R[:2]]))[2:-2]/(2*np.pi/m); ox=R*np.cos(a)-dR*np.sin(a); oy=R*np.sin(a)+dR*np.cos(a)
    def ringat(k,y,cut=None):
        x_,y_=ox*k,oy*k
        if cut is not None: x_=np.minimum(x_,cut)
        return np.stack([c[0]+x_*ax[0]+y_*ay[0],np.full(m,y),c[1]+x_*ax[1]+y_*ay[1]],1)
    lo=fv[:,1].min(); q=np.array([ringat(0.98,lo-0.013),ringat(1.05,lo-0.013),ringat(1.065,lo-0.009),ringat(1.06,lo+0.006),ringat(1.03,lo+0.012),ringat(0.97,lo+0.026),ringat(0.7,lo+0.030)]); w,h=grid(q,False,True); w,h=ends(w,h,len(q),m); d.add('sole',w,h,'foot.'+side)
    cut=X.min()+0.085; q=np.array([ringat(1.0,lo-0.013-heel,cut),ringat(1.03,lo-0.013-heel,cut),ringat(1.05,lo-0.002,cut)]); w,h=grid(q,False,True); w,h=ends(w,h,3,m); d.add('heel',w,h,'foot.'+side)
    return bvh(P,f)

def join(l):
    v=[];f=[];o=0
    for a,b in l: v.append(np.asarray(a)); f+=[[i+o for i in q] for q in b]; o+=len(a)
    return np.concatenate(v),f

def thick(v,f,t):
    """Tuch bekommt eine Rückseite und Ränder"""
    n=normals(v,f); N=len(v); w=np.concatenate([v+n*t*0.5,v-n*t*0.5]); g=[list(p) for p in f]+[[i+N for i in p[::-1]] for p in f]; e={}
    for p in f:
        for a,b in zip(p,p[1:]+p[:1]):
            k=(min(a,b),max(a,b)); e[k]=None if k in e else (a,b)
    for q in e.values():
        if q: g.append([q[1],q[0],q[0]+N,q[1]+N])
    return w,g
