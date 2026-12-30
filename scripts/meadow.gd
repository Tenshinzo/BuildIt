class_name Meadow
extends Node3D
## Wiese aus Instanzen: Felder von 5 m, die sich vier fertige Muster teilen.
## Außerhalb des Blicks fallen ganze Felder weg. Überall steht eine einfache Schicht, zum Betrachter
## hin wachsen zwei feinere dazu. Die Halme schrumpfen an der Grenze, darum springt nichts.

signal calmed(to: float)       ## 0 draußen bis 1 im Saal, für alles, was drinnen weniger weit reichen muss

const CELL := 5.0
const FAR_COUNT := 520        ## Büschel je Feld überall
const MID_COUNT := 420        ## zusätzlich bis 34 m
const NEAR_COUNT := 2600      ## zusätzlich bis 17 m
const FLOWERS := 26

var _far: Array[MultiMesh] = []
var _mid: Array[MultiMesh] = []
var _near: Array[MultiMesh] = []
var _near_cells: Array[MultiMeshInstance3D] = []
var _mid_cells: Array[MultiMeshInstance3D] = []
var _calm := 0.0              ## 1 = der Betrachter steht in einem fertigen Saal
var _mats: Array[ShaderMaterial] = []
var _flat := {}               ## wo etwas auf dem Gras liegt


func setup(nz: FastNoiseLite, spot: Vector4, path: Vector4, plan: Plan = null) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var plain := _tuft(r, 4, 0.016, 0.24, 0.12, false)
	var wide := _tuft(r, 5, 0.012, 0.25, 0.10)
	var fine := _tuft(r, 5, 0.0075, 0.19, 0.07)
	var bloom := _flower()
	var blooms: Array[MultiMesh] = []
	for i in 4:
		_far.append(_pattern(plain, FAR_COUNT, r))
		_mid.append(_pattern(wide, MID_COUNT, r))
		_near.append(_pattern(fine, NEAR_COUNT, r))
		blooms.append(_pattern(bloom, FLOWERS, r))
	add_to_group("meadow")
	for reach: float in [70.0, 17.0, 32.0, 34.0]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/grass.gdshader")
		m.set_shader_parameter("reach", reach)
		m.set_shader_parameter("spot", spot)
		m.set_shader_parameter("path", path)
		if plan:
			World.cover(m, plan)
		_mats.append(m)
	var reach_ := World.radius + 18.0
	var span := ceili(reach_ / CELL)
	for i in range(-span, span + 1):
		for j in range(-span, span + 1):
			var x := i * CELL + World.middle.x
			var z := j * CELL + World.middle.y
			if Vector2(i, j).length() * CELL > reach_:
				continue
			# Mitten auf einem großen Bauplatz wächst nichts
			if (plan == null or plan.pads.is_empty()) and absf(x - spot.x) < spot.z - 5.0 and absf(z - spot.y) < spot.w - 5.0:
				continue
			if plan and _covered(Vector2(x, z), plan.pads + plan.gravel):
				continue
			# Das Feld liegt schräg am Hang an
			var h := World.height(x, z, nz)
			var e := CELL * 0.5
			var gx := (World.height(x + e, z, nz) - World.height(x - e, z, nz)) / CELL
			var gz := (World.height(x, z + e, nz) - World.height(x, z - e, nz)) / CELL
			var at := Transform3D(Basis(Vector3(1, gx, 0), Vector3.UP, Vector3(0, gz, 1)), Vector3(x, h - 0.01, z))
			var k := r.randi() % 4
			_cell(_far[k], _mats[0], at, 0.0)
			_mid_cells.append(_cell(_mid[(k + 3) % 4], _mats[3], at, 38.0))
			_near_cells.append(_cell(_near[(k + 1) % 4], _mats[1], at, 21.0))
			_cell(blooms[(k + 2) % 4], _mats[2], at, 36.0)


## Liegt das ganze Feld unter Pflaster und Kies? Auch wenn sich mehrere Flächen das Feld teilen, wie Bahnsteig und Gleisbett:
## Dort wächst kein Halm, die Grafikkarte müsste aber trotzdem jeden einzelnen rechnen.
func _covered(at: Vector2, all: Array) -> bool:
	var near := all.filter(func(q: Vector4) -> bool: return at.x + CELL > q.x and at.y + CELL > q.y and at.x - CELL < q.z and at.y - CELL < q.w)
	if near.is_empty():
		return false
	for i in 11:
		for j in 11:
			var p := at + (Vector2(i, j) / 10.0 - Vector2(0.5, 0.5)) * CELL
			if not near.any(func(q: Vector4) -> bool: return p.x >= q.x - 0.01 and p.y >= q.y - 0.01 and p.x <= q.z + 0.01 and p.y <= q.w + 0.01):
				return false
	return true


func _cell(mm: MultiMesh, mat: Material, at: Transform3D, end: float) -> MultiMeshInstance3D:
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	i.transform = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	i.visibility_range_end = end
	add_child(i)
	return i


