class_name Yard
extends Node3D
## Der Rand der Baustelle: Werkbank, Lager und später das Gerüst fürs Dach.

const NAMES: Array[String] = ["Stone", "Wood", "Screws"]
const USE_LAYER := 16

var bench: StaticBody3D
var glass := true               ## Gestell mit Scheiben, nur beim Haus
var lantern: OmniLight3D
var _scaffold: Node3D


func _ready() -> void:
	position = World.DEPOT
	_bench(Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.35), Vector3(-2.9, 0, 0.0)))
	_stones(Vector3(2.5, 0, -2.2))
	_wood(Vector3(2.8, 0, 0.6))
	_screw_crate(Vector3(2.6, 0, 3.0))
	if glass:
		_glass_rack(Vector3(-2.7, 0, 3.0))


func _put(m: Mesh, mat: Material, at := Transform3D(), parent: Node3D = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.transform = at
	parent.add_child(i)
	return i


func _usable(at: Transform3D, size: Vector3, key: String, value: int, layer := USE_LAYER | 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.transform = at
	b.collision_layer = layer
	b.collision_mask = 0
	if key:
		b.set_meta(key, value)
	add_child(b)
	return b


func _sign(at: Vector3, text: String, color: Color, turn := -PI * 0.5) -> void:
	var x := Transform3D(Basis(Vector3.UP, turn), at)
	var wide := 0.34 + text.length() * 0.098
	var post := MeshKit.new()
	post.box(Vector3(0, 0.75, 0.03), Vector3(0.07, 1.5, 0.07))
	post.box(Vector3(0, 1.62, 0), Vector3(wide, 0.30, 0.04), Basis(), 0.01)
	_put(post.mesh(), Mats.build(&"oak"), x)
	var bar := MeshKit.new()
	bar.box(Vector3(0, 1.485, 0), Vector3(wide - 0.06, 0.022, 0.05), Basis(), 0.002)
	_put(bar.mesh(), Mats.glowing(color, 1.6), x)
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 88
		l.pixel_size = 0.0021
		l.outline_size = 0
		l.modulate = Color(0.98, 0.93, 0.82)
		l.transform = x * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 1.635, side * 0.024))
		add_child(l)


