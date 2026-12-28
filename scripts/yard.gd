class_name Yard
extends Node3D
## Der Rand der Baustelle: Werkbank, Lager und später das Gerüst fürs Dach.

const NAMES: Array[String] = ["Stone", "Wood", "Screws"]
const USE_LAYER := 16

var bench: StaticBody3D
var station: Bench               ## das Modell der Werkbank, wird mit den Investitionen schöner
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


## Anzeigetafel: dunkler Bildschirm im Stahlrahmen, die Schrift leuchtet in der Farbe des Materials
func _sign(at: Vector3, text: String, color: Color, turn := -PI * 0.5) -> void:
	var x := Transform3D(Basis(Vector3.UP, turn), at)
	var wide := 0.36 + text.length() * 0.098
	var post := MeshKit.new()
	post.box(Vector3(0, 0.80, 0), Vector3(0.055, 1.6, 0.045), Basis(), 0.008)
	post.box(Vector3(0, 0.04, 0), Vector3(0.26, 0.02, 0.26), Basis(), 0.005)
	post.box(Vector3(0, 1.72, 0), Vector3(wide, 0.34, 0.055), Basis(), 0.014)
	_put(post.mesh(), Mats.graphite(), x)
	var face := MeshKit.new()
	var bar := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		face.box(Vector3(0, 1.735, side * 0.028), Vector3(wide - 0.04, 0.27, 0.004), Basis(), 0.001)
		bar.box(Vector3(0, 1.578, side * 0.028), Vector3(wide - 0.04, 0.016, 0.006), Basis(), 0.002)
	_put(face.mesh(), Mats.glowing(Color(0.012, 0.045, 0.085), 1.0), x).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(bar.mesh(), Mats.glowing(color, 2.6), x).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = UiKit.SIGN
		l.font_size = 88
		l.pixel_size = 0.0021
		l.outline_size = 0
		l.shaded = false
		l.modulate = color.lerp(Color.WHITE, 0.72)
		l.transform = x * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 1.735, side * 0.032))
		add_child(l)


func _bench(x: Transform3D) -> void:
	station = Bench.new()
	station.transform = x
	add_child(station)
	station.show_level(0)
	lantern = OmniLight3D.new()
	lantern.position = x * Vector3(0.55, 1.75, -0.55)
	lantern.light_color = Color(1.0, 0.84, 0.64)
	lantern.omni_range = 9.0
	lantern.light_energy = 2.0
	lantern.light_specular = 0.2
	lantern.shadow_enabled = true
	lantern.light_volumetric_fog_energy = 0.3
	add_child(lantern)
	bench = _usable(x.translated_local(Vector3(0, 0.95, 0.05)), Vector3(2.2, 1.9, 0.85), "bench", 1)
	_sign(x * Vector3(-1.75, 0, 0.1), "Workbench", Color(1.0, 0.75, 0.30), -PI * 0.5 + 0.35 + PI)


## Betonplatte mit Stahlkante, auf der jedes Lager steht
func _pad(at: Vector3, size: Vector2) -> void:
	var m := MeshKit.new()
	m.box(at + Vector3(0, 0.0, 0), Vector3(size.x, 0.07, size.y), Basis(), 0.012)
	_put(m.mesh(), Mats.build(&"stone"))