func _pattern(mesh: Mesh, count: int, r: RandomNumberGenerator) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var s := r.randf_range(0.75, 1.2)
		var at := Vector3(r.randf() - 0.5, 0, r.randf() - 0.5) * CELL
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s, s)), at))
	mm.custom_aabb = AABB(Vector3(-CELL * 0.5 - 0.3, -0.1, -CELL * 0.5 - 0.3), Vector3(CELL + 0.6, 0.8, CELL + 0.6))
	return mm


func _tuft(r: RandomNumberGenerator, blades: int, width: float, tall: float, spread: float, bent := true) -> ArrayMesh:
	var m := MeshKit.new()
	for k in blades:
		var a := TAU * k / blades + r.randf()
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * width * 0.5
		var foot := out * spread * r.randf_range(0.2, 1.0)
		var lean := out * r.randf_range(0.03, 0.11)
		var h := tall * r.randf_range(0.6, 1.1)
		var mid := foot + lean * 0.3 + Vector3(0, h * 0.55, 0)
		var tip := foot + lean + Vector3(0, h, 0)
		var n := (out + Vector3.UP * 0.8).normalized()
		if not bent:
			m.tri(foot - side, foot + side, tip, n, n, n, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))
			continue
		m.quad(foot - side, foot + side, mid + side * 0.8, mid - side * 0.8, n, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55))
		m.tri(mid - side * 0.8, mid + side * 0.8, tip, n, n, n, Vector2(0, 0.55), Vector2(1, 0.55), Vector2(0.5, 1))
	return m.mesh()


## Kleine Blüte auf einem Stiel. UV2.x trennt Blüte und Stiel.
func _flower() -> ArrayMesh:
	var m := MeshKit.new()
	var s := Vector3(0.002, 0, 0)
	m.quad(-s, s, s + Vector3(0, 0.25, 0), -s + Vector3(0, 0.25, 0), Vector3(0, 0.5, 0.8).normalized(), Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.9), Vector2(0, 0.9))
	var c := Vector3(0, 0.258, 0)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		m.tri(c, Vector3(cos(a) * 0.017, 0.25, sin(a) * 0.017), Vector3(cos(b) * 0.017, 0.25, sin(b) * 0.017), Vector3.UP, Vector3.UP, Vector3.UP, Vector2(0.5, 1), Vector2(0.5, 1), Vector2(0.5, 1))
	var a := m.mesh().surface_get_arrays(0)
	var mark := PackedVector2Array()
	for v: Vector2 in a[Mesh.ARRAY_TEX_UV]:
		mark.append(Vector2(1.0 if v.y > 0.95 else 0.0, 0))
	a[Mesh.ARRAY_TEX_UV2] = mark
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## 0 niedrig, 1 mittel, 2 hoch
func set_quality(q: int) -> void:
	for m in _far:
		m.visible_instance_count = int(FAR_COUNT * [0.6, 0.8, 1.0][q])
	for m in _mid:
		m.visible_instance_count = int(MID_COUNT * [0.5, 0.75, 1.0][q])
	for m in _near:
		m.visible_instance_count = int(NEAR_COUNT * [0.0, 0.6, 1.0][q])
	for c in _near_cells:
		c.visible = q > 0


## Hinter Mauern sieht man die Wiese nur durch die Fenster. Dort reichen die feinen Schichten weniger weit.
## Die Halme schrumpfen langsam, erst danach fallen die Felder weg.
func indoors(on: bool, delta: float) -> void:
	var to := move_toward(_calm, float(on), delta * 0.7)
	if to == _calm:
		return
	var limits := func(near: float, mid: float) -> void:
		for c in _near_cells:
			c.visibility_range_end = near
		for c in _mid_cells:
			c.visibility_range_end = mid
	if _calm == 1.0:
		limits.call(21.0, 38.0)
	elif to == 1.0:
		limits.call(12.0, 23.0)
	_calm = to
	calmed.emit(to)
	_mats[1].set_shader_parameter("reach", lerpf(17.0, 8.0, to))
	_mats[3].set_shader_parameter("reach", lerpf(34.0, 19.0, to))


## Halme weichen den Füßen aus.
func walk(at: Vector3) -> void:
	for m in _mats:
		m.set_shader_parameter("walker", at)


## Etwas Flaches liegt auf der Wiese, zum Beispiel eine Karte. radius 0 richtet das Gras wieder auf.
func flatten(id: int, at: Vector3, radius: float) -> void:
	var spot := Vector4(at.x, at.y, at.z, radius)
	if (radius <= 0.0 and not _flat.has(id)) or _flat.get(id) == spot:
		return
	if radius > 0.0:
		_flat[id] = spot
	else:
		_flat.erase(id)
	var all: Array = _flat.values().slice(0, 8)
	var n := all.size()
	all.resize(8)
	for i in range(n, 8):
		all[i] = Vector4()
	for m in _mats:
		m.set_shader_parameter("flat_spots", all)
		m.set_shader_parameter("flat_count", n)


## Für Messungen
func show_near(on: bool) -> void:
	for c in _near_cells:
		c.visible = on
