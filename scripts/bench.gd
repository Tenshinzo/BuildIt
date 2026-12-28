class_name Bench
extends Node3D
## Die Werkbank in fünf Ausbaustufen. Je mehr die Mitspieler im Schnitt investiert haben, desto schöner.
## Maße: 2,2 m breit entlang x, Arbeitsfläche bei TOP, Rückseite bei z = +0,4. Vorn ist -z.

const TOP := 0.925
const NAMES: Array[String] = ["Trestle table", "Steel bench", "Workstation", "Pro station", "Future lab"]
## Ab welchem Anteil aller Upgrade-Preise die Stufe erreicht ist
const SHARES: Array[float] = [0.0, 0.04, 0.20, 0.45, 0.80]

var level := -1
var _model: Node3D
var _spin: Node3D                ## Hologramm des Bauwerks, dreht sich


# --- Stufe ---

## Durchschnitt aller Ausgaben der Mitspieler
static func invested(site: Site, crew: Array) -> float:
	var sum := 0.0
	for pid: int in crew:
		for u in Upgrades.LIST:
			if site.players.has(pid) and site.has(pid, u.id):
				sum += u.price
	return sum / maxf(1.0, crew.size())


static func goal(for_level: int) -> float:
	var all := 0.0
	for u in Upgrades.LIST:
		all += u.price
	return all * SHARES[for_level]


static func level_for(site: Site, crew: Array) -> int:
	var spent := invested(site, crew)
	var l := 0
	while l < SHARES.size() - 1 and spent >= goal(l + 1) - 0.5:
		l += 1
	return l


## Eine Zeile für das Fenster der Werkbank
static func status(site: Site, crew: Array) -> String:
	var l := level_for(site, crew)
	if l == SHARES.size() - 1:
		return "Level %d  %s" % [l + 1, NAMES[l]]
	return "Level %d  %s\n%s %s of %s for the next" % [l + 1, NAMES[l], "Team average" if crew.size() > 1 else "Invested", UiKit.euro(invested(site, crew)), UiKit.euro(ceilf(goal(l + 1)))]


# --- Aufbau ---

