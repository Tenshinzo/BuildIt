"""Setzt eine Statue zusammen: python3 build.py builder|guard [form|bild|backen]"""
import os,sys,pickle,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *; import figs
which=sys.argv[1]
def smooth_cloth(v,f,k=1,l=0.5):
    e=set()
    for p in f:
        for a,b in zip(p,p[1:]+p[:1]): e.add((min(a,b),max(a,b)))
    e=np.array(list(e))
    for _ in range(k):
        s=np.zeros_like(v);n=np.zeros(len(v)); np.add.at(s,e[:,0],v[e[:,1]]);np.add.at(s,e[:,1],v[e[:,0]]);np.add.at(n,e[:,0],1);np.add.at(n,e[:,1],1); v=v+l*(s/n[:,None]-v)
    return v
def strap(d,tree,way,w,th,name,n=60,rest=True,off=0.0040):
    """Riemen: Weg in der Ruhelage, dann auf den Stoff gelegt"""
    P=spline(way,n); 
    if rest: P=d.pose(P)
    N=[];Q=[]
    for p in P:
        h=tree.find_nearest(Vector(p)); q=np.array(h[0]); m=np.array(h[1]); 
        if m@(p-q)<0 and np.linalg.norm(p-q)>1e-4 and False: m=-m
        Q.append(q+m*off);N.append(m)
    Q=np.array(Q);N=np.array(N)
    for _ in range(4): Q[1:-1]=(Q[:-2]+2*Q[1:-1]+Q[2:])/4; N[1:-1]=N[:-2]+2*N[1:-1]+N[2:]
    N/=np.linalg.norm(N,axis=1,keepdims=True); T=np.gradient(Q,axis=0); B=np.cross(T,N); B/=np.linalg.norm(B,axis=1,keepdims=True)
    pr=[(-1,-1.5),(-1,0.7),(-0.92,1),(-0.75,0.8),(0.75,0.8),(0.92,1),(1,0.7),(1,-1.5)]
    G_=np.array([[Q[i]+B[i]*w/2*x+N[i]*th*y for x,y in pr] for i in range(n)]); v,f=grid(G_,False,True); v,f=ends(v,f,n,len(pr)); d.raw(name,v,f); return Q,N,B
