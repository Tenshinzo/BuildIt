"""Exportiert die geöffnete .blend-Datei als .glb für das Spiel. Verändert die .blend-Datei nie.

blender -b blender/Werkzeuge/Powerdrill.blend --python tools/blender/export.py -- models/tools/Powerdrill.glb

Modifier werden angewendet und alle Teile mit demselben Material zusammengefasst, damit das Spiel wenig
Zeichenaufrufe braucht. Was unter dem Leerobjekt "Dreht" hängt, bleibt ein eigener, beweglicher Teil.
Figur, Werkbank und Lager bestehen aus vielen Teilen: Jedes oberste Leerobjekt ist ein Gelenk, was daran hängt, wird ein Teil.
Objekte, die im Rendern ausgeblendet sind (Kamera-Symbol im Outliner), kommen nicht mit.
"""
import bpy, os, sys
from mathutils import Matrix, Vector

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
scene = bpy.context.scene
fails, hints = [], []
grip = scene.objects.get("Griff")
spin = scene.objects.get("Dreht")
figure = os.path.basename(os.path.dirname(out)) != "tools"       # Figur, Werkbank und Lager bestehen aus benannten Teilen
if grip is None and not figure:
    fails.append('Das Leerobjekt "Griff" fehlt. Es sagt dem Spiel, wo die Hand zufasst.')


def below(o, root):
    while o:
        if o == root:
            return True
        o = o.parent
    return False


def joint(o):
    while o.parent:
        o = o.parent
    return o if o.type == "EMPTY" else None


# Mit dem Auge Ausgeblendetes kommt mit, dafür muss Blender es erst wieder berechnen.
def show(layer):
    layer.hide_viewport = layer.exclude = layer.collection.hide_viewport = False
    for child in layer.children:
        show(child)


for child in bpy.context.view_layer.layer_collection.children:
    show(child)
for o in scene.objects:
    o.hide_viewport = False
    o.hide_set(False)
bpy.context.view_layer.update()


def left_out(o):
    return o.hide_render or all(c.hide_render for c in o.users_collection)


graph = bpy.context.evaluated_depsgraph_get()
groups = {}
low, high = Vector((1e9,) * 3), Vector((-1e9,) * 3)
for o in scene.objects:
    if o.type not in {"MESH", "CURVE", "SURFACE", "FONT", "META"} or left_out(o):
        continue
    mesh = bpy.data.meshes.new_from_object(o.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    if not mesh.polygons:
        continue
    mesh.transform(o.matrix_world)
    if o.matrix_world.determinant() < 0:
        mesh.flip_normals()
    if not mesh.materials or None in list(mesh.materials):
        hints.append('"%s" hat kein Material und wird grau.' % o.name)
    for v in mesh.vertices:
        low = Vector(map(min, low, v.co))
        high = Vector(map(max, high, v.co))
    if figure:
        if joint(o) is None:
            fails.append('"%s" hängt an keinem Gelenk (Leerobjekt).' % o.name)
            continue
        groups.setdefault(joint(o), []).append((o, mesh))
    else:
        groups.setdefault(below(o, spin) if spin else False, []).append((o, mesh))
if not groups:
    fails.append("In der Datei ist kein sichtbares Teil.")
elif not figure:
    size = max(high - low)
    if size > 1.2 or size < 0.05:
        fails.append("Das Modell ist %.3f m groß. Ein Werkzeug sollte 0,1 bis 0,8 m haben." % size)
if fails:
    print("\n".join("FEHLER: " + f for f in fails))
    sys.stdout.flush()
    os._exit(1)

at = grip.matrix_world.copy() if grip else None
hub = spin.matrix_world.translation.copy() if spin else None
stage = bpy.data.scenes.new("Export")
bpy.context.window.scene = stage


def add(name, matrix):
    e = bpy.data.objects.new(name, None)
    e.matrix_world = matrix
    stage.collection.objects.link(e)
    return e


joints = {}
if figure:
    for g in groups:
        joints[g] = (g.name, g.matrix_world.inverted())
        g.name = "alt_" + g.name
else:
    grip.name = "alt_Griff"
    add("Griff", Matrix.LocRotScale(at.translation, at.to_quaternion(), None))
mover = None
if spin:
    spin.name = "alt_Dreht"
    mover = add("Dreht", Matrix.Translation(hub))
tris = 0
for moving, parts in groups.items():
    objects = []
    for o, mesh in parts:
        n = bpy.data.objects.new("Beweglich" if moving else "Fest", mesh)
        stage.collection.objects.link(n)
        objects.append(n)
    bpy.ops.object.select_all(action="DESELECT")
    for n in objects:
        n.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    whole = bpy.context.view_layer.objects.active
    if figure:
        whole.data.transform(joints[moving][1])
        whole.name = whole.data.name = joints[moving][0]
    elif moving and mover:
        whole.data.transform(Matrix.Translation(-hub))
        whole.parent = mover
    whole.data.calc_loop_triangles()
    tris += len(whole.data.loop_triangles)
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_active_scene=True, export_yup=True, export_apply=False,
    export_animations=False, export_cameras=False, export_lights=False, export_extras=False)
for h in hints:
    print("HINWEIS: " + h)
if tris > (250000 if figure else 120000):
    print("HINWEIS: %d Dreiecke sind viel. Weniger Stufen im Modifier \"Glatt\" helfen." % tris)
print("FERTIG: %s, %d Dreiecke, %d x %d x %d mm" % (os.path.basename(out), tris, *[round(v * 1000) for v in high - low]))