func show_level(l: int) -> void:
	l = clampi(l, 0, SHARES.size() - 1)
	if l == level:
		return
	var grew := level >= 0 and l > level
	level = l
	if _model:
		_model.queue_free()
	_model = Node3D.new()
	add_child(_model)
	_spin = null
	if l == 0:
		_trestles()
	else:
		_steel()
	_tools()
	if l >= 2:
		_station()
	if l >= 3:
		_canopy()
	if l >= 4:
		_lab()
	if grew and is_inside_tree():
		_model.scale = Vector3(1.0, 0.86, 1.0)
		create_tween().tween_property(_model, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _spin:
		_spin.rotate_y(delta * 0.5)


func _put(m: MeshKit, mat: Material, shadow := true, parent: Node3D = _model) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m.mesh()
	i.material_override = mat
	if not shadow:
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	return i


func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.light_specular = 0.05       # sonst spiegelt sich die Lampe als Punkt in der Lochwand
	l.light_volumetric_fog_energy = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 25.0
	_model.add_child(l)


func _worktop(depth := 0.86, thick := 0.055) -> void:
	var o := MeshKit.new()
	for i in 6:
		var w := depth / 6.0
		o.box(Vector3(0, TOP - thick * 0.5, -depth * 0.5 + w * (i + 0.5)), Vector3(2.2, thick, w - 0.0015), Basis(), 0.003, Vector2(i * 0.7, i * 1.3))
	_put(o, Mats.build(&"oak"))


## Stufe 1: Platte auf zwei Klappböcken
func _trestles() -> void:
	_worktop(0.74, 0.04)
	var f := MeshKit.new()
	var r := MeshKit.new()
	for x: float in [-0.75, 0.75]:
		f.box(Vector3(x, 0.862, 0), Vector3(0.07, 0.045, 0.74), Basis(), 0.008)
		for z: float in [-0.30, 0.30]:
			for s: float in [-1.0, 1.0]:
				f.tube(MeshKit.seg(Vector3(x + s * 0.02, 0.85, z), Vector3(x + s * 0.20, 0.03, z * 1.12)), 0.017, 10)
				r.box(Vector3(x + s * 0.205, 0.015, z * 1.125), Vector3(0.06, 0.03, 0.06), Basis(), 0.008)
		for s: float in [-1.0, 1.0]:
			f.tube(MeshKit.seg(Vector3(x + s * 0.13, 0.36, -0.32), Vector3(x + s * 0.13, 0.36, 0.32)), 0.012, 8)
	_put(f, Mats.safety())
	_put(r, Mats.rubber())
	# Akku-Leuchte
	var b := MeshKit.new()
	b.box(Vector3(0.86, TOP + 0.055, 0.18), Vector3(0.15, 0.11, 0.09), Basis(), 0.014)
	b.tube(PackedVector3Array([Vector3(0.79, TOP + 0.10, 0.18), Vector3(0.79, TOP + 0.20, 0.18), Vector3(0.93, TOP + 0.20, 0.18), Vector3(0.93, TOP + 0.10, 0.18)]), 0.008, 8)
	_put(b, Mats.graphite())
	var g := MeshKit.new()
	g.box(Vector3(0.86, TOP + 0.06, 0.133), Vector3(0.12, 0.07, 0.006), Basis(), 0.002)
	_put(g, Mats.glowing(Color(1.0, 0.90, 0.72), 3.5), false)
	_lamp(Vector3(0.80, TOP + 0.25, -0.05), Color(1.0, 0.86, 0.66), 1.2, 5.0)


## Ab Stufe 2: Stahlgestell mit Schubladen, Massivholzplatte und Lochwand
func _steel() -> void:
	_worktop()
	var f := MeshKit.new()
	var o := MeshKit.new()
	var h := MeshKit.new()
	var r := MeshKit.new()
	f.box(Vector3(0, TOP - 0.075, 0), Vector3(2.14, 0.045, 0.80), Basis(), 0.006)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.77
		f.box(Vector3(x, 0.485, 0.015), Vector3(0.56, 0.75, 0.72), Basis(), 0.012)
		var heights: Array[float] = [0.13, 0.13, 0.19, 0.24]
		if side > 0.0:
			heights = [0.13, 0.27, 0.29]
		var y := 0.845
		for d in heights:
			o.box(Vector3(x, y - d * 0.5, -0.352), Vector3(0.525, d - 0.012, 0.022), Basis(), 0.006)
			h.box(Vector3(x, y - 0.030, -0.371), Vector3(0.40, 0.014, 0.022), Basis(), 0.005)
			y -= d
		for z: float in [-0.27, 0.30]:
			for sx: float in [-0.20, 0.20]:
				r.box(Vector3(x + sx, 0.05, z), Vector3(0.07, 0.10, 0.07), Basis(), 0.02)
	f.box(Vector3(0, 0.22, 0.30), Vector3(1.0, 0.05, 0.05), Basis(), 0.006)
	f.box(Vector3(0, 0.30, 0.05), Vector3(0.99, 0.02, 0.60), Basis(), 0.004)
	_put(f, Mats.graphite())
	_put(o, Mats.safety() if level < 3 else Mats.shell())
	_put(h, Mats.bright())
	_put(r, Mats.rubber())
	# Kisten im offenen Fach
	var c := MeshKit.new()
	c.box(Vector3(-0.22, 0.43, 0.02), Vector3(0.40, 0.23, 0.42), Basis(), 0.02)
	c.box(Vector3(0.22, 0.40, 0.04), Vector3(0.36, 0.17, 0.40), Basis(), 0.02)
	_put(c, Mats.coat(Color(0.10, 0.34, 0.52)))
	# Lochwand
	var p := MeshKit.new()
	p.box(Vector3(0, 1.45, 0.395), Vector3(2.12, 0.98, 0.022), Basis(), 0.004)
	_put(p, Mats.coat(Color(0.20, 0.215, 0.235), 0.5))
	var q := MeshKit.new()
	for x: float in [-1.075, 1.075]:
		q.box(Vector3(x, 1.43, 0.395), Vector3(0.05, 1.06, 0.06), Basis(), 0.006)
	q.box(Vector3(0, 1.955, 0.375), Vector3(2.20, 0.045, 0.10), Basis(), 0.006)
	_put(q, Mats.graphite())
	var holes := MeshKit.new()
	for i in 40:
		for j in 17:
			var a := Vector3(-0.98 + i * 0.05, 1.05 + j * 0.05, 0.3835)
			holes.quad(a + Vector3(-0.007, -0.007, 0), a + Vector3(0.007, -0.007, 0), a + Vector3(0.007, 0.007, 0), a + Vector3(-0.007, 0.007, 0), Vector3.FORWARD)
	_put(holes, Mats.rubber(), false).visibility_range_end = 14.0
	# Lichtleiste
	var l := MeshKit.new()
	l.box(Vector3(0, 1.930, 0.325), Vector3(2.02, 0.012, 0.022), Basis(), 0.003)
	_put(l, Mats.glowing(Color(1.0, 0.94, 0.84), 4.0), false)
	_lamp(Vector3(-0.5, 1.80, 0.02), Color(1.0, 0.92, 0.80), 0.9, 3.8)
	_lamp(Vector3(0.5, 1.80, 0.02), Color(1.0, 0.92, 0.80), 0.9, 3.8)
	# Schraubstock
	var v := MeshKit.new()
	v.box(Vector3(-0.86, TOP + 0.02, -0.30), Vector3(0.17, 0.04, 0.17), Basis(), 0.01)
	v.box(Vector3(-0.86, TOP + 0.085, -0.25), Vector3(0.15, 0.10, 0.07), Basis(), 0.012)
	v.box(Vector3(-0.86, TOP + 0.085, -0.385), Vector3(0.15, 0.10, 0.05), Basis(), 0.012)
	_put(v, Mats.coat(Color(0.07, 0.27, 0.45)))
	var s := MeshKit.new()
	s.tube(MeshKit.seg(Vector3(-0.86, TOP + 0.06, -0.52), Vector3(-0.86, TOP + 0.06, -0.24)), 0.013, 12)
	s.tube(MeshKit.seg(Vector3(-0.93, TOP + 0.06, -0.51), Vector3(-0.79, TOP + 0.06, -0.51)), 0.007, 8)
	for z: float in [-0.288, -0.357]:
		s.box(Vector3(-0.86, TOP + 0.115, z), Vector3(0.14, 0.035, 0.010), Basis(), 0.002)
	_put(s, Mats.bright())


func _tools() -> void:
	var flat := level == 0
	var spots := [
		[Plan.HAMMER, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.55, TOP + 0.026, 0.10)) if flat else Transform3D(Basis(), Vector3(-0.78, 1.72, 0.345 if level < 3 else 0.31))],
		[Plan.SAW, Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.14, TOP + 0.018, 0.14)) if flat else Transform3D(Basis(Vector3.BACK, -0.12), Vector3(-0.42 if level < 3 else -0.22, 1.52 if level < 3 else 1.44, 0.355 if level < 3 else 0.32))],
		[Plan.SCREW, Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.40, TOP + 0.024, -0.12)) if flat else Transform3D(Basis(), Vector3(0.08, 1.52, 0.345))],
	]
	for q in spots:
		var t := ToolModels.make(q[0], maxi(0, level - 1) if level > 1 else level)
		t.transform = q[1]
		_model.add_child(t)
	if flat:
		return
	var m := MeshKit.new()       # Schraubenschlüssel der Größe nach
	for i in 5:
		var x := 0.36 + i * 0.065
		var s := 0.8 + i * 0.09
		m.box(Vector3(x, 1.62, 0.372), Vector3(0.013 * s, 0.17 * s, 0.006), Basis(), 0.002)
		for e: float in [-1.0, 1.0]:
			m.box(Vector3(x + 0.011 * s, 1.62 + e * 0.095 * s, 0.372), Vector3(0.011 * s, 0.034 * s, 0.007), Basis(Vector3.BACK, -e * 0.3), 0.002)
			m.box(Vector3(x - 0.011 * s, 1.62 + e * 0.095 * s, 0.372), Vector3(0.011 * s, 0.034 * s, 0.007), Basis(Vector3.BACK, e * 0.3), 0.002)
	_put(m, Mats.bright())
	var hooks := MeshKit.new()
	for x: float in [-0.80, -0.76, -0.45, -0.24, 0.06, 0.10]:
		hooks.tube(MeshKit.seg(Vector3(x, 1.70, 0.385), Vector3(x, 1.705, 0.325)), 0.004, 6)
	_put(hooks, Mats.bright(), false)