func _bench(x: Transform3D) -> void:
	var o := MeshKit.new()
	for i in 5:
		o.box(Vector3(0, 0.89, -0.34 + i * 0.17), Vector3(2.2, 0.07, 0.165), Basis(), 0.008, Vector2(i * 0.7, i * 1.3))
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.30, 0.30]:
			o.box(Vector3(sx, 0.43, sz), Vector3(0.10, 0.86, 0.10))
	for sz: float in [-0.30, 0.30]:
		o.box(Vector3(0, 0.25, sz), Vector3(1.9, 0.09, 0.05))
	for i in 3:
		o.box(Vector3(0, 0.30, -0.22 + i * 0.22), Vector3(1.9, 0.03, 0.19), Basis(), 0.005, Vector2(i, i * 0.4))
	for sx: float in [-0.95, 0.95]:   # Rückwand für die Werkzeuge
		o.box(Vector3(sx, 1.45, 0.38), Vector3(0.08, 1.15, 0.06))
	for i in 4:
		o.box(Vector3(0, 1.18 + i * 0.20, 0.38), Vector3(1.9, 0.19, 0.03), Basis(), 0.005, Vector2(i * 0.3, i * 2.1))
	_put(o.mesh(), Mats.build(&"oak"), x)
	var show := [[Plan.HAMMER, Transform3D(Basis(Vector3.UP, 0.0), Vector3(-0.62, 1.72, 0.33))], [Plan.SAW, Transform3D(Basis(Vector3.BACK, -0.12), Vector3(-0.20, 1.40, 0.345))], [Plan.SCREW, Transform3D(Basis(), Vector3(0.62, 1.40, 0.335))]]
	for q in show:
		var t := ToolModels.make(q[0], 1)
		t.transform = x * q[1]
		add_child(t)
	var v := MeshKit.new()             # Schraubstock
	v.box(Vector3(-0.78, 0.99, -0.30), Vector3(0.16, 0.13, 0.10), Basis(), 0.012)
	v.box(Vector3(-0.78, 1.00, -0.43), Vector3(0.16, 0.12, 0.05), Basis(), 0.012)
	v.tube(MeshKit.seg(Vector3(-0.78, 0.97, -0.62), Vector3(-0.78, 0.97, -0.25)), 0.014, 10)
	v.tube(MeshKit.seg(Vector3(-0.88, 0.97, -0.60), Vector3(-0.68, 0.97, -0.60)), 0.008, 8)
	_put(v.mesh(), Mats.dark(), x)
	var lamp := MeshKit.new()
	lamp.lathe(Vector3(0.80, 0.925, -0.12), [Vector2(0.075, 0), Vector2(0.075, 0.03), Vector2(0.055, 0.04)], 20)
	lamp.lathe(Vector3(0.80, 1.10, -0.12), [Vector2(0.062, 0), Vector2(0.075, 0.012), Vector2(0.03, 0.06), Vector2(0, 0.065)], 20)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		lamp.tube(MeshKit.seg(Vector3(0.80 + cos(a) * 0.055, 0.96, -0.12 + sin(a) * 0.055), Vector3(0.80 + cos(a) * 0.055, 1.105, -0.12 + sin(a) * 0.055)), 0.004, 6)
	_put(lamp.mesh(), Mats.brass(), x)
	var flame := MeshKit.new()
	flame.lathe(Vector3(0.80, 0.97, -0.12), [Vector2(0.004, 0), Vector2(0.018, 0.025), Vector2(0.010, 0.06), Vector2(0, 0.09)], 12)
	_put(flame.mesh(), Mats.glowing(Color(1.0, 0.55, 0.18), 6.0), x).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern = OmniLight3D.new()
	lantern.position = x * Vector3(0.80, 1.35, -0.35)
	lantern.light_color = Color(1.0, 0.70, 0.40)
	lantern.omni_range = 9.0
	lantern.light_energy = 2.0
	lantern.shadow_enabled = true
	lantern.light_volumetric_fog_energy = 0.3
	add_child(lantern)
	bench = _usable(x.translated_local(Vector3(0, 0.95, 0.05)), Vector3(2.2, 1.9, 0.85), "bench", 1)
	_sign(x * Vector3(-1.75, 0, 0.1), "Workbench", Color(1.0, 0.75, 0.30), -PI * 0.5 + 0.35 + PI)


func _stones(at: Vector3) -> void:
	var m := MeshKit.new()
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for q in [[-0.42, 0.15, 0.0], [0.10, 0.15, 0.08], [0.58, 0.15, -0.02], [-0.20, 0.15, -0.42], [0.34, 0.15, -0.38], [-0.15, 0.44, 0.0], [0.32, 0.44, 0.02], [0.10, 0.44, -0.30], [0.08, 0.73, -0.05]]:
		m.xf = Transform3D(Basis(Vector3.UP, r.randf_range(-0.25, 0.25)), at + Vector3(q[0], q[1], q[2]))
		m.stone(Vector3(0.46, 0.29, 0.34), r.randi() % 100, 0.016, 0.035, 0.09)
	_put(m.mesh(), Mats.build(&"stone"))
	_usable(Transform3D(Basis(), at + Vector3(0.08, 0.45, -0.15)), Vector3(1.6, 0.9, 0.95), "supply", 0)
	_sign(at + Vector3(0.95, 0, 0.0), "Stone", Mats.TONES[0])