## Saubere Blöcke auf einer Stahlpalette, gesichert von einem Bügel
func _stones(at: Vector3) -> void:
	_pad(at + Vector3(0.10, 0, -0.10), Vector2(1.95, 1.45))
	var f := MeshKit.new()
	for z: float in [-0.52, -0.12, 0.28]:
		f.box(at + Vector3(0.08, 0.085, z), Vector3(1.60, 0.10, 0.08), Basis(), 0.008)
	f.box(at + Vector3(0.08, 0.145, -0.12), Vector3(1.62, 0.02, 0.96), Basis(), 0.004)
	_put(f.mesh(), Mats.graphite())
	var g := MeshKit.new()
	for x: float in [-0.70, 0.86]:
		g.tube(PackedVector3Array([at + Vector3(x, 0.10, -0.62), at + Vector3(x, 1.02, -0.62), at + Vector3(x, 1.10, -0.54), at + Vector3(x, 1.10, 0.10), at + Vector3(x, 1.02, 0.20), at + Vector3(x, 0.10, 0.38)]), 0.022, 12)
	_put(g.mesh(), Mats.safety())
	var m := MeshKit.new()
	for q in [[0, 0, 0], [1, 0, 0], [2, 0, 0], [0, 0, 1], [1, 0, 1], [2, 0, 1], [0, 1, 0], [1, 1, 0], [2, 1, 0], [0, 1, 1], [1, 1, 1], [0, 2, 0], [1, 2, 0]]:
		m.box(at + Vector3(-0.42 + q[0] * 0.50, 0.285 + q[1] * 0.262, -0.34 + q[2] * 0.40), Vector3(0.485, 0.25, 0.385), Basis(), 0.012)
	_put(m.mesh(), Mats.build(&"stone"))
	_usable(Transform3D(Basis(), at + Vector3(0.08, 0.50, -0.13)), Vector3(1.6, 1.0, 1.0), "supply", 0)
	_sign(at + Vector3(1.18, 0, 0.0), "Stone", Mats.TONES[0])


## Kragarmregal mit geraden Balken und Dielen
func _wood(at: Vector3) -> void:
	_pad(at + Vector3(0.06, 0, 0), Vector2(1.35, 2.25))
	var f := MeshKit.new()
	var arms := MeshKit.new()
	for z: float in [-0.62, 0.62]:
		f.box(at + Vector3(0.40, 0.66, z), Vector3(0.09, 1.28, 0.09), Basis(), 0.008)
		f.box(at + Vector3(0.02, 0.075, z), Vector3(0.92, 0.09, 0.10), Basis(), 0.008)
		arms.box(at + Vector3(-0.03, 0.66, z), Vector3(0.80, 0.05, 0.06), Basis(), 0.008)
		arms.box(at + Vector3(-0.41, 0.705, z), Vector3(0.03, 0.10, 0.06), Basis(), 0.006)
		arms.box(at + Vector3(-0.41, 0.155, z), Vector3(0.03, 0.10, 0.06), Basis(), 0.006)
	f.box(at + Vector3(0.42, 1.20, 0), Vector3(0.05, 0.08, 1.24), Basis(), 0.006)
	_put(f.mesh(), Mats.graphite())
	_put(arms.mesh(), Mats.safety())
	var m := MeshKit.new()
	for layer in 3:         # unten Balken
		for i in 4:
			m.box(at + Vector3(-0.29 + i * 0.178, 0.195 + layer * 0.145, sin(i * 5.0 + layer * 3.0) * 0.035), Vector3(0.168, 0.137, 1.95), Basis(), 0.007, Vector2(layer * 0.9 + i, i * 0.7))
	for layer in 5:         # oben Dielen
		for i in 3:
			m.box(at + Vector3(-0.26 + i * 0.235, 0.710 + layer * 0.047, sin(i * 4.0 + layer * 2.0) * 0.03), Vector3(0.225, 0.042, 1.95), Basis(), 0.004, Vector2(layer * 0.6 + i, i * 1.3 + 0.4))
	_put(m.mesh(), Mats.build(&"oak"))
	_usable(Transform3D(Basis(), at + Vector3(0, 0.60, 0)), Vector3(0.98, 1.20, 2.0), "supply", 1)
	_sign(at + Vector3(0.95, 0, 0.0), "Wood", Mats.TONES[1])