def assemble():
    S=pickle.load(open(WORK+'/%s.pkl'%which,'rb')); b,p=getattr(figs,which)(); d=Dress(b,p); H=Head(d)
    V=d.posed; hard=[]      # harte Teile ohne Verschmelzen
    bv,bf,bu=compact(V,GROUPS['body']); d.body=(bv,bf); H.eyes()
    cl={k:(smooth_cloth(v,f,1,0.4),f) for k,(v,f) in S['G'].items()}
    for k,(v,f) in cl.items(): w,g=thick(v,f,0.005); d.raw(k,w,g)
    sh=bvh(*cl['shirt']); up=lambda n:b.G[n]@np.array([0,1.,0]); fw=lambda n:b.G[n]@np.array([0,0,1.])
    allv=np.concatenate([cl[k][0] for k in cl]); off=0; allf=[]
    for k in cl: allf+=[[i+off for i in q] for q in cl[k][1]]; off+=len(cl[k][0])
    al=bvh(allv,allf)
    wr=b.head['spine04']+np.array([0,0.02,0.03]); wc=b.at('spine04',wr)
    if which=='builder':
        (v,f),(R,r)=band(al,wc-up('spine04')*0.028,up('spine04'),fw('spine04'),0.044,0.007,0.001,96,3); d.raw('belt',v,f)
        q=wc-up('spine04')*0.028+R[:,2]*(r[0]+0.008); v,f=box(q,(0.058,0.050,0.008),R,0.003); d.raw('buckle',v,f); v,f=box(q+R[:,2]*0.004,(0.036,0.028,0.008),R,0.003); d.raw('buckle2',v,f)
        for s in 'LR': boots(d,0.27,s,heel=0.007)
        for s in 'LR':      # Schaftrand, aufgekrempelte Ärmel
            e=b.at('lowerarm01.'+s,b.head['lowerarm01.'+s]); a=norm(b.at('upperarm02.'+s,b.head['upperarm02.'+s])-e)
            for i,(o,t) in enumerate(((0.076,0.010),(0.094,0.014))):
                (v,f),_=band(sh,e+a*o,a,fw('upperarm02.'+s),0.030,t,0.001,56,4,far=0.2); d.raw('cuff',v,f)
        # Hosenträger
        X=0.085; ny=b.head['neck01'][1]; wy=wr[1]
        for s in(-1,1):
            strap(d,sh,[(s*0.075,wy-0.02,0.14),(s*0.085,wy+0.12,0.16),(s*0.095,wy+0.28,0.17),(s*0.098,ny-0.09,0.12),(s*0.095,ny-0.035,0.0),(s*0.080,ny-0.12,-0.12),(s*0.045,wy+0.22,-0.14),(s*0.012,wy+0.12,-0.12),(-s*0.03,wy-0.02,-0.10)],0.034,0.0022,'brace')
        collar(d,H,sh,open_=0.55); kerchief(d,H)
        H.cap('flat'); hair_short(H); moustache(H)
        q,ax=S['haft']; hammer(d,hard,q,ax)
    else:
        # Schoß der Uniformjacke: vom Gürtel weich über die Hüfte, verdeckt den Rockbund
        A=up('spine04'); n=96; w0=wc+A*0.030; R,r0=ring(sh,w0,A,fw('spine04'),n); r0=smooth_ring(r0,6); _,r1=ring(al,w0-A*0.075,A,fw('spine04'),n); _,r2=ring(al,w0-A*0.14,A,fw('spine04'),n); r1=smooth_ring(np.maximum(r1,r0),8); r2=smooth_ring(np.maximum(r2,r1),8)
        a=np.arange(n)*2*np.pi/n; D=np.stack([np.sin(a),0*a,np.cos(a)],1)@R.T; fo=lambda k:0.010*k*np.sin(a*11)+0.006*k*np.sin(a*7+1); P=[]
        for h,r,o,k in((0.030,r0,-0.002,0),(0.020,r0,0.005,0),(0.0,r0,0.008,0),(-0.022,r0*.6+r1*.4,0.010,0),(-0.050,r0*.2+r1*.8,0.016,.3),(-0.080,r1,0.022,.6),(-0.110,r1*.5+r2*.5,0.028,.85),(-0.150,r2,0.034,1.),(-0.153,r2,0.030,1.),(-0.150,r2,0.024,1.),(-0.10,r1,0.004,.5)): P.append(w0+D*(r+o+fo(k))[:,None]+A*h)
        v,f=grid(np.array(P)[::-1],False,True); v,f=grid(np.array(P),False,True); f=[q[::-1] for q in f]; d.raw('schoss',v,f)
        T_=bvh(v,f)
        (v,f),(R,r)=band(T_,w0+A*0.004,A,fw('spine04'),0.044,0.006,0.001,96,3); d.raw('belt',v,f)
        q=w0+A*0.004+R[:,2]*(r[0]+0.008); v,f=box(q,(0.054,0.054,0.008),R,0.003); d.raw('buckle',v,f); v,f=box(q+R[:,2]*0.004,(0.034,0.034,0.008),R,0.003); d.raw('buckle2',v,f)
        for s in 'LR': boots(d,0.20,s,heel=0.012)
        for s in 'LR':
            e=b.at('wrist.'+s,b.head['wrist.'+s]); a=norm(b.at('lowerarm02.'+s,b.head['lowerarm02.'+s])-e)
            (v,f),_=band(sh,e+a*0.050,a,fw('lowerarm02.'+s),0.055,0.007,0.001,48,4,far=0.15); d.raw('cuff',v,f)
        ny=b.head['neck01'][1]; wy=wr[1]
        # Knopfleiste, zwei Reihen Knöpfe, Pfeifenkette
        #strap(d,sh,[(0.0,wy+0.01,0.2),(0.0,wy+0.12,0.2),(0.0,wy+0.24,0.2),(0.0,ny-0.07,0.12)],0.012,0.0015,'seam')
        for s in(-1,1):
            for i in range(5):
                y=wy+0.045+i*0.056; x=s*(0.030+0.012*i); p0=d.pose([(x,y,0.25),(x,y,0.0)]); h=sh.ray_cast(Vector(p0[0]),Vector(norm(p0[1]-p0[0])))
                if h[0]: v,f=lathe([(0.0098,-0.003),(0.0105,0.002),(0.0095,0.004),(0.0075,0.0035),(0.005,0.0055),(0.0,0.006)][:-1]+[(0.001,0.0058)],20,h[0],frame(np.array(h[1]) if np.array(h[1])@(p0[0]-p0[1])>0 else -np.array(h[1]),(0,1,0))); d.raw('button',np.asarray(v)+(lambda n_:n_*0.002*(1 if n_@(p0[0]-p0[1])>0 else -1))(np.array(h[1])),f)
        collar(d,H,sh,open_=0.22,stand=True)
        H.cap('peaked'); hair_bun(H)
        lantern(d,hard,b,p); flag(d,hard,b,p)
    return S,b,p,d,H,hard
