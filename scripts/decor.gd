class_name Decor
extends RefCounted
## Deko für den Bahnhof: der Katalog und die Modelle. Was wo steht und unterwegs ist, weiß Freight.
## Alle Modelle stehen mit der Unterkante auf y = 0, ihre Vorderseite zeigt nach +z.
## Die Nummer im Katalog steht in Spielständen, Neues kommt also immer ans Ende.

enum { SMALL, FLOOR_, STATUE, HANGING }      ## passt auf Tische und Theken, auf den Boden, auf die Sockel oder unter die Decke

## size ist, wo man anstößt. Blätter ragen darüber hinaus und lassen einen durch. model: Ordner in models/deco mit Größe und Drehung
const LIST: Array[Dictionary] = [
	{"id": "aloe", "name": "Little aloe", "fits": [SMALL], "size": Vector3(0.24, 0.36, 0.24), "model": ["aloe", 1.35, 0.0]},
	{"id": "flowers", "name": "Bowl of tulips", "fits": [SMALL], "size": Vector3(0.58, 0.66, 0.58)},
	{"id": "blue", "name": "Porcelain vase", "fits": [SMALL, FLOOR_], "size": Vector3(0.32, 0.55, 0.32), "model": ["blue_vase", 1.25, 0.0]},
	{"id": "brass", "name": "Brass vase", "fits": [SMALL], "size": Vector3(0.23, 0.70, 0.23), "model": ["brass_vase", 1.0, 0.0]},
	{"id": "engine", "name": "Model engine", "fits": [SMALL], "size": Vector3(0.80, 0.42, 0.38)},
	{"id": "arrow", "name": "Arrowhead plant", "fits": [FLOOR_], "size": Vector3(0.56, 1.10, 0.56), "model": ["nephthytis", 1.3, 0.0]},
	{"id": "palm", "name": "Potted palm", "fits": [FLOOR_], "size": Vector3(0.54, 1.75, 0.54)},
	{"id": "globe", "name": "Brass globe", "fits": [FLOOR_], "size": Vector3(0.60, 1.12, 0.60)},
	{"id": "urn", "name": "Stone urn", "fits": [STATUE, FLOOR_], "size": Vector3(0.54, 0.92, 0.46)},
	{"id": "bust", "name": "Marble bust", "fits": [STATUE], "size": Vector3(0.50, 0.93, 0.54), "model": ["bust", 1.8, 0.0]},
	{"id": "horse", "name": "Rearing horse", "fits": [STATUE], "size": Vector3(0.66, 0.92, 0.44), "model": ["horse", 4.2, 0.0]},
	{"id": "builder", "name": "The Builder", "fits": [STATUE], "size": Vector3(0.70, 1.58, 0.60), "model": ["builder", 1.0, 0.0]},
	{"id": "guard", "name": "The Guard", "fits": [STATUE], "size": Vector3(0.70, 1.70, 0.60), "model": ["guard", 1.0, 0.0]},
	{"id": "chandelier", "name": "Grand chandelier", "fits": [HANGING], "size": Vector3(1.0, 0.94, 1.0), "packed": true},
]

const TALL := 0.95                   ## Höheres liegt quer über den Armen
const CLEAR := 1.34                  ## höher reicht nichts vor den Augen
const OVER := 1.98                   ## Unterkante über dem Helm


static var _m := {}


## Haltung in den Armen, im Raum der Figur
static func held(i: int) -> Transform3D:
	var s: Vector3 = LIST[i].size
	var z := -0.34 - s.z * 0.5
	if overhead(i):
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, OVER, 0))
	if s.y > TALL:
		return Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s.y * 0.5, minf(0.80, CLEAR - s.x) + s.x * 0.5, z))
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, minf(0.80, CLEAR - s.y), z))


## Die große Kiste trägt man über dem Kopf, sonst sieht man nichts mehr.
static func overhead(i: int) -> bool:
	return LIST[i].has("packed")


# --- Modelle ---

static func _show(to: Node3D, key: String, mat: Material, make: Callable, at := Transform3D()) -> MeshInstance3D:
	if not _m.has(key):
		var k := MeshKit.new()
		make.call(k)
		_m[key] = lods(k.mesh())
	var i := MeshInstance3D.new()
	i.mesh = _m[key]
	i.material_override = mat
	i.transform = at
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	to.add_child(i)
	return i


