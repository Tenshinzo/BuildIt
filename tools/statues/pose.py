from body import *
UP=np.array([0,1.,0])
class Poser:
    """Stellt die Figur: erst Rumpf, dann Beine und Arme mit Zielpunkten, dann Hände und Finger."""
    def __init__(s,b): s.b=b; s.p={}; s.move=np.zeros(3); s._go()
    def _go(s): s.L=s.b.solve(s.p); s.b.place(s.L,1,s.move)
    def set(s,bone,*q): s.p[bone]=list(q); s._go()
    def pos(s,bone,end='head'):
        b=s.b; return b.at(bone,getattr(b,end)[bone])
    def limb(s,a1,a2,l1,l2,goal,pole):
        """zwei Knochen auf einen Zielpunkt, pole: wohin Ellbogen oder Knie zeigt"""
        h=s.pos(a1); up=np.linalg.norm(s.b.head[l1]-s.b.head[a1]); lo=np.linalg.norm(s.b.tail[l2]-s.b.head[l1])
        goal=np.asarray(goal,float); d=goal-h; n=np.linalg.norm(d); m=min(n,(up+lo)*0.998); u=d/n
        if n>(up+lo): print('  zu weit',a1,round(n-(up+lo),3))
        x=(up*up-lo*lo+m*m)/(2*m); y=np.sqrt(max(up*up-x*x,0)); q=np.asarray(pole,float); q=norm(q-u*(q@u))
        k=h+u*x+q*y; g=h+u*m
        rest=s.b.head[l1]-s.b.head[a1]; low=s.b.tail[l2]-s.b.head[l1]
        P=s.b.G[RIG[a1]['parent']]
        # Oberarm oder Oberschenkel: Richtung und die Beugeebene
        bend0=norm(np.cross(rest,low)); 
        R=between(P@rest,k-h)@P
        want=norm(np.cross(k-h,g-k)); have=R@bend0; ax=norm(k-h); have=norm(have-ax*(have@ax))
        ang=np.degrees(np.arctan2(np.cross(have,want)@ax,have@want))
        return k,g,ang,rest,low
    def leg(s,side,ankle,pole,toe,turn=0,up=UP):
        a,b_,c,d,f=['%s.%s'%(n,side) for n in('upperleg01','upperleg02','lowerleg01','lowerleg02','foot')]
        k,g,ang,rest,low=s.limb(a,b_,c,d,ankle,pole)
        h=s.pos(a)
        s.L=None; s.p[a]=[('mat',rest,k-h,ang)]; s.p[b_]=[]; s.p[c]=[('to',low,g-k)]; s._go2()
        s.p[f]=[('foot',norm(toe),norm(up))]; s._go2()
    def arm(s,side,wrist,pole,along,palm):
        """along: Richtung der Mittelhand, palm: wohin die Handfläche schaut"""
        a,b_,c,d,f=['%s.%s'%(n,side) for n in('upperarm01','upperarm02','lowerarm01','lowerarm02','wrist')]
        k,g,ang,rest,low=s.limb(a,b_,c,d,wrist,pole); h=s.pos(a)
        s.p[a]=[('mat',rest,k-h,ang)]; s.p[b_]=[]; s.p[c]=[('to',low,g-k)]; s.p[d]=[]; s._go2()
        H=s.hand(side); fr=lambda x,z:(lambda x,z:np.stack([x,np.cross(z,x),z],1))(norm(x),norm(z-norm(x)*(np.asarray(z)@norm(x))))
        want=fr(np.asarray(along,float),np.asarray(palm,float))@fr(*H).T
        G=s.b.G[d]; rel=want@G.T; ax=norm(g-k); v,t=axang(rel); q=2*np.arctan2(np.sin(t/2)*(v@ax),np.cos(t/2)); q=(q+np.pi)%(2*np.pi)-np.pi
        print('  Drehung Unterarm',side,round(np.degrees(q)))
        s.p[c]+= [('twist',np.degrees(q)*0.30)]; s.p[d]=[('twist',np.degrees(q)*0.40)]; s.p[f]=[('abs',want)]; s._go2()
    def hand(s,side):
        b=s.b; w=b.head['wrist.'+side]; m=b.tail['metacarpal2.'+side]; i=b.head['finger2-1.'+side]; e=b.head['finger5-1.'+side]
        al=norm((i+e)/2-w); n=norm(np.cross(i-w,e-w)); n=n if side=='R' else -n
        return al,-n if s._palm(side,n)<0 else n
    def _palm(s,side,n):
        b=s.b; return n@(b.tail['finger3-3.'+side]-b.head['finger3-1.'+side]-0*n)      # Finger sind in Ruhe leicht zur Handfläche gebeugt
    def fingers(s,side,curl,thumb=(0,0,0),spread=0):
        """curl: Beugung je Finger 2..5 als (Grundgelenk, Mitte, Spitze) in Grad"""
        al,pa=s.hand(side)
        for n,c in zip((2,3,4,5),curl):
            dr=norm(s.b.head['finger%d-2.%s'%(n,side)]-s.b.head['finger%d-1.%s'%(n,side)]); ax=norm(np.cross(dr,pa))
            for j in range(3): s.p['finger%d-%d.%s'%(n,j+1,side)]=[('bend',ax,c[j])]+([('bend',pa,(n-3.5)*spread*(1 if side=='L' else -1))] if j==0 else [])
        dr=norm(s.b.tail['finger1-3.'+side]-s.b.head['finger1-1.'+side]); ax=norm(np.cross(dr,pa)); ac=norm(np.cross(ax,dr))
        s.p['finger1-1.'+side]=[('bend',al,thumb[0]*(1 if side=='L' else -1)),('bend',ax,thumb[1])]
        s.p['finger1-2.'+side]=[('bend',ax,thumb[2])]; s.p['finger1-3.'+side]=[('bend',ax,thumb[2])]
        s._go2()
    _go2=lambda s:(setattr(s,'L',solve2(s.b,s.p)),s.b.place(s.L,1,s.move))
    _go=_go2
