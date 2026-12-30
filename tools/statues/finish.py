"""Macht aus der feinen Figur das Spielmodell: verschmelzen, vereinfachen, UV, Normal Map und Farbe backen. python3 finish.py builder ordnername marble|bronze"""
import sys,pickle,json,time,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from look import *; import numpy as np
from kit import box,lathe,join,rot
which,name,kind=sys.argv[1:4]; SIDE=int(sys.argv[4]) if len(sys.argv)>4 else 2048; TRI=int(sys.argv[5]) if len(sys.argv)>5 else 26000
T0=time.time(); say=lambda *a:print(round(time.time()-T0),*a,flush=True)
S=pickle.load(open(WORK+'/%s_all.pkl'%which,'rb')); clear(); sc=bpy.context.scene
import plinth; S,place=plinth.stand(which,S)      # dreht und verkleinert auf den Sockel, ergänzt die Platte
def ev(o):
    dg=bpy.context.evaluated_depsgraph_get(); m=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); return m
def outward(v,f):
    """alle Flächen nach außen"""
    import bmesh
    m=bpy.data.meshes.new('t'); m.from_pydata([tuple(a) for a in v],[],[list(p) for p in f]); b=bmesh.new(); b.from_mesh(m); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(m); b.free(); g=[list(p.vertices) for p in m.polygons]; bpy.data.meshes.remove(m); return g
def active(o,*more):
    for x in bpy.context.selected_objects: x.select_set(False)
    for x in(o,*more): x.select_set(True)
    bpy.context.view_layer.objects.active=o
soft=[('body',*S['body'],1)]+[(n,v,f,0 if n.startswith('buckle') else 1) for n,v,f in S['soft']]
hi=[]
for n,v,f,sub in soft:
    if n!='body': f=outward(v,f)
    o=mesh(n,v,f)
    if sub: m=o.modifiers.new('s','SUBSURF'); m.levels=m.render_levels=sub; o.data=ev(o); o.modifiers.clear()
    hi.append(o)
active(*hi); bpy.ops.object.duplicate(); bpy.ops.object.join(); low=bpy.context.view_layer.objects.active
low.data.remesh_voxel_size=0.0036; low.data.remesh_voxel_adaptivity=0; bpy.ops.object.voxel_remesh(); say('verschmolzen',len(low.data.polygons))
import bmesh
bm=bmesh.new(); bm.from_mesh(low.data); seen=set(); parts=[]
for v in bm.verts:
    if v.index in seen: continue
    st=[v];seen.add(v.index);c=[]
    while st:
        a=st.pop();c.append(a)
        for e in a.link_edges:
            b=e.other_vert(a)
            if b.index not in seen: seen.add(b.index);st.append(b)
    parts.append(c)
parts.sort(key=len); kill=[v for c in parts[:-1] if len(c)<0.02*len(parts[-1]) for v in c]; say('Stücke',[len(c) for c in parts[-4:]]); bmesh.ops.delete(bm,geom=kill,context='VERTS'); bm.to_mesh(low.data); bm.free()
m=low.modifiers.new('sm','SMOOTH'); m.factor=0.5; m.iterations=2
hard=[(np.asarray(v),outward(v,f)) for v,f in S['hard']]; nh=sum(sum(len(p)-2 for p in f) for v,f in hard)
tris=2*len(low.data.polygons); c=np.array(S['head']); vg=low.vertex_groups.new(name='h')
for q in low.data.vertices:
    w=np.linalg.norm(np.array([q.co[0],q.co[2],-q.co[1]])-c)
    vg.add([q.index],0.12 if w<0.15 else 1.0,'REPLACE')
m=low.modifiers.new('d','DECIMATE'); m.vertex_group='h'; m.vertex_group_factor=1.0; m.ratio=max(TRI-nh,8000)/tris; low.data=ev(low); low.modifiers.clear(); say('vereinfacht',len(low.data.polygons),'dazu hart',nh)
hv,hf=join(hard); ho=mesh('hard',hv,hf); m=ho.modifiers.new('t','TRIANGULATE'); ho.data=ev(ho); ho.modifiers.clear()
hh=mesh('hardhi',hv,hf); hi.append(hh)
# harte Kanten bei Platte und Geräten
for o,a in((ho,0.62),(hh,0.62)): o.data.shade_smooth(); active(o); bpy.ops.object.shade_smooth_by_angle(angle=a) if hasattr(bpy.ops.object,'shade_smooth_by_angle') else None
low.data.shade_smooth(); active(low,ho); bpy.ops.object.join(); low=bpy.context.view_layer.objects.active; low.name=name
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=0.003,area_weight=0.6,scale_to_bounds=False)
import bmesh as BM
e=BM.from_edit_mesh(low.data); uvl=e.loops.layers.uv.active
for q in e.faces:      # das Gesicht bekommt doppelt so viele Bildpunkte
    m=q.calc_center_median(); near=np.linalg.norm(np.array([m[0],m[2],-m[1]])-np.array(S['head']))<0.145
    if near:
        for l in q.loops: l[uvl].uv*=1.9