## Fernstufen wie beim Import: Aus der Entfernung zeichnet Godot dann nur noch einen Bruchteil der Dreiecke.
static func lods(m: ArrayMesh) -> Mesh:
	var a := m.surface_get_arrays(0)
	if a[Mesh.ARRAY_VERTEX].size() < 600:
		return m
	var i := ImporterMesh.new()
	i.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	i.generate_lods(60.0, 25.0, [])
	return i.get_mesh()


## Stein, Ton, Porzellan und Bronze. Die Struktur hängt am Modell, damit sie beim Tragen nicht wandert.
static func _solid(c: Color, rough: float, bump := 0.25, metal := 0.0) -> StandardMaterial3D:
	var key := "mat%s%s%s%s" % [c, rough, bump, metal]
	if not _m.has(key):
		var m := Mats.paint(c, rough)
		m.metallic = metal
		m.normal_enabled = true
		m.normal_texture = Mats.tex("plain_n")
		m.normal_scale = bump
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.2
		_m[key] = m
	return _m[key]




static func _leaves(c: Color) -> StandardMaterial3D:
	var key := "leaf%s" % c
	if not _m.has(key):
		var m := Mats.paint(c, 0.62)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = c * 0.35
		_m[key] = m
	return _m[key]


## Ein Blatt mit Knick in der Mitte, das nach außen überhängt. up: Steigung am Anfang
static func _leaf(k: MeshKit, from: Vector3, yaw: float, long: float, wide: float, up: float, sag: float, n := 6) -> void:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-out.z, 0, out.x)
	var at := func(u: float) -> Vector3: return from + out * long * u * cos(up * 0.6) + Vector3.UP * long * (sin(up) * u - sag * u * u)
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		var wa := wide * sin(PI * (0.10 + 0.90 * a)) * 0.5
		var wb := wide * sin(PI * (0.10 + 0.90 * b)) * 0.5
		var pa: Vector3 = at.call(a)
		var pb: Vector3 = at.call(b)
		for s: float in [-1.0, 1.0]:
			var la := pa + side * s * wa + Vector3.UP * wa * 0.35
			var lb := pb + side * s * wb + Vector3.UP * wb * 0.35
			var no := (pb - pa).cross(side).normalized()
			no = (no if no.y > 0.0 else -no) - side * s * 0.33
			k.quad(pa, pb, lb, la, no.normalized())