def solve2(b,pose):
    L={};G={}
    for n in b.order:
        p=RIG[n]['parent']; P=G[p] if p else np.eye(3); R=P.copy(); rest=b.tail[n]-b.head[n]
        for q in pose.get(n,[]):
            if q[0]=='aim': R=between(R@rest,q[1])@R
            elif q[0]=='turn': R=rot(q[1],np.radians(q[2]))@R
            elif q[0]=='twist': R=rot(R@rest,np.radians(q[1]))@R
            elif q[0]=='bend': R=R@rot(q[1],np.radians(q[2]))
            elif q[0]=='mat': R=rot(q[2],np.radians(q[3]))@between(R@q[1],q[2])@R
            elif q[0]=='to': R=between(R@q[1],q[2])@R
            elif q[0]=='abs': R=q[1]
            elif q[0]=='foot':
                t,u=q[1],q[2]; z=norm(t); y=norm(u-z*(u@z)); R=np.stack([np.cross(y,z),y,z],1)
        G[n]=R;L[n]=P.T@R
    return L
def thumb(s,side,out=0.013,which=2):
    """Daumen legt sich über Zeige- und Mittelfinger"""
    b=s.b; g=lambda n,e='head':b.at(n+'.'+side,getattr(b,e)[n+'.'+side])
    mid=lambda k:(g('finger%d-2'%k)+g('finger%d-2'%k,'tail'))/2
    c=(g('finger2-1')+g('finger2-2')+g('finger2-3')+g('finger2-3','tail'))/4; c5=(g('finger4-1')+g('finger4-2')+g('finger4-3')+g('finger4-3','tail'))/4; a=norm(c-c5)
    o=mid(2)-c; o=norm(o-a*(o@a)); goal=(mid(2)+mid(3))/2+o*out if which==2 else mid(2)+o*out
    n1,n2,n3=['finger1-%d.%s'%(i,side) for i in(1,2,3)]
    h=g('finger1-1'); s.p[n1]=[('to',b.tail[n1]-b.head[n1],norm(goal-h)*0.55+a*0.65)]; s.p[n2]=[]; s.p[n3]=[]; s._go2()
    l2=np.linalg.norm(b.head[n3]-b.head[n2]);l3=np.linalg.norm(b.tail[n3]-b.head[n3]); h=g('finger1-2'); d=goal-h; m=min(np.linalg.norm(d),(l2+l3)*0.985); u=norm(d); x=(l2*l2-l3*l3+m*m)/(2*m); y=np.sqrt(max(l2*l2-x*x,0)); q=norm(a*0.8+o*0.6); q=norm(q-u*(q@u)); k=h+u*x+q*y; e=h+u*m
    s.p[n2]=[('to',b.head[n3]-b.head[n2],k-h)]; s.p[n3]=[('to',b.tail[n3]-b.head[n3],e-k)]; s._go2()
Poser.thumb=thumb