def collar(d,H,sh,open_,stand=False):
    """Kragen: Stehteil am Hals, darüber umgeschlagen mit zwei Spitzen"""
    b=d.b; A=norm(b.head['neck03']-b.head['neck01']); c=b.head['neck01']+A*0.018; n=81; half=np.pi*(1-open_*0.16); a=np.linspace(-half,half,n)+np.pi      # hinten in der Mitte
    R,r=ring(d.tree,c,A,(0,0,1),96,0.2); r=smooth_ring(r,8); rr=np.interp(a%(2*np.pi),np.arange(96)*2*np.pi/96,r,period=2*np.pi); e=np.abs(np.linspace(-1,1,n)); D=np.stack([np.sin(a),0*a,np.cos(a)],1)
    tip=np.clip((e-0.62)/0.38,0,1)**1.6
    prof=[(0.003,-0.030,0),(0.006,0.018,0),(0.011,0.024,0),(0.018,0.019,0.0),(0.026,-0.012,0.5),(0.034,-0.034,1.0),(0.029,-0.037,1.0),(0.020,-0.018,.5),(0.012,0.0,0)]
    if stand: prof=[(0.003,-0.030,0),(0.007,0.020,0),(0.009,0.026,0),(0.012,0.024,0),(0.014,-0.004,0),(0.024,-0.024,.4),(0.020,-0.028,.4),(0.010,-0.014,0)]
    P=np.array([c+(D*(rr+o+t*tip*0.022)[:,None]+np.array([0,1,0])*(h-t*tip*0.034-0.010*np.cos(a)*(1-t*0.0))[:,None])@R.T for o,h,t in prof]); v,f=grid(P[::-1],True,False); m=n
    v,f=v,f+[[i*m for i in range(len(prof))][::-1],[i*m+m-1 for i in range(len(prof))]]
    d.add('collar',v,f)
def kerchief(d,H):
    b=d.b; A=norm(b.head['neck03']-b.head['neck01']); c=b.head['neck01']+A*0.004; R,r=ring(d.tree,c,rot((1,0,0),0.35)@A,(0,0,1),72,0.25); r=smooth_ring(r,8); a=np.arange(73)*2*np.pi/72; r=np.append(r,r[0])
    pts=c+(np.stack([np.sin(a),0*a,np.cos(a)],1)*(r+0.021)[:,None])@R.T+A*0.012; k=pts[0]
    for i in range(3): v,f=tube(pts+np.array([0,0.007*(i-1),0.003*(i%2)]),0.0085,10,0.8,groove=0.2,twist=9); d.add('scarf',v,f)
    v,f=lathe([(0.004,-0.015),(0.013,-0.008),(0.0145,0.002),(0.011,0.012),(0.004,0.016)],20,k+np.array([0,-0.004,0.010]),frame((0.3,1,0),(0,0,1))); d.add('knot',v,f)
    for s,l in((-1,0.085),(1,0.070)):
        w=spline([k+np.array([0,-0.008,0.010]),k+np.array([s*0.018,-0.030,0.022]),k+np.array([s*0.036,-0.030-l*0.5,0.020]),k+np.array([s*0.046,-0.030-l,0.012])],18); u=np.linspace(0,1,18); v,f=tube(w,0.006+0.017*u**0.8*(1-0.35*(u>0.9)),14,0.28,np.repeat([[0,0.15,1.]],18,0),0.35,twist=0.6); d.add('scarf',v,f)
def hair_short(H):
    scalp(H,lambda az,el:abs(az)>76 and el<20 and el>np.interp(abs(az),[76,86,95,130,180],[-8,-6,0,-26,-34]),0.0035)
    for s in(-1,1):
        for i in range(26):
            az=s*rng.uniform(66,178); hi=8-3*(abs(az)>110); lo=np.interp(abs(az),[60,82,95,130,180],[-12,-22,-8,-34,-42])+rng.uniform(-3,3); a2=az+s*rng.uniform(2,9)
            H.lock('hair',[(az,hi+12),(az+s*1,(hi+lo)/2+3),(a2,lo)],rng.uniform(0.0055,0.008),0.003,0.45,n=12,lift=0.002)