## packed: noch in der Kiste, in der es geliefert wird
static func make(i: int, packed := false) -> Node3D:
	var n := Node3D.new()
	if packed and LIST[i].has("packed"):
		_case(n, LIST[i].size)
		return n
	if LIST[i].has("model"):
		var m: Array = LIST[i].model
		var made: Node3D = (load("res://models/deco/%s/%s.gltf" % [m[0], m[0]]) as PackedScene).instantiate()
		for g: GeometryInstance3D in made.find_children("*", "GeometryInstance3D", true, false):
			g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.add_child(made)
		var turn := Basis(Vector3.UP, m[2]).scaled(Vector3.ONE * m[1])
		var foot := Vector3.INF
		var most := -Vector3.INF
		for g: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			var at := g.transform
			var up := g.get_parent()
			while up != made and up is Node3D:
				at = (up as Node3D).transform * at
				up = up.get_parent()
			var box := at * g.get_aabb()
			foot = foot.min(box.position)
			most = most.max(box.end)
		made.transform = Transform3D(turn, -(turn * Vector3((foot.x + most.x) * 0.5, foot.y, (foot.z + most.z) * 0.5)))
		return n
	match String(LIST[i].id):
		"flowers":
			_show(n, "bowl", _solid(Color(0.68, 0.67, 0.63), 0.7, 0.6), func(k: MeshKit) -> void:
				k.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.17, 0.03), Vector2(0.10, 0.06), Vector2(0.085, 0.11), Vector2(0.13, 0.15), Vector2(0.23, 0.21), Vector2(0.275, 0.29), Vector2(0.29, 0.33), Vector2(0.29, 0.35), Vector2(0.255, 0.35), Vector2(0.24, 0.31), Vector2(0, 0.31)], 40))
			_show(n, "bowl_soil", _solid(Color(0.10, 0.07, 0.05), 0.95, 1.0), func(k: MeshKit) -> void: k.lathe(Vector3.ZERO, [Vector2(0.25, 0.318), Vector2(0.0, 0.335)], 24))
			var heads := [[], [], []]
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			for r in 19:
				var far := 0.215 * sqrt((r + 0.4) / 19.0)
				heads[r % 3].append([Vector3(cos(r * 2.4) * far, 0.32, sin(r * 2.4) * far), Vector3(cos(r * 2.4) * far * 1.25, rng.randf_range(0.54, 0.62), sin(r * 2.4) * far * 1.25)])
			_show(n, "tulip_green", _leaves(Color(0.24, 0.47, 0.17)), func(k: MeshKit) -> void:
				for h: Array in heads[0] + heads[1] + heads[2]:
					k.tube(PackedVector3Array([h[0], h[0].lerp(h[1], 0.5) + Vector3(0, 0.01, 0), h[1]]), 0.005, 6)
					for e in 2:
						_leaf(k, h[0], h[0].x * 40.0 + e * 2.6, 0.20, 0.034, 1.25, 0.35, 4))
			for c in 3:
				_show(n, "tulip%d" % c, _leaves([Color(0.80, 0.10, 0.10), Color(0.95, 0.70, 0.12), Color(0.93, 0.88, 0.84)][c]), func(k: MeshKit) -> void:
					for h: Array in heads[c]:
						k.lathe(h[1] - Vector3(0, 0.008, 0), [Vector2(0, 0), Vector2(0.021, 0.007), Vector2(0.030, 0.026), Vector2(0.027, 0.048), Vector2(0.017, 0.066), Vector2(0.0, 0.052)], 10))
		"palm":
			_pot(n, "palm", 0.27, 0.42, _solid(Color(0.70, 0.40, 0.25), 0.75, 0.5))
			_show(n, "palm_trunk", _solid(Color(0.33, 0.23, 0.14), 0.9, 1.0), func(k: MeshKit) -> void:
				var pr := []
				for r in 26:
					pr.append(Vector2((0.050 if r % 2 else 0.062) - r * 0.0006, 0.36 + r * 0.032))
				k.lathe(Vector3.ZERO, pr, 14))
			_show(n, "palm_leaf", _leaves(Color(0.20, 0.44, 0.15)), func(k: MeshKit) -> void:
				for r in 11:                 # Wedel: ein Stiel mit schmalen Blättern an beiden Seiten
					var u := r / 11.0
					var yaw := r * 2.4
					var up := lerpf(0.75, 1.35, u)
					var long := lerpf(0.95, 0.80, u)
					var out := Vector3(cos(yaw), 0, sin(yaw))
					var stalk := PackedVector3Array()
					for e in 13:
						var v := e / 12.0
						stalk.append(Vector3(0, 1.13, 0) + out * long * v * cos(up * 0.6) + Vector3.UP * long * (sin(up) * v - 0.68 * v * v))
					k.tube(stalk, 0.006, 6)
					for e in range(2, 13):
						for s: float in [-1.0, 1.0]:
							_leaf(k, stalk[e], yaw + s * lerpf(1.25, 0.35, e / 12.0), 0.34 * sin(PI * (0.18 + 0.72 * e / 12.0)), 0.036, 0.30, 0.55, 3))
		"urn":
			_show(n, "urn", _solid(Color(0.71, 0.70, 0.66), 0.66, 0.6), func(k: MeshKit) -> void:
				k.box(Vector3(0, 0.03, 0), Vector3(0.36, 0.06, 0.36), Basis(), 0.008)
				k.lathe(Vector3.ZERO, [Vector2(0.15, 0.06), Vector2(0.15, 0.085), Vector2(0.075, 0.13), Vector2(0.062, 0.18), Vector2(0.085, 0.205), Vector2(0.075, 0.225), Vector2(0.14, 0.27), Vector2(0.196, 0.36), Vector2(0.215, 0.47), Vector2(0.205, 0.58), Vector2(0.165, 0.66), Vector2(0.135, 0.70), Vector2(0.140, 0.74), Vector2(0.195, 0.775), Vector2(0.195, 0.80), Vector2(0.12, 0.825), Vector2(0.05, 0.855), Vector2(0.024, 0.865), Vector2(0.036, 0.885), Vector2(0.03, 0.91), Vector2(0, 0.92)], 40)
				for r in 20:                 # Rippen am Bauch
					var b := Basis(Vector3.UP, TAU * r / 20.0)
					k.tube(PackedVector3Array([b * Vector3(0.135, 0.268, 0), b * Vector3(0.194, 0.36, 0), b * Vector3(0.213, 0.46, 0)]), 0.010, 8)
				k.ring(Vector3(0, 0.50, 0), 0.214, 0.010, 40)
				for s: float in [-1.0, 1.0]:
					k.tube(PackedVector3Array([Vector3(s * 0.19, 0.60, 0), Vector3(s * 0.245, 0.61, 0), Vector3(s * 0.262, 0.67, 0), Vector3(s * 0.235, 0.73, 0), Vector3(s * 0.18, 0.765, 0)]), 0.016, 10))
		"globe":
			_show(n, "globe_wood", _solid(Color(0.30, 0.16, 0.08), 0.42, 0.15), func(k: MeshKit) -> void:
				k.lathe(Vector3.ZERO, [Vector2(0, 0.05), Vector2(0.09, 0.05), Vector2(0.095, 0.09), Vector2(0.045, 0.13), Vector2(0.036, 0.25), Vector2(0.055, 0.32), Vector2(0.036, 0.38), Vector2(0.034, 0.46), Vector2(0.06, 0.50), Vector2(0, 0.51)], 28)
				for r in 3:
					var b := Basis(Vector3.UP, TAU * r / 3.0)
					k.tube(PackedVector3Array([b * Vector3(0.06, 0.09, 0), b * Vector3(0.15, 0.085, 0), b * Vector3(0.23, 0.035, 0), b * Vector3(0.26, 0.02, 0)]), 0.020, 10))
			var lean := Transform3D(Basis(Vector3.BACK, 0.41), Vector3(0, 0.82, 0))
			_show(n, "globe_sea", _solid(Color(0.13, 0.27, 0.33), 0.30, 0.05), func(k: MeshKit) -> void: k.lathe(Vector3.ZERO, _ball(0.232, 24), 48), lean)
			_show(n, "globe_land", _solid(Color(0.76, 0.60, 0.34), 0.45, 0.2), _lands, lean)
			_show(n, "globe_brass", Mats.brass(), func(k: MeshKit) -> void:
				var arc := PackedVector3Array()
				for r in 25:
					var a := PI * (r / 24.0) - PI * 0.5
					arc.append(Vector3(cos(a) * 0.272, sin(a) * 0.272, 0))
				k.tube(arc, 0.010, 10)
				for s: float in [-1.0, 1.0]:
					k.lathe(Vector3(0, s * 0.25, 0), [Vector2(0, -0.03), Vector2(0.014, -0.03), Vector2(0.014, 0.03), Vector2(0, 0.03)], 14)
				k.ring(Vector3.ZERO, 0.2345, 0.0025, 48), lean)
			_show(n, "globe_neck", Mats.brass(), func(k: MeshKit) -> void: k.lathe(Vector3.ZERO, [Vector2(0.045, 0.505), Vector2(0.03, 0.53), Vector2(0.022, 0.56), Vector2(0, 0.56)], 20))
		"engine":
			_show(n, "engine_base", _solid(Color(0.27, 0.15, 0.08), 0.40, 0.15), func(k: MeshKit) -> void: k.box(Vector3(0, 0.03, 0), Vector3(0.80, 0.06, 0.34), Basis(), 0.012))
			_show(n, "engine_rail", Mats.bright(), func(k: MeshKit) -> void:
				for z: float in [-0.065, 0.065]:
					k.box(Vector3(0, 0.068, z), Vector3(0.74, 0.016, 0.010), Basis(), 0.002)
				for r in 13:
					k.box(Vector3(-0.36 + r * 0.06, 0.062, 0), Vector3(0.022, 0.006, 0.23), Basis(), 0.001))
			var small := RollingStock.engine(true)
			small.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 0.086), Vector3(-0.075, 0.076, 0))
			n.add_child(small)
		"chandelier": _chandelier(n)
	return n