## Ab Stufe 3: Bildschirm mit Blaupause, Schneidmatte, Ladestation
func _station() -> void:
	var g := MeshKit.new()
	g.box(Vector3(0.62, 1.42, 0.27), Vector3(0.80, 0.50, 0.030), Basis(), 0.010)
	g.box(Vector3(0.62, 1.42, 0.335), Vector3(0.16, 0.10, 0.10), Basis(), 0.01)
	_put(g, Mats.graphite())
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.765, 0.465)
	q.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/screen.gdshader")
	q.material_override = mat
	q.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.62, 1.42, 0.2535))
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(q)
	_lamp(Vector3(0.62, 1.40, 0.02), Color(0.35, 0.68, 1.0), 0.45, 1.8)
	var pad := MeshKit.new()
	pad.box(Vector3(0.05, TOP + 0.003, -0.13), Vector3(0.90, 0.006, 0.50), Basis(), 0.002)
	_put(pad, Mats.coat(Color(0.03, 0.17, 0.19), 0.75))
	var ink := MeshKit.new()
	for i in 10:
		ink.box(Vector3(-0.36 + i * 0.09, TOP + 0.0066, -0.13), Vector3(0.0018, 0.0006, 0.46), Basis(), 0.0001)
	for i in 6:
		ink.box(Vector3(0.05, TOP + 0.0066, -0.355 + i * 0.09), Vector3(0.86, 0.0006, 0.0018), Basis(), 0.0001)
	_put(ink, Mats.paint(Color(0.45, 0.72, 0.72), 0.7), false).visibility_range_end = 9.0
	# Ladestation mit drei Akkus
	var c := MeshKit.new()
	c.box(Vector3(0.80, TOP + 0.03, 0.14), Vector3(0.42, 0.06, 0.15), Basis(), 0.012)
	_put(c, Mats.graphite())
	var a := MeshKit.new()
	var led := MeshKit.new()
	for i in 3:
		a.box(Vector3(0.67 + i * 0.13, TOP + 0.095, 0.15), Vector3(0.085, 0.075, 0.10), Basis(), 0.014)
		led.box(Vector3(0.67 + i * 0.13, TOP + 0.034, 0.0635), Vector3(0.034, 0.008, 0.004), Basis(), 0.001)
	_put(a, Mats.safety())
	_put(led, Mats.glowing(Color(0.30, 1.0, 0.50), 3.0), false)