## Schrank mit schrägen Sichtkästen voller Schrauben
func _screw_crate(at: Vector3) -> void:
	_pad(at + Vector3(0.05, 0, 0), Vector2(1.45, 1.05))
	var f := MeshKit.new()
	f.box(at + Vector3(0.14, 0.32, 0), Vector3(0.58, 0.52, 0.78), Basis(), 0.012)
	f.box(at + Vector3(0.40, 0.74, 0), Vector3(0.05, 1.36, 0.80), Basis(), 0.010)
	_put(f.mesh(), Mats.graphite())
	var d := MeshKit.new()
	for i in 2:
		d.box(at + Vector3(-0.158, 0.20 + i * 0.245, 0), Vector3(0.02, 0.232, 0.74), Basis(), 0.006)
	_put(d.mesh(), Mats.shell())
	var h := MeshKit.new()
	for i in 2:
		h.box(at + Vector3(-0.176, 0.28 + i * 0.245, 0), Vector3(0.02, 0.014, 0.40), Basis(), 0.005)
	_put(h.mesh(), Mats.bright())
	# Kästen: Reihe, Tiefe nach hinten, Höhe
	var bins := MeshKit.new()
	var st := SurfaceTool.new()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for q in [[0.04, 0.60, 2], [0.24, 0.88, 3], [0.27, 1.14, 3]]:
		var n: int = q[2]
		var w := 0.76 / n
		for i in n:
			var c := at + Vector3(q[0], q[1], -0.38 + w * (i + 0.5))
			var dx := 0.17 if n == 2 else 0.12
			bins.box(c, Vector3(dx * 2.0, 0.015, w - 0.02), Basis(), 0.003)
			bins.box(c + Vector3(-dx, 0.045, 0), Vector3(0.014, 0.09, w - 0.02), Basis(), 0.004)
			bins.box(c + Vector3(dx, 0.075, 0), Vector3(0.014, 0.15, w - 0.02), Basis(), 0.004)
			for s: float in [-1.0, 1.0]:
				bins.box(c + Vector3(0, 0.055, s * (w * 0.5 - 0.014)), Vector3(dx * 2.0, 0.11, 0.012), Basis(), 0.004)
			for k in 70 if n == 2 else 34:
				var b := Basis(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized(), r.randf() * TAU)
				st.append_from(Shapes.screw(), 0, Transform3D(b, c + Vector3(r.randf_range(-dx, dx) * 0.82, 0.045 + r.randf() * 0.035, r.randf_range(-0.5, 0.5) * (w - 0.075))))
	_put(bins.mesh(), Mats.coat(Color(0.40, 0.16, 0.62)))
	_put(st.commit(), Mats.brass())
	_usable(Transform3D(Basis(), at + Vector3(0.10, 0.65, 0)), Vector3(0.75, 1.30, 0.82), "supply", 2)
	_sign(at + Vector3(0.92, 0, 0.0), "Screws", Mats.TONES[2])


## Gestell mit Glasscheiben, je Griff nimmt man eine
func _glass_rack(at: Vector3) -> void:
	_pad(at + Vector3(0, 0, 0.05), Vector2(1.15, 1.35))
	var m := MeshKit.new()
	var soft := MeshKit.new()
	for z: float in [-0.42, 0.42]:
		m.box(at + Vector3(0, 0.07, z), Vector3(0.75, 0.08, 0.08), Basis(), 0.008)
		m.box(at + Vector3(-0.28, 0.95, z), Vector3(0.07, 1.8, 0.07), Basis(), 0.008)
		soft.box(at + Vector3(0.02, 0.112, z), Vector3(0.62, 0.012, 0.07), Basis(), 0.004)
		soft.box(at + Vector3(0.35, 0.16, z), Vector3(0.035, 0.12, 0.07), Basis(), 0.008)
	m.box(at + Vector3(-0.28, 1.80, 0), Vector3(0.07, 0.08, 0.92), Basis(), 0.008)
	m.box(at + Vector3(-0.28, 0.90, 0), Vector3(0.05, 0.08, 0.92), Basis(), 0.008)
	_put(m.mesh(), Mats.graphite())
	_put(soft.mesh(), Mats.safety())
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
	_put(steel.mesh(), Mats.bright(), Transform3D(), _scaffold)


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