def scalp(H,test,off):
    d=H.d; q=d.v-H.c; l=np.linalg.norm(q,axis=1); az=np.degrees(np.arctan2(q[:,0],q[:,2])); el=np.degrees(np.arcsin(q[:,1]/l)); hd=d.W[:,d.b.order.index('head')]>0.3
    ok=np.array([hd[i] and test(az[i],el[i]) for i in range(len(q))]); f=[p for p in d.f if all(ok[i] for i in p)]; v,f,u=compact(d.v,f); v,f,_=subdiv(v,f,np.zeros((len(v),1)),1)
    n=normals(v,f); v=v+n*off; w,g=thick(v,f,off*2); d.add('scalp',w,g,'head')
def moustache(H):
    b=H.d.b; hv=H.d.v[H.d.W[:,b.order.index('head')]>-1]; 
    nv=H.d.v[(np.abs(H.d.v[:,0])<0.004)&(H.d.v[:,1]>H.eye[1]-0.08)&(H.d.v[:,1]<H.eye[1]-0.01)]; z=nv[nv[:,2].argmax()]-np.array([0,0.0165,0])
    def q(x,y,o):
        h=H.d.tree.ray_cast(Vector((x,y,0.4)),Vector((0,0,-1))); return np.array(h[0])+np.array([0,0,o])
    for s in(-1,1):
        for i in range(7):
            u=i/6; y=z[1]+0.004-u*0.008; pts=spline([q(s*0.002,y,0.003),q(s*0.013,y-0.001,0.006),q(s*0.026,y-0.006-u*0.003,0.0055),q(s*(0.037-u*0.004),y-0.011-u*0.004,0.006)+np.array([s*0.002,0,0.0])],14); t=np.linspace(0,1,14)
            v,f=tube(pts,0.0040*np.minimum(1,np.minimum((t+0.12)*5,(1.04-t)*2.6)),8,0.8,groove=0.2); H.d.add('beard',v,f,'head')
def hair_bun(H):
    scalp(H,lambda az,el:el>np.interp(abs(az),[0,40,62,75,95,130,180],[46,42,26,8,-2,-26,-40]),0.006)
    az0,el0=180,-6
    for s in(-1,1):
        for i in range(24):      # vom Haaransatz nach hinten in den Knoten
            u=i/23; az=s*(4+u*150); el=np.interp(u,[0,0.25,0.42,0.52,0.62,1],[44,34,14,-6,-22,-46]); 
            a1=s*np.interp(u,[0,1],[60,172]); e1=np.interp(u,[0,0.5,1],[52,10,-34])
            H.lock('hair',[(az,el,0.000),(az+s*8,el+2-6*u,0.008),((az+a1)/2+s*18,(el+e1)/2+3,0.013),(s*np.interp(u,[0,1],[128,172]),np.interp(u,[0,0.5,1],[40,2,-28]),0.013),(s*176,el0+(0.5-u)*26,0.012)],rng.uniform(0.0085,0.0125),0.01,0.55,0.4,n=26)
    # Knoten im Nacken: ineinander gedrehte Strähnen
    c=H.at(180,-10,0.034); N=norm(c-H.c); R=frame(N,(0,1,0))
    for k in range(5):
        a=np.linspace(0,2*np.pi*0.92,30)+k*2*np.pi/5; r=0.030-0.014*np.linspace(0,1,30); pts=c+(np.stack([np.sin(a)*r,0.012*np.sin(a*1.0+k)+0.020*np.linspace(0,1,30)-0.006,np.cos(a)*r],1))@R.T
        v,f=tube(pts,0.0145*np.minimum(1,np.minimum((np.linspace(0,1,30)+0.06)*5,(1.05-np.linspace(0,1,30))*4)),12,0.85,groove=0.35,twist=3); H.d.add('bun',v,f,'head')
    v,f=lathe([(0.004,-0.022),(0.030,-0.015),(0.036,0.0),(0.026,0.014),(0.004,0.022)],24,c,R); H.d.add('bun',v,f,'head')
