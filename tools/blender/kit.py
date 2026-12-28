"""Bausteine fuer die Modelle: Kasten, Drehkoerper, Querschnitte, Rohre. Alles in Spielachsen, y ist oben."""
import bpy, math
from mathutils import Vector, Matrix
def G(p): return Vector((p[0], -p[2], p[1]))      # Spiel -> Blender
MATS={}
def lin(c): return c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
DEF={ # Name: Farbe sRGB, metallisch, rau, Leuchten
 'Spiel_Eiche':((.42,.25,.13),0,.5,0),'Spiel_Messing':((.86,.60,.27),.85,.26,0),
 'Spiel_Stahl_dunkel':((.30,.31,.335),.85,.36,0),'Spiel_Stahl_hell':((.74,.75,.77),.85,.20,0),
 'Spiel_Saegeblatt':((.66,.67,.69),.85,.33,0),
 'Gummi':((.05,.052,.060),0,.68,0),'Kunststoff_dunkel':((.10,.105,.12),0,.42,0),
 'Gehaeuse_blau':((.10,.43,.74),0,.34,0),'Gehaeuse_orange':((.82,.38,.06),0,.34,0),'Gehaeuse_violett':((.50,.21,.70),0,.34,0),
 'Ring_blau':((.11,.43,.70),0,.55,0),'Ring_orange':((.80,.40,.08),0,.55,0),'Ring_violett':((.59,.24,.80),0,.55,0),
 'Gehaeuse_weiss':((.86,.88,.90),0,.30,0),'Glut_blau':((.08,.55,1.0),0,.3,2.2),'Glut_orange':((1.0,.30,.04),0,.3,2.2),'Glut_violett':((.58,.20,1.0),0,.3,2.2),'Laserstrahl':((1.0,.16,.04),0,.3,7.0),
 'LED_gruen':((.35,1.0,.45),0,.4,3.0),'LED_weiss':((1.0,.95,.85),0,.4,2.0)}
def mat(n):
    if n in MATS: return MATS[n]
    c,me,ro,em=DEF[n]
    m=bpy.data.materials.get(n) or bpy.data.materials.new(n)
    m.use_fake_user=False
    try: m.use_nodes=True
    except Exception: pass
    b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    col=[lin(x) for x in c]+[1]
    b.inputs['Base Color'].default_value=col; b.inputs['Metallic'].default_value=me; b.inputs['Roughness'].default_value=ro
    if em: b.inputs['Emission Color'].default_value=col; b.inputs['Emission Strength'].default_value=em
    m.diffuse_color=col; m.metallic=me; m.roughness=ro
    MATS[n]=m; return m