## Ab Stufe 4: Dach mit Lichtband und Regalturm
func _canopy() -> void:
	var f := MeshKit.new()
	for x: float in [-1.16, 1.16]:
		f.box(Vector3(x, 1.24, 0.43), Vector3(0.07, 2.48, 0.07), Basis(), 0.010)
		f.box(Vector3(x, 2.40, -0.02), Vector3(0.055, 0.075, 0.98), Basis(Vector3.RIGHT, 0.10), 0.008)
	_put(f, Mats.graphite())
	var r := MeshKit.new()
	r.box(Vector3(0, 2.46, -0.06), Vector3(2.62, 0.045, 1.24), Basis(Vector3.RIGHT, 0.10), 0.014)
	_put(r, Mats.shell())
	var e := MeshKit.new()
	e.box(Vector3(0, 2.52, -0.685), Vector3(2.64, 0.075, 0.025), Basis(), 0.006)
	_put(e, Mats.safety())
	var l := MeshKit.new()
	for z: float in [-0.42, 0.12]:
		l.box(Vector3(0, 2.434 - z * 0.10 - 0.012, z), Vector3(2.0, 0.010, 0.035), Basis(Vector3.RIGHT, 0.10), 0.003)
	_put(l, Mats.glowing(Color(1.0, 0.95, 0.86), 4.5), false)
	_lamp(Vector3(0, 2.25, -0.25), Color(1.0, 0.93, 0.82), 1.6, 5.5)
	# Kleinteile in den drei Farben der Werkzeuge
	for k in 3:
		var b := MeshKit.new()
		for i in 3:
			b.box(Vector3(-0.92 + (k * 3 + i) * 0.105 + k * 0.02, 1.065, 0.325), Vector3(0.095, 0.075, 0.10), Basis(Vector3.RIGHT, -0.12), 0.010)
		_put(b, Mats.coat(Mats.TONES[k] * 0.72))