def hammer(d,hard,q,ax):
    a=norm(ax); w=np.linspace(-0.26,0.52,20); r=0.0155+0.003*np.exp(-((w+0.25)/0.03)**2)-0.0015*np.sin((w+0.26)/0.78*np.pi); v,f=tube(q+a*w[:,None],r,16); hard.append((v,f))
    R=frame(a,np.cross(a,[0,1,0])); c=q+a*0.50       # Kopf quer zum Stiel
    R=np.stack([np.cross(R[:,1],R[:,2]),R[:,1],R[:,2]],1); H=frame(R[:,2],a)
    pr=[(0.030,-0.098),(0.036,-0.094),(0.038,-0.070),(0.034,-0.060),(0.034,-0.030),(0.040,-0.024),(0.040,0.024),(0.034,0.030),(0.034,0.060),(0.038,0.070),(0.036,0.094),(0.030,0.098)]; v,f=lathe(pr,8,c,H); hard.append((v,f))
def fist(b,side):
    """Achse durch die geschlossene Faust"""
    g=lambda n,e='head':b.at(n+'.'+side,getattr(b,e)[n+'.'+side]); i=(g('finger2-1','tail')+g('finger2-3','tail')+g('finger2-1'))/3; e=(g('finger5-1','tail')+g('finger5-3','tail')+g('finger5-1'))/3; return (i+e)/2,norm(i-e)
def lantern(d,hard,b,p):
    c,a=fist(b,'R'); down=np.array([0,-1.,0]); a=norm(a-down*(a@down)); F=np.cross(a,down); add=lambda q:hard.append(q)
    t=np.linspace(0,np.pi,25); L=0.085; add(tube(c+a*np.cos(t)[:,None]*0.066+down*(L-np.sin(t)[:,None]*L*1.0),0.0042,8))      # Bügel, liegt in der Faust
    o=c+down*L; R=np.eye(3); R=frame((0,1,0),F)
    add(lathe([(0.012,0.030),(0.016,0.022),(0.014,0.016),(0.030,0.006),(0.046,-0.010),(0.066,-0.022),(0.070,-0.028),(0.066,-0.034),(0.052,-0.034),(0.052,-0.044),(0.046,-0.046)][::-1],32,o,R))
    add(lathe([(0.040,-0.158),(0.047,-0.140),(0.049,-0.100),(0.045,-0.060),(0.040,-0.044)],32,o,R))      # Glas
    add(lathe([(0.066,-0.212),(0.070,-0.208),(0.070,-0.196),(0.060,-0.188),(0.058,-0.172),(0.064,-0.166),(0.062,-0.158),(0.046,-0.156)],32,o,R))
    for i in range(6):
        w=np.pi*2*i/6; e=R@np.array([np.sin(w),0,np.cos(w)]); add(tube([o+e*0.059+down*0.030,o+e*0.061+down*0.10,o+e*0.059+down*0.17],0.0032,8))
    for h in(0.075,0.128):
        w=np.linspace(0,2*np.pi,49); q=o+down*h+(np.stack([np.sin(w),0*w,np.cos(w)],1)*0.061)@R.T; add(tube(q,0.0026,6))
def flag(d,hard,b,p):
    c,a=fist(b,'L'); 
    if a[1]>0: a=-a
    a=norm(a); w=np.linspace(-0.09,0.40,14); hard.append(tube(c+a*w[:,None],0.0075,12)); hard.append(lathe([(0.004,-0.016),(0.012,-0.010),(0.013,0.0),(0.008,0.010),(0.004,0.014)],16,c-a*0.095,frame(a,(1,0,0.2))))
    for k in range(3):      # aufgerolltes Signaltuch
        t=np.linspace(0,1,70); g=t*2*np.pi*3.2+k*2.1; R=frame(a,(1,0,0.2)); r=0.010+0.004*np.sin(t*np.pi); pts=c+a*(0.085+t*0.27)[:,None]+(np.stack([np.sin(g),0*g,np.cos(g)],1)*r[:,None])@R.T
        v,f=tube(pts,0.0125*np.minimum(1,np.minimum((t+0.05)*8,(1.04-t)*7)),10,0.8,groove=0.2); d.raw('flag',v,f)
def join(l):
    v=[];f=[];o=0
    for a,b in l: v.append(np.asarray(a)); f+=[[i+o for i in q] for q in b]; o+=len(a)
    return np.concatenate(v),f
if __name__=='__main__':
    t=time.time(); S,b,p,d,H,hard=assemble(); print('gebaut',round(time.time()-t,1)); pickle.dump({'body':d.body,'soft':d.out,'hard':hard,'head':b.at('head',H.c),'eye':b.at('head',H.eye),'face':b.G['head']@np.array([0,0,1.])},open(WORK+'/%s_all.pkl'%which,'wb'))
