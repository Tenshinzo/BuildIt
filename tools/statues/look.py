"""Schnelles Vorschaubild aus (Punkte, Flächen, Farbe)"""
import bpy, numpy as np, math, os
WORK=os.environ.get('STATUE_WORK','/tmp/statues'); os.makedirs(WORK,exist_ok=True)      # Zwischenstände
def mesh(name,v,f,smooth=True):
    v=np.asarray(v); m=bpy.data.meshes.new(name); m.from_pydata([(a[0],-a[2],a[1]) for a in v],[],[list(p) for p in f]); m.update()
    if smooth: m.shade_smooth()
    o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); return o
def clay(c=(0.78,0.76,0.72)):
    m=bpy.data.materials.new('clay'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=0.5; return m
def shots(out,views,size=(480,720),samples=24,mat=None,objs=None):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=samples; s.cycles.use_denoising=True; s.cycles.device='CPU'
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.55,0.62,0.72,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.55
    l=bpy.data.lights.new('sun','SUN'); l.energy=3.2; l.angle=0.05; lo=bpy.data.objects.new('sun',l); lo.rotation_euler=(math.radians(48),0,math.radians(38)); s.collection.objects.link(lo)
    c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); s.collection.objects.link(co); s.camera=co
    s.render.resolution_x,s.render.resolution_y=size; s.view_settings.view_transform='AgX'
    from mathutils import Vector
    from PIL import Image
    ims=[]
    for i,(frm,to,fov) in enumerate(views):
        f=Vector((frm[0],-frm[2],frm[1]));t=Vector((to[0],-to[2],to[1])); co.location=f; co.rotation_euler=(t-f).to_track_quat('-Z','Y').to_euler(); c.angle=math.radians(fov)
        s.render.filepath=WORK+'/_v%d_%d.png'%(__import__('os').getpid(),i); bpy.ops.render.render(write_still=True); ims.append(Image.open(s.render.filepath).convert('RGB'))
    W=Image.new('RGB',(size[0]*len(ims),size[1]))
    for i,a in enumerate(ims): W.paste(a,(i*size[0],0))
    W.save(out)
def clear(): bpy.ops.wm.read_factory_settings(use_empty=True)
