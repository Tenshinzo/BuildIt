"""Stoff: Hemd, Hose, Rock aus den Hilfsflächen von MakeHuman, in Blender auf den bewegten Körper fallen lassen."""
from look import *; from pose import *
FR=46; SET=20
def bl(v): v=np.asarray(v); return np.stack([v[:,0],-v[:,2],v[:,1]],1)
def un(v): return np.stack([v[:,0],v[:,2],-v[:,1]],1)
def normals(v,f):
    n=np.zeros_like(v)
    for p in f:
        a=np.cross(v[p[1]]-v[p[0]],v[p[-1]]-v[p[0]]); 
        for i in p: n[i]+=a
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
def subdiv(v,f,W,n):
    """glatt unterteilen, Gewichte wandern mit"""
    for _ in range(n):
        e={};V=[];w=[];N=len(v);ec={}
        for p in f:
            for a,b in zip(p,p[1:]+p[:1]): ec.setdefault((min(a,b),max(a,b)),[]).append(p)
        c=N; out=[];
        ek={k:N+i for i,k in enumerate(ec)}; fk0=N+len(ek)
        fp=np.array([v[p].mean(0) for p in f]); fw=np.array([W[p].mean(0) for p in f])
        fi={id(p):i for i,p in enumerate(f)}
        ea=np.array(list(ec)); em=(v[ea[:,0]]+v[ea[:,1]])/2; ew=(W[ea[:,0]]+W[ea[:,1]])/2
        ep=em.copy(); bd=np.array([len(q)==1 for q in ec.values()])
        for i,q in enumerate(ec.values()):
            if len(q)==2: ep[i]=(em[i]*2+fp[fi[id(q[0])]]+fp[fi[id(q[1])]])/4
        # Catmull-Clark für die alten Ecken
        F=np.zeros_like(v);R=np.zeros_like(v);k=np.zeros(N);kf=np.zeros(N);B=np.zeros_like(v);bk=np.zeros(N)
        for i,p in enumerate(f):
            for a in p: F[a]+=fp[i];kf[a]+=1
        for i,(a,b) in enumerate(ea):
            for a_ in(a,b): R[a_]+=em[i];k[a_]+=1
            if bd[i]:
                for a_ in(a,b): B[a_]+=em[i];bk[a_]+=1
        n_=np.maximum(k,1)[:,None]; vv=(F/np.maximum(kf,1)[:,None]+2*R/n_+(n_-3)*v)/n_
        q=bk>0; vv[q]=(v[q]+B[q]/np.maximum(bk[q],1)[:,None])/2
        out=[]
        for i,p in enumerate(f):
            m=len(p)
            for j in range(m):
                a=p[j];b=p[(j+1)%m];z=p[j-1]
                out.append([a,ek[(min(a,b),max(a,b))],fk0+i,ek[(min(a,z),max(a,z))]])
        v=np.concatenate([vv,ep,fp]);W=np.concatenate([W,ew,fw]);f=out
    return v,f,W
def pick(b,group,test,sub):
    """Ausschnitt einer Hilfsfläche. test(ecke, gewichte je knochen) -> bool"""
    v,f,u=compact(b.v,GROUPS[group]); W=b.W[u]
    ok=np.array([test(v[i],W[i]) for i in range(len(v))]); f=[p for p in f if all(ok[i] for i in p)]
    v2,f,u2=compact(v,f); return subdiv(v2,f,W[u2],sub)
class Skin:
    """b.place für beliebige Punkte mit Gewichten"""
    def __init__(s,b,v,W): s.b,s.v,s.W=b,v,W
    def at(s,L,t,move):
        b=s.b; keep=(b.v,b.W); b.v,b.W=s.v,s.W
        try: return b.place(L,t,move)
        finally: b.v,b.W=keep
def animate(o,skin,L,move,steps=12,fr=FR):
    o.shape_key_add(name='0'); k=o.data.shape_keys
    for i in range(1,steps+1):
        t=i/steps; e=t*t*(3-2*t); x=bl(skin.at(L,e,move)); s=o.shape_key_add(name=str(i)); s.data.foreach_set('co',x.ravel()); s.slider_max=1
        for q,val in((i-1,0),(i,1),(i+1,0 if i<steps else 1)):
            s.value=val; s.keyframe_insert('value',frame=1+q*fr/steps)
    for l in k.animation_data.action.layers if hasattr(k.animation_data.action,'layers') else []:
        for st in l.strips:
            for cb in st.channelbags:
                for fc in cb.fcurves:
                    for kp in fc.keyframe_points: kp.interpolation='LINEAR'
def simulate(b,p,garments,wind=None,inflate=0.004,settle=SET):
    """garments: {name: (v,f,W,pin 0..1 je Ecke,einstellungen)} -> {name: punkte}"""
    clear(); sc=bpy.context.scene; sc.frame_start=1; sc.frame_end=FR+settle
    v,f,u=compact(b.v,[q for q in GROUPS['body']]); W=b.W[u]
    for g in ('helper-tights',):      # geschlossener, glatter Körper unter dem Stoff
        pass
    n=normals(v,f); body=mesh('body',v+n*inflate,f); animate(body,Skin(b,v+n*inflate,W),p.L,p.move)
    c=body.modifiers.new('c','COLLISION'); body.collision.thickness_outer=0.004; body.collision.cloth_friction=8; body.collision.damping=0.4
    if wind:
        bpy.ops.object.effector_add(type='WIND'); w=bpy.context.object; w.rotation_euler=__import__('mathutils').Vector((wind[0][0],-wind[0][2],wind[0][1])).to_track_quat('Z','Y').to_euler(); w.field.strength=wind[1]; w.field.noise=wind[2]; w.field.flow=0
    obs={}
    for name,(gv,gf,gW,pin,o_) in garments.items():
        o=mesh(name,gv,gf); animate(o,Skin(b,gv,gW),p.L,p.move)
        vg=o.vertex_groups.new(name='pin')
        for i,q in enumerate(pin):
            if q>0: vg.add([i],float(q),'REPLACE')
        m=o.modifiers.new('cloth','CLOTH'); s=m.settings; s.vertex_group_mass='pin'; s.quality=o_.get('q',7); s.mass=o_.get('mass',0.25); s.pin_stiffness=1
        s.tension_stiffness=o_.get('ten',18); s.compression_stiffness=o_.get('ten',18); s.shear_stiffness=6; s.bending_stiffness=o_.get('bend',0.25); s.bending_model='ANGULAR'
        s.shrink_min=o_.get('shrink',-0.08); s.air_damping=o_.get('air',1.0); s.time_scale=o_.get('time',1.0)
        s.effector_weights.gravity=o_.get('grav',1.0)
        c=m.collision_settings; c.distance_min=0.004; c.collision_quality=3; c.use_self_collision=o_.get('self',True); c.self_distance_min=0.0035
        m.point_cache.frame_start=1; m.point_cache.frame_end=FR+settle; obs[name]=o
    t0=__import__('time').time()
    for fr in range(1,FR+settle+1):
        if fr%10==0: print('Bild',fr,round(__import__('time').time()-t0),flush=True)
        sc.frame_set(fr); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); [o.evaluated_get(dg).data.vertices for o in obs.values()]
    out={}
    for name,o in obs.items():
        e=o.evaluated_get(dg).data; a=np.empty(len(e.vertices)*3); e.vertices.foreach_get('co',a); out[name]=un(a.reshape(-1,3))
    return out
