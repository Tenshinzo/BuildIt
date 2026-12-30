extends SceneTree
## Baut Lok und Wagen aus scripts/rolling_stock.gd, rechnet je Ecke aus, wie viel Himmel sie sieht (Alpha der Eckenfarbe),
## und legt alles samt Fernstufen in models/train ab. Dauert rund eine Minute.
## godot --headless --path . -s tools/bake_train.gd [-- nur diese Modelle]

const RAYS := 28
const REACH := 1.1                   ## so weit weg darf etwas sein, das noch abdunkelt

var _dirs := PackedVector3Array()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(RollingStock.DIR)
	for i in RAYS:                   # gleichmäßig auf der Halbkugel, zur Mitte hin dichter
		var u := (i + 0.5) / RAYS
		var a := i * 2.399963
		_dirs.append(Vector3(cos(a) * sqrt(u), sin(a) * sqrt(u), sqrt(1.0 - u)))
	var only := OS.get_cmdline_user_args()
	var all := RollingStock.meshes()
	for file: String in all:
		if not only.is_empty() and not file in only:
			continue
		var m := Decor.lods(_shade((all[file] as MeshKit).mesh(), file in ["engine", "wagon"]))
		var a := m.surface_get_arrays(0)
		print("%s: %d Ecken, %d Dreiecke, %s" % [file, a[Mesh.ARRAY_VERTEX].size(), a[Mesh.ARRAY_INDEX].size() / 3, m.get_aabb()])
		var err := ResourceSaver.save(m, RollingStock.DIR + file + ".res", ResourceSaver.FLAG_COMPRESS)
		if err:
			printerr("FEHLER: ", file, " ", error_string(err))
	quit()


func _shade(m: ArrayMesh, ground: bool) -> ArrayMesh:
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
			var from := v[i] + up * 0.006
			var free := 0.0
			for d in _dirs:
				var w := x * d.x + y * d.y + up * d.z
				var hit := tree.intersect_ray(from, w)
				var far := REACH
				if not hit.is_empty():
					far = minf(far, from.distance_to(hit.position))
				if ground and w.y < -0.05:
					far = minf(far, (from.y + 0.15) / -w.y)
				free += far / REACH
			mine.append(free / RAYS)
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