class Tool:
    def __init__(s, frame=lambda a,d,x:(a,d,x)):
        s.f=frame; s.parent=None; s.objs=[]
        bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
        sc=bpy.context.scene; sc.unit_settings.system='METRIC'; sc.unit_settings.length_unit='MILLIMETERS'
    def P(s,p): return G(s.f(*p))
    def D(s,p): return (s.P(p)-s.P((0,0,0)))
    def empty(s,name,at,axis=None,kind='SINGLE_ARROW',size=.06):
        e=bpy.data.objects.new(name,None); e.empty_display_type=kind; e.empty_display_size=size
        bpy.context.collection.objects.link(e); e.location=s.P(at)
        if axis: e.rotation_mode='QUATERNION'; e.rotation_quaternion=s.D(axis).normalized().to_track_quat('Z','Y'); e.rotation_mode='XYZ'
        return e
    def spin(s,at=(0,0,0)):
        s.piv=s.empty('Dreht',at,kind='PLAIN_AXES',size=.04); return s.piv
    def add(s,name,vs,fs,m,sub=0,bevel=0,seg=3,smooth=40,spin=False):
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.validate()
        import bmesh
        bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
        if bm.calc_volume(signed=True)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)
        bm.to_mesh(me); bm.free()
        me.polygons.foreach_set('use_smooth',[smooth>0]*len(me.polygons))
        if smooth and not sub and not bevel: me.set_sharp_from_angle(angle=math.radians(smooth))
        o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); me.materials.append(mat(m))
        # Ursprung in die Mitte des Teils
        c=sum((v.co for v in me.vertices),Vector())/len(me.vertices); me.transform(Matrix.Translation(-c)); o.location=c
        if bevel:
            b=o.modifiers.new('Rundung','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=math.radians(35); b.harden_normals=True
        if sub:
            q=o.modifiers.new('Glatt','SUBSURF'); q.levels=q.render_levels=sub
        if spin:
            o.parent=s.piv; o.matrix_parent_inverse=Matrix.Translation(-s.piv.location)
        s.objs.append(o); return o
    def box(s,name,c,size,m,r=.003,seg=3,tilt=0,**k):
        """tilt dreht um die Querachse"""
        vs=[]; h=[x/2 for x in size]; ct,st=math.cos(tilt),math.sin(tilt)
        for i in (-1,1):
            for j in (-1,1):
                for l in (-1,1):
                    a,d=i*h[0],j*h[1]; vs.append(s.P((c[0]+a*ct-d*st,c[1]+a*st+d*ct,c[2]+l*h[2])))
        return s.add(name,vs,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],m,bevel=min(r,min(h)*.95),seg=seg,**k)
    def lathe(s,name,pr,m,at=(0,0,0),axis='a',sides=48,r=.0012,**k):
        """pr: (Radius, Laenge) entlang axis; Kanten bekommen eine kleine Rundung"""
        q=[]
        for i,p in enumerate(pr):
            p=Vector(p)
            if 0<i<len(pr)-1 and r:
                a=Vector(pr[i-1])-p; b=Vector(pr[i+1])-p
                if a.length>1e-6 and b.length>1e-6 and a.angle(b)<math.radians(155):
                    w=min(r,a.length*.45,b.length*.45); A=p+a.normalized()*w; B=p+b.normalized()*w
                    for t in (0,.33,.67,1): q.append(A.lerp(p,t).lerp(p.lerp(B,t),t))
                    continue
            q.append(p)
        vs=[];fs=[]
        for p in q:
            for i in range(sides):
                t=math.tau*i/sides; u,v=math.cos(t)*p[0],math.sin(t)*p[0]
                o={'a':(p[1],u,v),'d':(u,p[1],v),'x':(u,v,p[1])}[axis]
                vs.append(s.P([at[n]+o[n] for n in range(3)]))
        for j in range(len(q)-1):
            for i in range(sides): a=j*sides+i; b=j*sides+(i+1)%sides; fs.append((a,b,b+sides,a+sides))
        if abs(pr[0][0]-pr[-1][0])<1e-6 and pr[0][0]>1e-5:      # offener Ring statt Deckel
            z=(len(q)-1)*sides
            for i in range(sides): fs.append((z+i,z+(i+1)%sides,(i+1)%sides,i))
        else:
            for j in (0,len(q)-1):
                if q[j][0]>1e-5: fs.append(tuple(j*sides+i for i in range(sides)))
        return s.add(name,vs,fs,m,smooth=k.pop('smooth',32),**k)
    def loft(s,name,secs,m,n=20,sub=1,**k):
        """secs: (Mitte(a,d,x), Achse u, Achse v, halbe Breite u, halbe Breite v, Eckigkeit)"""
        vs=[];fs=[]
        first,last=secs[0],secs[-1]
        def ring(c,U,V,hu,hv,e,k=1.0):
            for i in range(n):
                t=math.tau*(i+.5)/n; cu,cv=math.cos(t),math.sin(t)
                u=math.copysign(abs(cu)**(2/e),cu)*hu*k; v=math.copysign(abs(cv)**(2/e),cv)*hv*k
                vs.append(s.P([c[q]+U[q]*u+V[q]*v for q in range(3)]))
        rows=[(first,.55)]+[(x,1) for x in secs]+[(last,.55)]
        for x,k2 in rows: ring(*x,k2)
        for j in range(len(rows)-1):
            for i in range(n): a=j*n+i; b=j*n+(i+1)%n; fs.append((a,b,b+n,a+n))
        fs.append(tuple(range(n))); fs.append(tuple((len(rows)-1)*n+i for i in range(n)))
        return s.add(name,vs,fs,m,sub=sub,**k)
    def sweep(s,name,pts,hu,hv,m,e=2.6,side=(0,0,1),closed=False,steps=5,flare=None,**k):
        """Griffbuegel: rundes Rechteck entlang eines weichen Pfads in der Ebene quer zu side"""
        P=[Vector(p) for p in pts]; path=[]
        N=len(P)
        for i in range(N-1):
            a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,N-1)]
            for q in range(steps):
                t=q/steps; path.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
        path.append(P[-1]); S=Vector(side); secs=[]
        for i,p in enumerate(path):
            T=(path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized(); U=T.cross(S).normalized()
            g=flare(i/(len(path)-1)) if flare else 1
            secs.append((p,U,S,hu*g,hv*g,e))
        return s.loft(name,secs,m,**k)
    def screw(s,at,axis='x',sign=1,r=.0035):
        s.lathe('Gehaeuseschraube',[(0,-.002*sign),(r,-.002*sign),(r,.0008*sign),(r*.55,.0012*sign),(r*.5,-.0002*sign),(0,-.0002*sign)],'Spiel_Stahl_dunkel',at,axis,20,.0004)
    def save(s,path,grip,axis):
        s.empty('Griff',grip,axis)
        for ob in s.objs: ob.select_set(False)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=path,compress=True)