## Lattenkiste mit Rahmen, Kreuz und Eisenecken
static func _case(n: Node3D, s: Vector3) -> void:
	var h := s * 0.5
	_show(n, "case_wood", Mats.build(&"offcut"), func(k: MeshKit) -> void:
		k.box(Vector3(0, h.y, 0), s - Vector3.ONE * 0.05, Basis(), 0.004)
		for f in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * f)
			for i in 5:
				k.box(b * Vector3(0, 0.10 + i * (s.y - 0.20) / 4.0, h.z - 0.022), Vector3(s.x - 0.04, (s.y - 0.20) / 4.0 - 0.012, 0.02), b, 0.004, Vector2(i * 0.7, f * 0.4))
			for x: float in [-1.0, 1.0]:
				k.box(b * Vector3(x * (h.x - 0.055), h.y, h.z - 0.008), Vector3(0.09, s.y, 0.022), b, 0.005, Vector2(f, x))
			for y: float in [0.045, s.y - 0.045]:
				k.box(b * Vector3(0, y, h.z - 0.010), Vector3(s.x - 0.20, 0.09, 0.020), b, 0.005, Vector2(y, f))
			k.box(b * Vector3(0, h.y, h.z - 0.010), Vector3(1.06, 0.075, 0.018), b * Basis(Vector3.BACK, 0.75), 0.005, Vector2(f, 0.3))
		for i in 6:
			k.box(Vector3((i - 2.5) * s.x / 6.0, s.y - 0.012, 0), Vector3(s.x / 6.0 - 0.008, 0.024, s.z), Basis(), 0.004, Vector2(i, 0.2)))
	_show(n, "case_iron", Mats.graphite(), func(k: MeshKit) -> void:
		for x: float in [-1.0, 1.0]:
			for y: float in [0.05, s.y - 0.05]:
				for z: float in [-1.0, 1.0]:
					k.box(Vector3(x * (h.x - 0.045), y, z * (h.z - 0.045)), Vector3(0.12, 0.12, 0.12), Basis(), 0.01))