## Stufe 5: Projektor mit drehendem Modell, Roboterarm, Lichtkante
func _lab() -> void:
	var base := MeshKit.new()
	base.lathe(Vector3(0.05, TOP + 0.006, -0.13), [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.018), Vector2(0.145, 0.032), Vector2(0.0, 0.032)], 40)
	_put(base, Mats.graphite())
	var ring := MeshKit.new()
	ring.ring(Vector3(0.05, TOP + 0.036, -0.13), 0.125, 0.006, 40)
	_put(ring, Mats.glowing(Color(0.30, 0.75, 1.0), 4.0), false)
	_spin = Node3D.new()
	_spin.position = Vector3(0.05, TOP + 0.06, -0.13)
	_model.add_child(_spin)
	var h := MeshKit.new()
	var w := 0.10
	var d := 0.13
	var y := 0.13
	var top := 0.215
	for q in [[Vector3(-w, 0, -d), Vector3(w, 0, -d)], [Vector3(-w, 0, d), Vector3(w, 0, d)], [Vector3(-w, 0, -d), Vector3(-w, 0, d)], [Vector3(w, 0, -d), Vector3(w, 0, d)],
			[Vector3(-w, y, -d), Vector3(-w, y, d)], [Vector3(w, y, -d), Vector3(w, y, d)], [Vector3(0, top, -d), Vector3(0, top, d)]]:
		h.tube(MeshKit.seg(q[0], q[1]), 0.0022, 5)
	for sz: float in [-1.0, -0.33, 0.33, 1.0]:
		for sx: float in [-1.0, 1.0]:
			h.tube(MeshKit.seg(Vector3(sx * w, 0, sz * d), Vector3(sx * w, y, sz * d)), 0.0022, 5)
			h.tube(MeshKit.seg(Vector3(sx * w, y, sz * d), Vector3(0, top, sz * d)), 0.0022, 5)
	_put(h, Mats.glowing(Color(0.25, 0.70, 1.0), 2.4), false, _spin)
	_lamp(Vector3(0.05, TOP + 0.25, -0.2), Color(0.30, 0.68, 1.0), 0.6, 1.8)
	# Helfender Arm
	var at := Vector3(0.97, TOP, -0.25)
	var arm := MeshKit.new()
	arm.lathe(at, [Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.03), Vector2(0.05, 0.05), Vector2(0.045, 0.10), Vector2(0.0, 0.10)], 28)
	var e1 := at + Vector3(-0.06, 0.36, 0.05)
	var e2 := at + Vector3(-0.33, 0.44, 0.02)
	arm.tube(MeshKit.seg(at + Vector3(0, 0.10, 0), e1), 0.026, 14)
	arm.tube(MeshKit.seg(e1, e2), 0.021, 14)
	_put(arm, Mats.shell())
	var j := MeshKit.new()
	for q: Vector3 in [at + Vector3(0, 0.10, 0), e1, e2]:
		j.tube(MeshKit.seg(q - Vector3(0, 0, 0.034), q + Vector3(0, 0, 0.034)), 0.036, 20)
		j.lathe(q + Vector3(0, -0.001, 0), [Vector2(0, -0.03), Vector2(0.03, 0), Vector2(0, 0.03)], 16)
	j.tube(MeshKit.seg(e2, e2 + Vector3(-0.02, -0.10, 0)), 0.012, 10)
	for s: float in [-1.0, 1.0]:
		j.box(e2 + Vector3(-0.022 + s * 0.022, -0.135, 0), Vector3(0.010, 0.07, 0.022), Basis(Vector3.BACK, s * 0.15), 0.003)
	_put(j, Mats.safety())
	var glow := MeshKit.new()
	glow.box(Vector3(0, TOP - 0.063, -0.415), Vector3(2.10, 0.010, 0.010), Basis(), 0.002)
	glow.box(Vector3(0, 2.482, -0.700), Vector3(2.60, 0.010, 0.010), Basis(), 0.002)
	_put(glow, Mats.glowing(Color(0.30, 0.75, 1.0), 4.0), false)