BM.update_edit_mesh(low.data); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.seams_from_islands(); bpy.ops.uv.pack_islands(rotate=True,scale=True,margin=0.003); bpy.ops.object.mode_set(mode='OBJECT')
say('UV, Dreiecke',len(low.data.polygons))
# Material der feinen Figur: Stein oder Bronze mit Schmutz in den Falten
M=bpy.data.materials.new('hi'); M.use_nodes=True; nt=M.node_tree; N=nt.nodes; L=nt.links; N.clear()
def nd(t,**k):
    x=N.new(t); 
    for a,b in k.items(): setattr(x,a,b)
    return x
out=nd('ShaderNodeOutputMaterial'); em=nd('ShaderNodeEmission'); L.new(em.outputs[0],out.inputs[0])
ao=nd('ShaderNodeAmbientOcclusion',samples=8); ao.inputs['Distance'].default_value=0.05; ao2=nd('ShaderNodeAmbientOcclusion',samples=8); ao2.inputs['Distance'].default_value=0.35
tc=nd('ShaderNodeTexCoord')
def noise(s,d,dist=0.0):
    x=nd('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=s;x.inputs['Detail'].default_value=d;x.inputs['Distortion'].default_value=dist; L.new(tc.outputs['Object'],x.inputs['Vector']); return x.outputs[0]
def ma(op,a,b=None,c=None,cl=False):
    x=nd('ShaderNodeMath',operation=op,use_clamp=cl)
    for i,q in enumerate((a,b,c)):
        if q is None: continue
        if isinstance(q,(int,float)): x.inputs[i].default_value=q
        else: L.new(q,x.inputs[i])
    return x.outputs[0]
def mr(v,a,b,c=0.,d=1.):
    x=nd('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP'); L.new(v,x.inputs[0]); 
    for i,q in zip((1,2,3,4),(a,b,c,d)): x.inputs[i].default_value=q
    return x.outputs[0]
def mix(f,a,b):
    x=nd('ShaderNodeMix',data_type='RGBA'); L.new(f,x.inputs[0]) if not isinstance(f,(int,float)) else setattr(x.inputs[0],'default_value',f)
    for i,q in((6,a),(7,b)):
        if isinstance(q,tuple): x.inputs[i].default_value=(*q,1)
        else: L.new(q,x.inputs[i])
    return x.outputs[2]
A=ao.outputs['AO'];B=ao2.outputs['AO']; geo=nd('ShaderNodeNewGeometry'); up=nd('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Normal'],up.inputs[0]); up=up.outputs[2]
crease=mr(A,0.25,0.85,1.,0.); deep=mr(B,0.10,0.75,1.,0.); n1=noise(7,6,0.6); n2=noise(38,5); vein=ma('ABSOLUTE',ma('SUBTRACT',noise(2.6,7,2.2),0.5))
if kind=='marble':
    col=mix(mr(n1,0.3,0.7),(0.40,0.375,0.325),(0.505,0.475,0.42)); col=mix(ma('MULTIPLY',mr(vein,0.0,0.035,1.,0.),0.70),col,(0.33,0.31,0.27)); col=mix(ma('MULTIPLY',mr(n2,0.52,0.72),0.35),col,(0.30,0.265,0.21))
    dirt=ma('ADD',ma('MULTIPLY',crease,0.62),ma('MULTIPLY',deep,0.38),cl=True); dirt=ma('MULTIPLY',dirt,mr(n2,0.2,0.65,0.8,1.15)); dirt=ma('ADD',dirt,ma('MULTIPLY',ma('MULTIPLY',mr(up,0.55,1.),mr(n1,0.45,0.65)),0.16),cl=True); col=mix(ma('MULTIPLY',dirt,0.80),col,(0.205,0.165,0.115))
    rough=ma('ADD',ma('ADD',0.27,ma('MULTIPLY',n2,0.10)),ma('MULTIPLY',dirt,0.40),cl=True); metal=0.0
else:
    col=mix(mr(n1,0.3,0.7),(0.205,0.115,0.052),(0.30,0.175,0.082)); worn=ma('MULTIPLY',mr(A,0.93,1.0),mr(n2,0.35,0.6)); col=mix(ma('MULTIPLY',worn,0.45),col,(0.50,0.31,0.14))
    dirt=ma('ADD',ma('MULTIPLY',crease,0.75),ma('MULTIPLY',deep,0.40),cl=True); dirt=ma('MULTIPLY',dirt,mr(n1,0.25,0.6,0.5,1.)); drip=ma('MULTIPLY',ma('MULTIPLY',mr(up,0.35,0.95),mr(noise(14,6,1.0),0.48,0.66)),0.45); dirt=ma('ADD',dirt,drip,cl=True); col=mix(ma('MULTIPLY',dirt,0.85),col,(0.085,0.135,0.105))
    rough=ma('ADD',ma('ADD',0.30,ma('MULTIPLY',n2,0.12)),ma('MULTIPLY',dirt,0.36),cl=True); metal=ma('SUBTRACT',0.92,ma('MULTIPLY',dirt,0.80),cl=True)