func _wood(at: Vector3) -> void:
	var m := MeshKit.new()
	for layer in 5:
		for i in 4:
			m.box(at + Vector3(sin(layer * 7.0 + i) * 0.02 - 0.30 + i * 0.21, 0.13 + layer * 0.085, sin(i * 5.0 + layer * 3.0) * 0.05), Vector3(0.195, 0.07, 1.9), Basis(Vector3.UP, sin(layer * 3.0 + i * 2.0) * 0.012), 0.005, Vector2(layer * 0.9 + i, i * 0.7))
	for z: float in [-0.6, 0.6]:
		m.box(at + Vector3(0, 0.045, z), Vector3(0.95, 0.09, 0.09))
	_put(m.mesh(), Mats.build(&"oak"))
	_usable(Transform3D(Basis(), at + Vector3(0, 0.27, 0)), Vector3(0.95, 0.60, 2.0), "supply", 1)
	_sign(at + Vector3(0.75, 0, 0.0), "Wood", Mats.TONES[1])


func _screw_crate(at: Vector3) -> void:
	var m := MeshKit.new()
	for sx: float in [-1.0, 1.0]:
		for i in 3:
			m.box(at + Vector3(sx * 0.40, 0.42 + i * 0.13, 0), Vector3(0.03, 0.12, 0.60), Basis(), 0.004, Vector2(i, sx))
	for sz: float in [-1.0, 1.0]:
		for i in 3:
			m.box(at + Vector3(0, 0.42 + i * 0.13, sz * 0.30), Vector3(0.83, 0.12, 0.03), Basis(), 0.004, Vector2(i * 0.4, sz))
	m.box(at + Vector3(0, 0.36, 0), Vector3(0.78, 0.03, 0.58))
	for sx: float in [-0.33, 0.33]:
		for sz: float in [-0.24, 0.24]:
			m.box(at + Vector3(sx, 0.18, sz), Vector3(0.07, 0.36, 0.07))
	_put(m.mesh(), Mats.build(&"oak"))
	var st := SurfaceTool.new()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 420:
		var b := Basis(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized(), r.randf() * TAU)
		var x := r.randf_range(-0.35, 0.35)
		var z := r.randf_range(-0.25, 0.25)
		st.append_from(Shapes.screw(), 0, Transform3D(b, at + Vector3(x, 0.66 + 0.07 * (1.0 - absf(x) * 2.0) + r.randf() * 0.02, z)))
	_put(st.commit(), Mats.brass())
	var fill := MeshKit.new()
	fill.box(at + Vector3(0, 0.62, 0), Vector3(0.76, 0.06, 0.56))
	_put(fill.mesh(), Mats.dark())
	_usable(Transform3D(Basis(), at + Vector3(0, 0.42, 0)), Vector3(0.9, 0.85, 0.7), "supply", 2)
	_sign(at + Vector3(0.70, 0, 0.0), "Screws", Mats.TONES[2])


## Gestell mit Glasscheiben, je Griff nimmt man eine
func _glass_rack(at: Vector3) -> void:
	var m := MeshKit.new()
	for z: float in [-0.42, 0.42]:
		m.box(at + Vector3(0, 0.06, z), Vector3(0.75, 0.10, 0.08))
		m.box(at + Vector3(-0.28, 0.95, z), Vector3(0.07, 1.8, 0.07))
	m.box(at + Vector3(-0.28, 1.80, 0), Vector3(0.07, 0.08, 0.92))
	m.box(at + Vector3(-0.28, 0.90, 0), Vector3(0.05, 0.08, 0.92))
	_put(m.mesh(), Mats.build(&"oak"))
	for i in 4:
		var x := Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, PI * 0.5), at + Vector3(-0.12 + i * 0.09, 0.12, 0))
		_put(Panes.mesh(), Panes.material(), x).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_usable(Transform3D(Basis(), at + Vector3(0, 0.95, 0)), Vector3(0.75, 1.9, 0.95), "rack", 1)
	_sign(at + Vector3(-0.2, 0, 0.95), "Glass", Mats.TONES[3], PI * 0.5)