const HANGS := Vector3(-7.0, 5.25, 17.0)      ## Unterkante des Kronleuchters im Levelplan, über der Uhr
const CHAIN := 1.55                  ## ab dieser Höhe im Modell hängt er an der Kette

## Kronleuchter: gedrehter Schaft, zwei Kränze aus geschwungenen Armen mit Kerzen, dazwischen Kristallschnüre
static func _chandelier(n: Node3D) -> void:
	var tiers := [[12, 1.30, 0.40], [6, 0.70, 0.95]]      # Arme, Weite, Höhe
	var cups: Array[Vector3] = []
	for t: Array in tiers:
		for i in t[0]:
			cups.append(Basis(Vector3.UP, TAU * i / t[0]) * Vector3(t[1], t[2], 0))
	_show(n, "chandelier_brass", Mats.brass(), func(k: MeshKit) -> void:
		k.lathe(Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.018, 0.012), Vector2(0.026, 0.034), Vector2(0.012, 0.056), Vector2(0.030, 0.075), Vector2(0.085, 0.125), Vector2(0.105, 0.185), Vector2(0.085, 0.250), Vector2(0.040, 0.290), Vector2(0.030, 0.350), Vector2(0.060, 0.385), Vector2(0.060, 0.420), Vector2(0.032, 0.450), Vector2(0.026, 0.560), Vector2(0.050, 0.640), Vector2(0.066, 0.720), Vector2(0.046, 0.800), Vector2(0.026, 0.850), Vector2(0.050, 0.880), Vector2(0.050, 0.910), Vector2(0.026, 0.940), Vector2(0.022, 1.200), Vector2(0.060, 1.260), Vector2(0.115, 1.290), Vector2(0.120, 1.305), Vector2(0.050, 1.330), Vector2(0.026, 1.420), Vector2(0.034, 1.500), Vector2(0.012, 1.550), Vector2(0, 1.555)], 28)
		for t: Array in tiers:
			for i in t[0]:
				var b := Basis(Vector3.UP, TAU * i / t[0])
				var arm := PackedVector3Array()
				for e in 19:             # vom Schaft hinab und außen wieder hinauf
					var u := e / 18.0
					arm.append(b * Vector3(lerpf(0.04, t[1], u), t[2] - 0.02 - 0.17 * sin(u * PI * 0.94) * (0.45 + 0.75 * u), 0))
				k.tube(arm, 0.017, 8)
				var curl := PackedVector3Array()
				for e in 16:
					var a := e / 15.0 * TAU * 0.9
					var r := 0.075 * (1.0 - e / 15.0 * 0.7)
					curl.append(b * Vector3(t[1] * 0.46 + cos(a + 1.2) * r, t[2] - 0.075 + sin(a + 1.2) * r, 0))
				k.tube(curl, 0.010, 6)
			k.ring(Vector3(0, t[2] - 0.115, 0), t[1] * 0.80, 0.013, 48)
		for c in cups:
			k.lathe(c, [Vector2(0, -0.075), Vector2(0.010, -0.066), Vector2(0.014, -0.045), Vector2(0.008, -0.030), Vector2(0.024, -0.012), Vector2(0.058, 0.004), Vector2(0.062, 0.014), Vector2(0.026, 0.012), Vector2(0.018, 0.030), Vector2(0, 0.030)], 16))
	_show(n, "chandelier_candle", _solid(Color(0.93, 0.89, 0.78), 0.5, 0.05), func(k: MeshKit) -> void:
		for c in cups:
			k.lathe(c, [Vector2(0.020, 0.012), Vector2(0.019, 0.105), Vector2(0.014, 0.112), Vector2(0, 0.108)], 12))
	_show(n, "chandelier_flame", Mats.glowing(Color(1.0, 0.80, 0.50), 3.0), func(k: MeshKit) -> void:
		for c in cups:
			k.lathe(c, [Vector2(0, 0.106), Vector2(0.022, 0.122), Vector2(0.034, 0.150), Vector2(0.026, 0.182), Vector2(0.010, 0.215), Vector2(0, 0.235)], 12)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _m.has("crystal"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.90, 0.94)
		m.metallic = 0.55
		m.roughness = 0.06
		m.emission_enabled = true
		m.emission = Color(1.0, 0.86, 0.66)
		m.emission_energy_multiplier = 0.16
		_m.crystal = m
	_show(n, "chandelier_crystal", _m.crystal, func(k: MeshKit) -> void:
		var drop := func(at: Vector3, r: float, long: float) -> void:
			k.lathe(at, [Vector2(0, -long), Vector2(r, -long * 0.32), Vector2(r * 0.55, -long * 0.06), Vector2(0, 0)], 6)
		for c in cups:
			drop.call(c - Vector3(0, 0.075, 0), 0.024, 0.11)
		for t: Array in tiers:           # Schnüre von Kelch zu Kelch und hinauf zur Krone
			for i in t[0]:
				var a: Vector3 = Basis(Vector3.UP, TAU * i / t[0]) * Vector3(t[1], t[2], 0)
				var b: Vector3 = Basis(Vector3.UP, TAU * (i + 1) / t[0]) * Vector3(t[1], t[2], 0)
				var top: Vector3 = Basis(Vector3.UP, TAU * i / t[0]) * Vector3(0.115, 1.29 if t[1] < 1.0 else 0.90, 0)
				for e in range(1, 9):
					var u := e / 9.0
					drop.call(a.lerp(b, u) - Vector3(0, 0.02 + 0.10 * sin(u * PI), 0), 0.015, 0.040 if e != 4 and e != 5 else 0.075)
				for e in range(1, 15):
					var u := e / 15.0
					drop.call(a.lerp(top, u) - Vector3(0, 0.16 * sin(u * PI), 0), 0.014, 0.038))
	var chain := _show(n, "chandelier_chain", Mats.brass(), func(k: MeshKit) -> void: k.tube(PackedVector3Array([Vector3.ZERO, Vector3.UP]), 0.013, 8), Transform3D(Basis().scaled(Vector3(1, 0.001, 1)), Vector3(0, CHAIN, 0)))
	chain.name = "Chain"
	var l := Fittings._soft_light(10.5, 2.4)
	l.name = "Light"
	l.position.y = 0.35
	l.visible = false
	n.add_child(l)


static func _pot(n: Node3D, key: String, r: float, h: float, mat: Material) -> void:
	_show(n, key + "_pot", mat, func(k: MeshKit) -> void:
		k.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(r * 0.70, 0), Vector2(r * 0.72, 0.01), Vector2(r * 0.93, h * 0.80), Vector2(r, h * 0.81), Vector2(r, h - 0.01), Vector2(r * 0.97, h), Vector2(r * 0.86, h), Vector2(r * 0.84, h * 0.88)], 36))
	_show(n, key + "_soil", _solid(Color(0.10, 0.07, 0.05), 0.95, 1.0), func(k: MeshKit) -> void: k.lathe(Vector3.ZERO, [Vector2(r * 0.86, h * 0.90), Vector2(0, h * 0.94)], 24))


static func _ball(r: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		var a := PI * i / n - PI * 0.5
		out.append(Vector2(maxf(0.0, cos(a) * r), sin(a) * r))
	return out


## Kontinente aus Rauschen, ein wenig erhaben. Es ist keine echte Karte.
static func _lands(k: MeshKit) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = 21
	nz.frequency = 1.15
	nz.fractal_octaves = 3
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * i / 96.0
		var b := PI * j / 48.0 - PI * 0.5
		return Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
	for j in range(4, 44):
		for i in 96:
			var c: Array[Vector3] = [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			if nz.get_noise_3dv((c[0] + c[2]) * 0.75) > 0.07:
				k.quads(c[0] * 0.2350, c[1] * 0.2350, c[2] * 0.2350, c[3] * 0.2350, c[0], c[1], c[2], c[3])