occ=ma('MULTIPLY',mr(A,0.0,0.9,0.35,1.),mr(B,0.0,0.7,0.45,1.)); orm=nd('ShaderNodeCombineColor'); 
for i,q in enumerate((occ,rough,metal)):
    if isinstance(q,float): orm.inputs[i].default_value=q
    else: L.new(q,orm.inputs[i])
active(*hi); bpy.ops.object.join(); hi=[bpy.context.view_layer.objects.active]
for o in hi: o.data.materials.clear(); o.data.materials.append(M)
say('fein',len(hi[0].data.polygons))
lm=bpy.data.materials.new('low'); lm.use_nodes=True; low.data.materials.clear(); low.data.materials.append(lm); it=lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active=it
sc.render.engine='CYCLES'; sc.cycles.device='CPU'; b=sc.render.bake; b.use_selected_to_active=True; b.cage_extrusion=0.010; b.max_ray_distance=0.022; b.margin=12
w=bpy.data.worlds.new('w'); sc.world=w
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','models','deco',name); os.makedirs(OUT,exist_ok=True)
def bake(kind_,file,srgb,samples,q):
    im=bpy.data.images.new(file,SIDE,SIDE,float_buffer=False); im.colorspace_settings.name='sRGB' if srgb else 'Non-Color'; it.image=im; sc.cycles.samples=samples; active(low,*hi)
    bpy.ops.object.bake(type=kind_); im.filepath_raw=WORK+'/_%s_%s.png'%(name,file); im.file_format='PNG'; im.save(); say('gebacken',file)
    from PIL import Image; a=Image.open(im.filepath_raw).convert('RGB'); 
    if file=='orm': a=a.resize((SIDE//2,SIDE//2),Image.LANCZOS)
    a.save(OUT+'/%s_%s.webp'%(name,file),quality=q,method=6)
bake('NORMAL','nor_gl',False,1,90)
L.new(col,em.inputs[0]); bake('EMIT','diff',True,6,88)
L.new(orm.outputs[0],em.inputs[0]); bake('EMIT','orm',False,6,88)
# glTF: Punkte nach Normale und UV getrennt, z der Blender-Szene ist oben
me=low.data; me.calc_loop_triangles(); uv=me.uv_layers.active.data; nl=len(me.loops); P=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',P); P=P.reshape(-1,3); U=np.empty(nl*2,np.float32); uv.foreach_get('uv',U); U=U.reshape(-1,2); Q=np.empty(nl*3,np.float32); me.corner_normals.foreach_get('vector',Q); Q=Q.reshape(-1,3); I=np.empty(nl,np.int32); me.loops.foreach_get('vertex_index',I)
T=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get('loops',T); key=np.round(np.concatenate([P[I]*1e5,Q*500,U*1e5],1)).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1)
flip=lambda a:np.stack([a[:,0],a[:,2],-a[:,1]],1).astype(np.float32); p=flip(P[I][first]); n=flip(Q[first]); n/=np.linalg.norm(n,axis=1,keepdims=True); u=U[first].copy(); u[:,1]=1-u[:,1]; idx=inv[T].astype(np.uint32 if len(first)>65535 else np.uint16)
blobs=[p.tobytes(),n.tobytes(),u.astype(np.float32).tobytes(),idx.tobytes()]; views=[];o=0
for x in blobs: views.append({'buffer':0,'byteOffset':o,'byteLength':len(x)}); o+=len(x)
open(OUT+'/%s.bin'%name,'wb').write(b''.join(blobs)); im=lambda k:{'mimeType':'image/webp','name':'%s_%s'%(name,k),'uri':'%s_%s.webp'%(name,k)}
json.dump({'asset':{'version':'2.0','generator':'BuildIt tools/statues'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':name}],'materials':[{'name':name,'normalTexture':{'index':0},'occlusionTexture':{'index':2},'pbrMetallicRoughness':{'baseColorTexture':{'index':1},'metallicRoughnessTexture':{'index':2}}}],
 'meshes':[{'name':name,'primitives':[{'attributes':{'POSITION':0,'NORMAL':1,'TEXCOORD_0':2},'indices':3,'material':0}]}],'textures':[{'sampler':0,'source':i} for i in range(3)],'images':[im('nor_gl'),im('diff'),im('orm')],
 'accessors':[{'bufferView':0,'componentType':5126,'count':len(p),'type':'VEC3','min':p.min(0).tolist(),'max':p.max(0).tolist()},{'bufferView':1,'componentType':5126,'count':len(p),'type':'VEC3'},{'bufferView':2,'componentType':5126,'count':len(p),'type':'VEC2'},{'bufferView':3,'componentType':5125 if idx.dtype==np.uint32 else 5123,'count':len(idx),'type':'SCALAR'}],
 'bufferViews':views,'samplers':[{'magFilter':9729,'minFilter':9987}],'buffers':[{'uri':name+'.bin','byteLength':o}]},open(OUT+'/%s.gltf'%name,'w'),separators=(',',':'))
say('fertig',len(idx)//3,'Dreiecke',len(p),'Punkte',p.min(0),p.max(0),sum(os.path.getsize(OUT+'/'+f) for f in os.listdir(OUT) if not f.endswith('.import'))//1024,'KB')
