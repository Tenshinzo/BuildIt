"""Backt Poly-Haven-Tannen zu Bildern rundum (scripts/world.gd, shaders/tree.gdshader): je Baum acht Ansichten, 4 x 2 Felder zu 512 x 1024.
python3 -I bake_trees.py <Ordner> <Zwischenordner> 0..3    einen Baum rendern, etwa eine Minute
python3 -I bake_trees.py <Ordner> <Zwischenordner> pack    alle zu textures/trees packen und die Maße ausgeben
Im Ordner liegen f (fir_tree_01) und s (fir_sapling_medium) als glTF mit textures/, dazu twig_alpha.png. Braucht bpy, numpy, pillow, OpenEXR."""
import glob, json, os, sys
import numpy as np
SRC, WORK, WHAT = sys.argv[1:4]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "trees")
TREES = [("f", 0, 7.2, 19.1), ("f", 1, 6.5, 14.2), ("s", 0, 5.6, 9.0), ("s", 1, 4.7, 8.0)]      # Ordner, Netz, Breite, Höhe in Metern
W, H = 512, 1024


def tree(nr):
    import bpy
    folder, mesh, wide, high = TREES[nr]
    d = os.path.join(SRC, folder)
    g = json.load(open(glob.glob(d + "/*.gltf")[0]))
    raw = np.memmap(os.path.join(d, g["buffers"][0]["uri"]), np.uint8, "r")

    def get(i):
        a = g["accessors"][i]; b = g["bufferViews"][a["bufferView"]]
        t = {5125: np.uint32, 5123: np.uint16, 5126: np.float32}[a["componentType"]]; n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        o = b.get("byteOffset", 0) + a.get("byteOffset", 0)
        assert b.get("byteStride", 0) in (0, n * t().itemsize)
        return np.frombuffer(raw[o:o + a["count"] * n * t().itemsize].tobytes(), t).reshape(-1, n)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for p in g["meshes"][mesh]["primitives"]:
        v = get(p["attributes"]["POSITION"]); n = get(p["attributes"]["NORMAL"]); uv = get(p["attributes"]["TEXCOORD_0"]); f = get(p["indices"]).reshape(-1)
        me = bpy.data.meshes.new("m")
        me.vertices.add(len(v)); me.vertices.foreach_set("co", np.column_stack([v[:, 0], -v[:, 2], v[:, 1]]).ravel())
        me.loops.add(len(f)); me.loops.foreach_set("vertex_index", f.astype(np.int32))
        me.polygons.add(len(f) // 3); me.polygons.foreach_set("loop_start", np.arange(0, len(f), 3, dtype=np.int32))
        u = me.uv_layers.new(name="u"); q = uv[f].copy(); q[:, 1] = 1.0 - q[:, 1]; u.data.foreach_set("uv", q.ravel())
        me.update(); me.polygons.foreach_set("use_smooth", np.ones(len(f) // 3, bool))
        mat = g["materials"][p["material"]]; twig = "twig" in mat["name"]
        m = bpy.data.materials.new(mat["name"]); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
        out = t.nodes.new("ShaderNodeOutputMaterial"); dif = t.nodes.new("ShaderNodeBsdfDiffuse")

        def image(info, data):
            i = g["images"][g["textures"][info["index"]]["source"]]["uri"]
            x = t.nodes.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(os.path.join(d, i))
            if data: x.image.colorspace_settings.name = "Non-Color"
            k = info.get("extensions", {}).get("KHR_texture_transform")
            if k:
                c = t.nodes.new("ShaderNodeTexCoord"); s = t.nodes.new("ShaderNodeMapping"); sx, sy = k["scale"]; ox, oy = k["offset"]
                s.inputs["Scale"].default_value = (sx, sy, 1); s.inputs["Location"].default_value = (ox, 1 - oy - sy, 0)
                t.links.new(c.outputs["UV"], s.inputs["Vector"]); t.links.new(s.outputs["Vector"], x.inputs["Vector"])
            return x
        t.links.new(image(mat["pbrMetallicRoughness"]["baseColorTexture"], False).outputs["Color"], dif.inputs["Color"])
        if twig:
            a = t.nodes.new("ShaderNodeTexImage"); a.image = bpy.data.images.load(os.path.join(d, "twig_alpha.png")); a.image.colorspace_settings.name = "Non-Color"
            mix = t.nodes.new("ShaderNodeMixShader"); tr = t.nodes.new("ShaderNodeBsdfTransparent")
            t.links.new(a.outputs["Color"], mix.inputs[0]); t.links.new(tr.outputs[0], mix.inputs[1]); t.links.new(dif.outputs[0], mix.inputs[2]); t.links.new(mix.outputs[0], out.inputs[0])
        else:
            t.links.new(dif.outputs[0], out.inputs[0])
        me.materials.append(m); o = bpy.data.objects.new("o", me); sc.collection.objects.link(o)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = high; cam.data.clip_end = 100
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.cycles.transparent_max_bounces = 48; sc.cycles.max_bounces = 0
    sc.render.film_transparent = True; sc.render.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = W, H; sc.render.resolution_percentage = 100
    r = H / high; sc.render.pixel_aspect_x = 1.0; sc.render.pixel_aspect_y = 1.0
    if W / wide >= r:      # Feld nicht quadratisch in Metern: Bildpunkte entsprechend strecken
        sc.render.pixel_aspect_y = (W / wide) / r
    else:
        sc.render.pixel_aspect_x = r / (W / wide)
    cam.data.sensor_fit = "VERTICAL"
    w = bpy.data.worlds.new("w"); sc.world = w; w.light_settings.distance = 2.5
    l = bpy.context.view_layer; l.use_pass_normal = True; l.use_pass_diffuse_color = True; l.use_pass_ambient_occlusion = True
    sc.render.image_settings.media_type = "MULTI_LAYER_IMAGE"; sc.render.image_settings.file_format = "OPEN_EXR_MULTILAYER"
    from mathutils import Matrix
    for i in range(8):
        a = i * np.pi / 4      # Blick von (sin a, cos a) in x, z des Spiels, das ist (sin a, -cos a) in Blender
        x = np.array([np.cos(a), np.sin(a), 0]); z = np.array([np.sin(a), -np.cos(a), 0])
        cam.matrix_world = Matrix([[x[0], 0, z[0], z[0] * 40], [x[1], 0, z[1], z[1] * 40], [0, 1, 0, high * 0.5 - 0.1], [0, 0, 0, 1]])
        sc.render.filepath = os.path.join(WORK, "t%d_%d.exr" % (nr, i)); bpy.ops.render.render(write_still=True); print("Ansicht", nr, i, flush=True)


def pack():
    import OpenEXR
    from PIL import Image
    os.makedirs(OUT, exist_ok=True)
    big = [np.zeros((H * 2 * len(TREES), W * 4, 4), np.uint8) for _ in range(2)]
    for nr in range(len(TREES)):
        for i in range(8):
            ch = {n: c for part in OpenEXR.File(os.path.join(WORK, "t%d_%d.exr" % (nr, i)), separate_channels=True).parts for n, c in part.channels.items()}
            pick = lambda *e: np.dstack([next(c.pixels for n, c in ch.items() if n.endswith(k)) for k in e]).astype(np.float32)
            al = np.clip(pick("Combined.A"), 0, 1); k = np.maximum(al, 1e-3)
            col = pick("Diffuse Color.R", "Diffuse Color.G", "Diffuse Color.B") / k; ao = np.clip(pick("Ambient Occlusion.R") / k, 0, 1); n = pick("Normal.X", "Normal.Y", "Normal.Z")
            a = i * np.pi / 4; x = np.array([np.cos(a), np.sin(a), 0]); z = np.array([np.sin(a), -np.cos(a), 0])
            n = np.dstack([n @ x, n[..., 2], n @ z]); n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-3)
            solid = al[..., 0] > 0.3
            for _ in range(12):      # Ränder auffüllen, damit die kleinen Stufen nicht dunkel werden
                s = np.zeros_like(col); sn = np.zeros_like(n); so = np.zeros_like(ao); c = np.zeros(solid.shape, np.float32)
                for d in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                    m = np.roll(solid, d, (0, 1)); s += np.roll(col, d, (0, 1)) * m[..., None]; sn += np.roll(n, d, (0, 1)) * m[..., None]; so += np.roll(ao, d, (0, 1)) * m[..., None]; c += m
                new = ~solid & (c > 0); q = np.maximum(c, 1)[..., None]
                col[new] = (s / q)[new]; n[new] = (sn / q)[new]; ao[new] = (so / q)[new]; solid |= new
            mean = col[al[..., 0] > 0.5].mean(0); col[~solid] = mean; n[~solid] = (0, 0, 1); ao[~solid] = 0.7
            srgb = np.where(col < 0.0031308, col * 12.92, 1.055 * np.maximum(col, 1e-6) ** (1 / 2.4) - 0.055)
            y = nr * 2 * H + i // 4 * H; o = i % 4 * W
            big[0][y:y + H, o:o + W] = np.clip(np.dstack([srgb, al]) * 255 + 0.5, 0, 255)
            big[1][y:y + H, o:o + W] = np.clip(np.dstack([n[..., :2] * 0.5 + 0.5, ao, np.ones_like(ao)]) * 255 + 0.5, 0, 255)
        print("Baum", nr, "Breite %.2f Höhe %.2f, Farbe" % TREES[nr][2:], mean.round(3))
    Image.fromarray(big[0], "RGBA").save(OUT + "/firs_c.webp", quality=88, method=4, exact=True)
    Image.fromarray(big[1][..., :3], "RGB").save(OUT + "/firs_n.webp", quality=90, method=4)
    print([os.path.getsize(OUT + f) // 1024 for f in ("/firs_c.webp", "/firs_n.webp")], "KB")


os.makedirs(WORK, exist_ok=True)
pack() if WHAT == "pack" else tree(int(WHAT))