## Zwei Gerüste mit Treppe an den Traufseiten, damit das Dach ohne Jetpack erreichbar ist
func raise_scaffold() -> void:
	if _scaffold:
		return
	_scaffold = Node3D.new()
	_scaffold.position = -World.DEPOT
	add_child(_scaffold)
	var wood := MeshKit.new()
	var steel := MeshKit.new()
	var y := 1.9
	for s: float in [-1.0, 1.0]:
		var a := 3.12
		var b := 4.22
		for z in [-3.1, -1.05, 1.05, 3.1]:
			steel.tube(MeshKit.seg(Vector3(s * a, 0, z), Vector3(s * a, y, z)), 0.028, 10)
			steel.tube(MeshKit.seg(Vector3(s * b, 0, z), Vector3(s * b, y + 1.05, z)), 0.028, 10)
			steel.tube(MeshKit.seg(Vector3(s * (a - 0.05), y - 0.05, z), Vector3(s * (b + 0.05), y - 0.05, z)), 0.024, 8)
		for h: float in [0.55, 1.03]:
			steel.tube(MeshKit.seg(Vector3(s * b, y + h, -3.15), Vector3(s * b, y + h, 3.15)), 0.022, 8)
			steel.tube(MeshKit.seg(Vector3(s * a, y + h, -3.1), Vector3(s * b, y + h, -3.1)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(s * a, y, -3.1), Vector3(s * a, y + 1.05, -3.1)), 0.022, 8)
		for q in [[-3.1, -1.05], [1.05, 3.1]]:
			steel.tube(MeshKit.seg(Vector3(s * b, 0.1, q[0]), Vector3(s * b, y, q[1])), 0.020, 8)
		for i in 4:
			wood.box(Vector3(s * (a + 0.14 + i * 0.275), y, 0), Vector3(0.265, 0.045, 6.4), Basis(), 0.006, Vector2(i * 0.6, i * 1.7 + s))
		var run := 2.6
		for i in 9:
			var t := (i + 0.5) / 9.0
			wood.box(Vector3(s * (a + b) * 0.5, y * (1.0 - t), 3.2 + run * t), Vector3(0.86, 0.04, 0.27), Basis(), 0.005, Vector2(i, s))
		var pitch := atan2(y, run)
		for x: float in [a + 0.10, b - 0.10]:
			wood.box(Vector3(s * x, y * 0.5 - 0.06, 3.2 + run * 0.5), Vector3(0.05, 0.20, sqrt(y * y + run * run)), Basis(Vector3.RIGHT, pitch), 0.008)
		steel.tube(MeshKit.seg(Vector3(s * b, 1.0, 3.2 + run), Vector3(s * b, y + 1.03, 3.15)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(s * b, 0.0, 3.2 + run), Vector3(s * b, 1.0, 3.2 + run)), 0.022, 8)
		_wall(Vector3(s * (a + b) * 0.5, y, 0), Vector3(1.16, 0.05, 6.4))
		_wall(Vector3(s * (b + 0.03), y + 0.55, 0), Vector3(0.05, 1.1, 6.4), Basis(), true)
		_wall(Vector3(s * (a + b) * 0.5, y + 0.55, -3.15), Vector3(1.16, 1.1, 0.05), Basis(), true)
		_wall(Vector3(s * (a + b) * 0.5, y * 0.5, 3.2 + run * 0.5), Vector3(0.90, 0.05, sqrt(y * y + run * run) + 0.1), Basis(Vector3.RIGHT, pitch))
	_put(wood.mesh(), Mats.build(&"oak"), Transform3D(), _scaffold)
	_put(steel.mesh(), Mats.iron(), Transform3D(), _scaffold)


func _wall(at: Vector3, size: Vector3, b := Basis(), railing := false) -> void:
	var body := StaticBody3D.new()
	if railing:              # hält beim Gehen auf, springen darf man darüber
		body.set_meta("railing", true)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	body.add_child(c)
	body.transform = Transform3D(b, at)
	body.collision_mask = 0
	_scaffold.add_child(body)
