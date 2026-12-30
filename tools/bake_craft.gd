extends SceneTree
## Backt die Modelle aus scripts/craft.gd: rechnet je Ecke aus, wie viel Himmel sie sieht (Alpha der Eckenfarbe),
## und legt sie samt Fernstufen in models/craft ab.
## godot --headless --path . -s tools/bake_craft.gd [-- nur diese Modelle]

const RAYS := 28
const REACH := {"lamp_post": 0.25, "lantern": 0.18}      ## so weit weg darf etwas sein, das noch abdunkelt, sonst 5 cm

var _dirs := PackedVector3Array()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(Craft.DIR + "yard")
	for i in RAYS:                   # gleichmäßig auf der Halbkugel, zur Mitte hin dichter
		var u := (i + 0.5) / RAYS
		var a := i * 2.399963
		_dirs.append(Vector3(cos(a) * sqrt(u), sin(a) * sqrt(u), sqrt(1.0 - u)))
	var only := OS.get_cmdline_user_args()
	var all := Craft.models(only)
	for file: String in all:
		var big := file.begins_with("yard/") or file.begins_with("handcar") or file.begins_with("steel_") or file.begins_with("rig_")
		var m := Decor.lods(shade(split(all[file], 0.24 if file == "handcar" else 0.50).mesh() if big else (all[file] as MeshKit).mesh(), REACH.get(file, 0.14 if big else 0.05), _dirs, 0.14 if big else 0.0))
		var a := m.surface_get_arrays(0)
		print("%s: %d Ecken, %d Dreiecke, %s" % [file, a[Mesh.ARRAY_VERTEX].size(), a[Mesh.ARRAY_INDEX].size() / 3, m.get_aabb()])
		var err := ResourceSaver.save(m, Craft.DIR + file + ".res", ResourceSaver.FLAG_COMPRESS)
		if err:
			printerr("FEHLER: ", file, " ", error_string(err))
	quit()


## Teilt große Flächen, bis keine Kante länger als most ist. Sonst reicht der Schatten einer Ecke über das ganze Brett.
static func split(k: MeshKit, most: float) -> MeshKit:
	var out := MeshKit.new()
	var work := []
	for i in range(0, k._v.size(), 3):
		work.append([[k._v[i], k._n[i], k._u[i], k._c[i]], [k._v[i + 1], k._n[i + 1], k._u[i + 1], k._c[i + 1]], [k._v[i + 2], k._n[i + 2], k._u[i + 2], k._c[i + 2]]])
	var half := func(a: Array, b: Array) -> Array: return [(a[0] + b[0]) * 0.5, (a[1] + b[1]).normalized(), (a[2] + b[2]) * 0.5, a[3]]
	while not work.is_empty():
		var t: Array = work.pop_back()
		# Ob eine Kante geteilt wird, hängt nur an ihr selbst: Beide Nachbarn teilen gleich, es bleiben keine Ritzen.
		var cut := range(3).filter(func(e: int) -> bool: return t[e][0].distance_to(t[(e + 1) % 3][0]) > most)
		if cut.is_empty():
			for q: Array in t:
				out.corner(q[0], q[1], q[2], q[3])
			continue
		var first: int = cut[0] if cut.size() != 2 or cut[1] == cut[0] + 1 else 2
		var a: Array = t[first]
		var b: Array = t[(first + 1) % 3]
		var c: Array = t[(first + 2) % 3]
		var ab: Array = half.call(a, b)
		if cut.size() == 1:
			work.append_array([[a, ab, c], [ab, b, c]])
			continue
		var bc: Array = half.call(b, c)
		work.append([ab, b, bc])
		if cut.size() == 2:
			work.append_array([[a, ab, bc], [a, bc, c]])
			continue
		var ca: Array = half.call(c, a)
		work.append_array([[a, ab, ca], [ca, bc, c], [ab, bc, ca]])
	return out


static func shade(m: ArrayMesh, reach: float, dirs: PackedVector3Array, hidden := 0.0) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var tree := m.generate_triangle_mesh()
	var parts := 64
	var out := []
	out.resize(parts)
	var work := func(part: int) -> void:
		var mine := PackedFloat32Array()
		for i in range(v.size() * part / parts, v.size() * (part + 1) / parts):
			var up := n[i]
			var x := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := up.cross(x)
			var from := v[i] + up * reach * 0.006
			var free := 0.0
			for d in dirs:
				var w := x * d.x + y * d.y + up * d.z
				var hit := tree.intersect_ray(from, w)
				var far := reach
				if not hit.is_empty():
					far = minf(far, from.distance_to(hit.position))
				free += far / reach
			free /= RAYS
			mine.append(free if free > hidden else 0.6)      # steckt in einem anderen Teil: Sonst wird die ganze Fläche bis dahin schwarz
		out[part] = mine
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, parts))
	var i := 0
	for part: PackedFloat32Array in out:
		for f in part:
			c[i].a = f
			i += 1
	a[Mesh.ARRAY_COLOR] = c
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r
