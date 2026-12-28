class_name Robot
extends Node3D
## Die Spielfigur: ein freundliches Robo-Skelett mit Bauhelm. Blickt nach -Z, steht mit den Füßen auf 0.
## Alles ist berechnet: Füße und Hände bekommen Ziele, Knie und Ellbogen ergeben sich daraus.
## Wer die Figur steuert, setzt die Werte unten und ruft animate() auf.

const COLORS: Array[Color] = [Color(1.0, 0.68, 0.04), Color(0.90, 0.12, 0.07), Color(0.06, 0.36, 0.95), Color(0.12, 0.66, 0.20),
	Color(0.95, 0.94, 0.90), Color(0.98, 0.28, 0.62), Color(0.45, 0.17, 0.85), Color(0.04, 0.72, 0.74)]
const COLOR_NAMES: Array[String] = ["Yellow", "Red", "Blue", "Green", "White", "Pink", "Purple", "Turquoise"]

const HIP := 0.86
const HIP_X := 0.095
const THIGH := 0.42
const SHIN := 0.40
const ANKLE := 0.07
const SHOULDER := Vector3(0.215, 0.44, 0.0)     ## vom Becken aus
const UPPER := 0.27
const LOWER := 0.27
const TOOL_SIZE := 1.2
const HANDS: Array[Color] = [Color(0.62, 0.40, 0.19), Color(0.10, 0.30, 0.62), Color(0.95, 0.42, 0.05)]     ## Handschuhe je Stufe

var velocity := Vector3.ZERO     ## im Raum der Figur
var grounded := true
var pitch := 0.0                 ## Blick nach oben oder unten
var stunned := false
var climbing := false            ## zieht sich gerade an einer Kante hoch
var tool := 0
var tier := 0
var action := -1                 ## -1 nichts, sonst das arbeitende Werkzeug
var talking := false
var swing := 9.0                 ## Zeit seit dem letzten Hammerschlag
var grip_at := Vector3.INF       ## fester Platz der rechten Hand (im Raum der Figur), für den eigenen Schatten

var spot: Array[Vector3] = []    ## Arbeitsstelle, Normale und Richtung (Welt), dort liegt das Werkzeug auf
var eye := Vector3(0, 1.66, 0)   ## Augen im Raum der Figur

var _arm := Arm.new()
var _left: MeshInstance3D
var _gear: Array[Node3D] = []    ## alles, was von Upgrades kommt
var _belt: Array[Node3D] = [null, null, null]
var _gear_key := ""
var _wear_wait := 0.0
var _shadow_layer := 0           ## eigene Figur: Oberkörper nur als Schatten
var _spin := 0.0
var _p := {}                     ## Name -> Node3D
var _helmet: MeshInstance3D
var _eyes: Node3D
var _dizzy: Node3D
var _mouth: Node3D
var _stars: Node3D
var _tool: Node3D
var _tool_key := -1
var _phase := 0.0
var _time := randf() * 10.0
var _walk := 0.0
var _air := 0.0
var _sit := 0.0
var _climb := 0.0
var _squash := 0.0
var _was_grounded := true
var _work := 0.0
var _hand := [Vector3.ZERO, Vector3.ZERO]
var _started := false
static var _meshes := {}


func _init(color := COLORS[0]) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _meshes.is_empty():
		_build()
	for key: String in ["pelvis", "chest", "head", "upper0", "lower0", "thigh0", "thigh1", "shin0", "shin1", "foot0", "foot1"]:
		var n := Node3D.new()
		add_child(n)
		_p[key] = n
		for q in _meshes[key.rstrip("01")]:
			_show(n, q[0], q[1])
	_left = _show(_p.lower0, _meshes.hand, Mats.dark())
	add_child(_arm)
	_show(_p.pelvis, _meshes.belt, _leather())
	_show(_p.pelvis, _meshes.buckle, Mats.brass())
	var helmet := Mats.paint(color, 0.28)
	helmet.clearcoat_enabled = true
	helmet.clearcoat = 0.6
	_helmet = _show(_p.head, _meshes.helmet, helmet)
	_eyes = _show(_p.head, _meshes.eyes, _light())
	_mouth = _show(_p.head, _meshes.mouth, _light())
	_dizzy = _show(_p.head, _meshes.dizzy, _light())
	_dizzy.visible = false
	_stars = Node3D.new()
	_stars.visible = false
	add_child(_stars)
	for i in 4:
		var s := _show(_stars, _meshes.star, Mats.glowing(Color(1.0, 0.78, 0.25), 2.2))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 0.27


func set_color(c: Color) -> void:
	(_helmet.material_override as StandardMaterial3D).albedo_color = c


## Die eigene Figur: Körper und linken Arm sieht man beim Blick nach unten. Der Kopf und der rechte Arm werfen
## nur Schatten, den rechten zeichnet worker.gd genau am Werkzeug.
func first_person(layer: int) -> void:
	_shadow_layer = layer
	_stars.queue_free()
	_stars = null
	_dress(self)


func _dress(n: Node) -> void:
	if _shadow_layer == 0:
		return
	var hidden: bool = _p.head.is_ancestor_of(n) or _arm.is_ancestor_of(n)
	if n is MeshInstance3D:
		n.layers = _shadow_layer
		if hidden:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for c in n.get_children():
		_dress(c)


static func _show(n: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.add_child(i)
	return i


static func _leather() -> StandardMaterial3D:
	if _hide == null:
		_hide = Mats.paint(Color(0.20, 0.105, 0.05), 0.62)
	return _hide


static var _hide: StandardMaterial3D
static var _glow: StandardMaterial3D

static func _light() -> StandardMaterial3D:
	if _glow == null:
		_glow = Mats.glowing(Color(0.55, 0.95, 1.0), 1.8)
	return _glow


# --- Modell ---

static func _build() -> void:
	var cream := Mats.paint(Color(0.80, 0.74, 0.62), 0.42)
	var visor := Mats.paint(Color(0.02, 0.025, 0.035), 0.12)

	# Becken: Bügel mit zwei Hüftgelenken
	var a := MeshKit.new()
	a.box(Vector3(0, 0.02, 0), Vector3(0.17, 0.085, 0.11), Basis(), 0.028)
	var b := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		_ball(b, Vector3(s * HIP_X, 0, 0), 0.043)
	_ball(b, Vector3(0, 0.09, 0), 0.032)
	_meshes.pelvis = [[a.mesh(), cream], [b.mesh(), Mats.dark()]]

	# Brustkorb: Wirbel, drei Rippenbögen, Schultersteg und ein leuchtendes Herz
	a = MeshKit.new()
	for i in 3:
		var y := 0.20 + i * 0.075
		var rx: float = [0.105, 0.135, 0.150][i]
		var rib := PackedVector3Array()
		for k in 24:
			var t := TAU * k / 24.0
			rib.append(Vector3(cos(t) * rx, y - 0.018 * sin(t), sin(t) * 0.088))
		a.tube(rib, 0.0125, 8, true)
	a.box(Vector3(0, 0.435, 0), Vector3(0.36, 0.05, 0.075), Basis(), 0.02)
	a.box(Vector3(0, 0.33, -0.088), Vector3(0.036, 0.20, 0.018), Basis(), 0.007)
	b = MeshKit.new()
	for i in 4:
		b.lathe(Vector3(0, 0.10 + i * 0.085, 0.01), [Vector2(0.016, 0), Vector2(0.030, 0.012), Vector2(0.030, 0.045), Vector2(0.016, 0.060)], 16)
	b.tube(MeshKit.seg(Vector3(0, 0.06, 0.01), Vector3(0, 0.53, 0)), 0.017, 12)
	for s: float in [-1.0, 1.0]:
		_ball(b, Vector3(s * SHOULDER.x, SHOULDER.y, 0), 0.046)
	var heart := MeshKit.new()
	_ball(heart, Vector3(0, 0.275, -0.02), 0.040)
	_meshes.chest = [[a.mesh(), cream], [b.mesh(), Mats.dark()], [heart.mesh(), Mats.glowing(Color(1.0, 0.50, 0.22), 1.6)]]

	# Kopf: weicher Kasten mit Bildschirmgesicht, Ursprung am Hals
	a = MeshKit.new()
	a.box(Vector3(0, 0.125, 0), Vector3(0.25, 0.205, 0.215), Basis(), 0.045)
	a.box(Vector3(0, 0.030, -0.01), Vector3(0.13, 0.05, 0.13), Basis(), 0.018)
	b = MeshKit.new()
	b.box(Vector3(0, 0.122, -0.103), Vector3(0.205, 0.145, 0.022), Basis(), 0.010)
	var c := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		c.xf = Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), Vector3(s * 0.12, 0.125, 0))
		c.lathe(Vector3(), [Vector2(0.040, 0), Vector2(0.040, 0.018), Vector2(0.026, 0.026), Vector2(0, 0.027)], 20)
	_meshes.head = [[a.mesh(), cream], [b.mesh(), visor], [c.mesh(), Mats.dark()]]

	var z := -0.1155
	var smile := PackedVector3Array()
	for i in 9:
		var t := lerpf(-1.0, 1.0, i / 8.0)
		smile.append(Vector3(t * 0.036, 0.078 + t * t * 0.016, z))
	a = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		a.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3(1, 1.25, 1)), Vector3(s * 0.048, 0.136, z + 0.004))
		a.lathe(Vector3(), [Vector2(0.0205, 0), Vector2(0.0190, 0.004), Vector2(0, 0.006)], 20)
	_meshes.eyes = a.mesh()
	a = MeshKit.new()
	a.tube(smile, 0.0048, 8)
	_meshes.mouth = a.mesh()
	a = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		for d: float in [-1.0, 1.0]:
			a.box(Vector3(s * 0.048, 0.136, z), Vector3(0.050, 0.010, 0.005), Basis(Vector3.BACK, d * PI * 0.25), 0.002)
	smile = PackedVector3Array()
	for i in 17:
		var t := lerpf(-1.0, 1.0, i / 16.0)
		smile.append(Vector3(t * 0.040, 0.082 + sin(t * PI * 2.5) * 0.008, z))
	a.tube(smile, 0.0048, 8)
	_meshes.dizzy = a.mesh()

	# Bauhelm: Schale mit Rippen und Schirm nach vorn
	a = MeshKit.new()
	var shell := []
	for i in 11:
		var t := PI * 0.5 * i / 10.0
		shell.append(Vector2(cos(t) * 0.158, sin(t) * 0.135))
	a.xf = Transform3D(Basis().scaled(Vector3(0.98, 1.0, 1.06)), Vector3(0, 0.190, 0.004))
	a.lathe(Vector3(), shell, 32)
	a.lathe(Vector3(), [Vector2(0.150, -0.010), Vector2(0.176, -0.010), Vector2(0.178, -0.002), Vector2(0.158, 0.006)], 32)
	a.lathe(Vector3(), [Vector2(0.0, -0.004), Vector2(0.150, -0.010)], 32)
	a.xf = Transform3D()
	for x: float in [-0.045, 0.0, 0.045]:
		var rib := PackedVector3Array()
		for i in 13:
			var t := lerpf(0.10, PI - 0.10, i / 12.0)
			var k := sqrt(1.0 - pow(x / 0.158, 2.0))
			rib.append(Vector3(x, 0.190 + sin(t) * 0.136 * k, 0.004 - cos(t) * 0.168 * k))
		a.tube(rib, 0.0125 if x == 0.0 else 0.009, 8)
	a.box(Vector3(0, 0.186, -0.185), Vector3(0.20, 0.012, 0.085), Basis(Vector3.RIGHT, 0.16), 0.005)
	_meshes.helmet = a.mesh()

	_meshes.upper = _limb(UPPER, 0.019, 0.034, cream)
	var low := _limb(LOWER, 0.017, 0.0, cream)
	a = MeshKit.new()          # Hand: Ballen, drei Finger, Daumen
	a.box(Vector3(0, -LOWER - 0.012, 0), Vector3(0.052, 0.056, 0.038), Basis(), 0.014)
	for i in 3:
		a.tube(PackedVector3Array([Vector3((i - 1) * 0.019, -LOWER - 0.035, 0), Vector3((i - 1) * 0.020, -LOWER - 0.066, -0.008), Vector3((i - 1) * 0.019, -LOWER - 0.082, -0.030)]), 0.0085, 8)
	_meshes.hand = a.mesh()
	_meshes.lower = low
	_meshes.thigh = _limb(THIGH, 0.024, 0.041, cream)
	_meshes.shin = _limb(SHIN, 0.021, 0.030, cream)
	a = MeshKit.new()          # Fuß, Ursprung am Knöchel
	a.box(Vector3(0, -0.040, -0.045), Vector3(0.095, 0.058, 0.215), Basis(), 0.022)
	_meshes.foot = [[a.mesh(), cream]]
	a = MeshKit.new()
	for i in 3:
		a.box(Vector3(), Vector3(0.062, 0.017, 0.012), Basis(Vector3.BACK, PI * i / 3.0), 0.003)
	_meshes.star = a.mesh()


	_build_gear()


## Was es mit Upgrades zu sehen gibt. Alles klein und eng am Körper, damit die Figur nicht überladen wirkt.
static func _build_gear() -> void:
	var a := MeshKit.new()
	var round := PackedVector3Array()
	for i in 28:
		var t := TAU * i / 28.0
		round.append(Vector3(cos(t) * 0.108, 0.050, sin(t) * 0.078))
	for y: float in [-0.010, 0.0, 0.010]:
		a.xf = Transform3D(Basis(), Vector3(0, y, 0))
		a.tube(round, 0.0085, 8, true)
	_meshes.belt = a.mesh()
	a = MeshKit.new()
	a.box(Vector3(0, 0.050, -0.088), Vector3(0.042, 0.034, 0.008), Basis(), 0.003)
	_meshes.buckle = a.mesh()
	# Taschen: kleiner Beutel, große Gürteltasche, Weste, Tragegestell
	for big in 2:
		var w: float = [0.085, 0.135][big]
		var h: float = [0.085, 0.120][big]
		var d: float = [0.045, 0.070][big]
		a = MeshKit.new()
		a.box(Vector3(0, 0.055 - h * 0.5, 0.082 + d * 0.5), Vector3(w, h, d), Basis(), 0.014)
		a.box(Vector3(0, 0.050 - h * 0.12, 0.084 + d * 0.5), Vector3(w * 1.07, h * 0.36, d * 1.10), Basis(), 0.010)
		_meshes["pouch%d" % big] = a.mesh()
		a = MeshKit.new()
		a.box(Vector3(0, 0.050 - h * 0.28, 0.084 + d * 1.06), Vector3(0.020, 0.016, 0.006), Basis(), 0.002)
		_meshes["clasp%d" % big] = a.mesh()
	a = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		a.box(Vector3(s * 0.082, 0.315, -0.098), Vector3(0.105, 0.235, 0.018), Basis(Vector3.UP, s * -0.22), 0.008)
		a.box(Vector3(s * 0.085, 0.265, -0.116), Vector3(0.078, 0.080, 0.026), Basis(Vector3.UP, s * -0.22), 0.009)
		a.box(Vector3(s * 0.155, 0.300, 0.0), Vector3(0.014, 0.180, 0.170), Basis(), 0.006)
		a.box(Vector3(s * 0.090, 0.470, 0.0), Vector3(0.060, 0.016, 0.185), Basis(), 0.007)
	a.box(Vector3(0, 0.315, 0.096), Vector3(0.270, 0.260, 0.016), Basis(), 0.007)
	_meshes.vest = a.mesh()
	a = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		a.box(Vector3(s * 0.082, 0.360, -0.110), Vector3(0.100, 0.018, 0.006), Basis(Vector3.UP, s * -0.22), 0.002)
	a.box(Vector3(0, 0.345, 0.106), Vector3(0.272, 0.024, 0.004), Basis(), 0.002)
	_meshes.stripes = a.mesh()
	a = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		a.tube(PackedVector3Array([Vector3(s * 0.130, 0.560, 0.150), Vector3(s * 0.130, 0.060, 0.150), Vector3(s * 0.130, 0.045, 0.270)]), 0.0105, 10)
	for y: float in [0.10, 0.30, 0.54]:
		a.tube(MeshKit.seg(Vector3(-0.130, y, 0.150), Vector3(0.130, y, 0.150)), 0.0085, 8)
	a.tube(MeshKit.seg(Vector3(-0.130, 0.045, 0.268), Vector3(0.130, 0.045, 0.268)), 0.0085, 8)
	_meshes.frame = a.mesh()
	a = MeshKit.new()
	a.box(Vector3(0, 0.150, 0.215), Vector3(0.235, 0.190, 0.105), Basis(), 0.012)
	a.box(Vector3(0, 0.250, 0.215), Vector3(0.245, 0.024, 0.115), Basis(), 0.008)
	_meshes.crate = a.mesh()
	# Schuhe: Kappe über dem Fuß und Schaft am Schienbein
	a = MeshKit.new()
	a.box(Vector3(0, -0.030, -0.048), Vector3(0.112, 0.062, 0.232), Basis(), 0.026)
	a.box(Vector3(0, 0.012, 0.010), Vector3(0.090, 0.080, 0.100), Basis(), 0.026)
	_meshes.boot = a.mesh()
	a = MeshKit.new()
	a.box(Vector3(0, -0.062, -0.048), Vector3(0.120, 0.016, 0.242), Basis(), 0.006)
	_meshes.sole = a.mesh()
	a = MeshKit.new()
	a.lathe(Vector3(0, -SHIN + 0.020, 0), [Vector2(0.040, 0), Vector2(0.046, 0.030), Vector2(0.050, 0.080), Vector2(0.045, 0.090), Vector2(0.030, 0.088)], 20)
	_meshes.shaft = a.mesh()
	a = MeshKit.new()          # Schnellläufer: Streifen an der Seite
	for s: float in [-1.0, 1.0]:
		for i in 2:
			a.box(Vector3(s * 0.0555, -0.024, -0.030 - i * 0.034), Vector3(0.006, 0.040, 0.014), Basis(Vector3.RIGHT, 0.45), 0.002)
	_meshes.flash = a.mesh()
	a = MeshKit.new()          # Stirnlampe
	a.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.238, -0.150))
	a.lathe(Vector3(), [Vector2(0.030, 0), Vector2(0.034, 0.010), Vector2(0.034, 0.034), Vector2(0.028, 0.038)], 24)
	_meshes.lamp = a.mesh()
	a = MeshKit.new()
	a.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.238, -0.184))
	a.lathe(Vector3(), [Vector2(0.028, 0), Vector2(0.018, 0.006), Vector2(0, 0.008)], 24)
	_meshes.lens = a.mesh()
	a = MeshKit.new()          # Suchgerät: kleine Antenne am Ohr
	a.tube(MeshKit.seg(Vector3(0.148, 0.130, 0.0), Vector3(0.158, 0.300, 0.020)), 0.0045, 8)
	_ball(a, Vector3(0.158, 0.305, 0.020), 0.011)
	_meshes.antenna = a.mesh()


## Upgrades und Werkzeugstufen eines Spielers anziehen
func wear(site: Site, pid: int) -> void:
	if _time < _wear_wait:
		return
	_wear_wait = _time + 0.25
	var tiers := [site.tier(pid, 0), site.tier(pid, 1), site.tier(pid, 2)]
	var on := {}
	for u: String in ["v0", "v1", "v2", "m0", "m1", "t0", "t1", "t2", "il", "is"]:
		on[u] = site.has(pid, u)
	var key := str(tiers, on.values())
	if key == _gear_key:
		return
	_gear_key = key
	for n in _gear + _belt:
		if n:
			n.queue_free()
	_gear.clear()
	var put := func(bone: String, mesh: String, mat: Material) -> void: _gear.append(_show(_p[bone], _meshes[mesh], mat))
	var rack: bool = on.v2
	var size := "1" if on.v0 else "0"
	put.call("pelvis", "pouch" + size, _leather())
	put.call("pelvis", "clasp" + size, Mats.brass())
	if on.v1:
		put.call("chest", "vest", Mats.paint(Color(0.90, 0.33, 0.04), 0.7))
		put.call("chest", "stripes", Mats.paint(Color(0.85, 0.86, 0.80), 0.35))
	if rack:
		put.call("chest", "frame", Mats.bright())
		put.call("chest", "crate", _leather())
	for i in 2:
		if on.m0:
			var boot := Mats.paint(Color(0.30, 0.165, 0.075), 0.6)
			put.call("foot%d" % i, "boot", boot)
			put.call("shin%d" % i, "shaft", boot)
			put.call("foot%d" % i, "sole", Mats.paint(Color(0.95, 0.42, 0.05) if on.m1 else Color(0.05, 0.05, 0.055), 0.7))
		if on.m1:
			put.call("foot%d" % i, "flash", Mats.paint(Color(0.95, 0.42, 0.05), 0.5))
	if on.il:
		put.call("head", "lamp", Mats.dark())
		put.call("head", "lens", Mats.glowing(Color(1.0, 0.90, 0.70), 1.6))
	if on["is"]:
		put.call("head", "antenna", Mats.paint(Color(0.95, 0.42, 0.05), 0.5))
	var hand: Material = Mats.dark()
	for i in 3:
		if on["t%d" % i]:
			hand = Mats.paint(HANDS[i], 0.75)
	_left.material_override = hand
	_arm.set_glove(hand)
	for i in 3:
		var at := _slot(i, tiers[i], rack)
		var t := ToolModels.make(i, tiers[i])
		t.transform = at[1]
		for m: GeometryInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 30.0
		_p[at[0]].add_child(t)
		t.visible = i != tool
		_belt[i] = t
	for n in _gear + _belt:
		_dress(n)


## Wo ein unbenutztes Werkzeug hängt: [Knochen, Lage]
static func _slot(i: int, t: int, rack: bool) -> Array:
	var back := 0.170 if rack else 0.115
	match i * 10 + t:
		0, 1: return ["pelvis", Transform3D((Basis(Vector3.BACK, -0.10) * Basis(Vector3.UP, PI * 0.5)).scaled(Vector3.ONE * 0.95), Vector3(-0.145, 0.060, 0.0))]
		2: return ["pelvis", Transform3D((Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 0.8), Vector3(-0.165, -0.060, -0.010))]
		3: return ["chest", Transform3D((Basis(Vector3.BACK, 0.22) * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 0.85), Vector3(-0.075, 0.180, back + 0.055))]
		10, 11: return ["chest", Transform3D(Basis(Vector3.BACK, -2.25).scaled(Vector3.ONE * 0.9), Vector3(0.085, 0.400, back))]
		12, 13: return ["chest", Transform3D((Basis(Vector3.BACK, -0.9) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * 0.75), Vector3(0.060, 0.260, back - 0.005))]
		20, 21: return ["pelvis", Transform3D(Basis(Vector3.BACK, 0.08).scaled(Vector3.ONE * 0.9), Vector3(0.150, -0.150, -0.015))]
	return ["pelvis", Transform3D(Basis(Vector3.BACK, 0.05).scaled(Vector3.ONE * 0.8), Vector3(0.158, -0.130, -0.030))]


static func _ball(m: MeshKit, at: Vector3, r: float) -> void:
	var p := []
	for i in 9:
		var t := lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
		p.append(Vector2(cos(t) * r, sin(t) * r))
	m.lathe(at, p, 18)


## Knochen von 0 nach -length mit Gelenk am unteren Ende
static func _limb(length: float, r: float, joint: float, mat: Material) -> Array:
	var a := MeshKit.new()
	a.lathe(Vector3(0, -length, 0), [Vector2(r * 0.7, 0.02), Vector2(r * 1.25, 0.05), Vector2(r * 0.9, length * 0.5), Vector2(r * 1.3, length - 0.05), Vector2(r * 0.7, length - 0.02)], 16)
	var b := MeshKit.new()
	b.tube(MeshKit.seg(Vector3.ZERO, Vector3(0, -length, 0)), r * 0.6, 10)
	if joint > 0.0:
		_ball(b, Vector3(0, -length, 0), joint)
	return [[a.mesh(), mat], [b.mesh(), Mats.dark()]]


# --- Bewegung ---

static func _bone(from: Vector3, to: Vector3, front: Vector3) -> Transform3D:
	var y := (from - to).normalized()
	var x := y.cross(-front)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


## Zwei Knochen von a zum Ziel, das Gelenk knickt Richtung pole. Liefert [Gelenk, Ende].
static func _reach(a: Vector3, goal: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := goal - a
	var far := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var side := (pole - dir * pole.dot(dir)).normalized()
	return [a + dir * x + side * h, a + dir * far]


func animate(delta: float) -> void:
	_time += delta
	var flat := Vector3(velocity.x, 0, velocity.z)
	var speed := flat.length()
	var ease_in := func(now: float, goal: float, rate: float) -> float: return lerpf(now, goal, 1.0 - exp(-delta * rate))
	_walk = ease_in.call(_walk, clampf(speed / 2.0, 0.0, 1.0) if grounded and not stunned else 0.0, 12.0)
	_air = ease_in.call(_air, 0.0 if grounded or stunned else 1.0, 10.0)
	_sit = ease_in.call(_sit, 1.0 if stunned else 0.0, 14.0 if stunned else 5.0)
	_climb = ease_in.call(_climb, 1.0 if climbing and not stunned else 0.0, 16.0)
	_work = ease_in.call(_work, 1.0 if action >= 0 and not stunned else 0.0, 12.0)
	if grounded and not _was_grounded:
		_squash = 1.0
	_was_grounded = grounded
	_squash = move_toward(_squash, 0.0, delta * 4.5)
	var stride := clampf(0.30 + speed * 0.10, 0.35, 0.85)
	_phase = fmod(_phase + speed * delta * PI / stride, TAU)
	var ahead := flat / speed if speed > 0.1 else Vector3.FORWARD
	var run := clampf((speed - 3.0) / 3.5, 0.0, 1.0)

	# Füße
	var feet: Array[Vector3] = [Vector3(), Vector3()]
	var tilt := [0.0, 0.0]
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var t := fposmod(_phase + PI * i, TAU) / PI
		var walk := Vector3(s * HIP_X, ANKLE, 0)
		if t < 1.0:
			walk += ahead * stride * (0.5 - t) * _walk
		else:
			var u := t - 1.0
			walk += ahead * stride * (smoothstep(0.0, 1.0, u) - 0.5) * _walk
			walk.y += sin(u * PI) * (0.10 + 0.10 * run) * _walk
			tilt[i] = -sin(u * PI) * 0.5 * _walk
		var air := Vector3(s * (HIP_X + 0.03), 0.26 if i == 0 else 0.12, -0.18 if i == 0 else 0.16)
		var sit := Vector3(s * 0.20, ANKLE + 0.01, -0.70 + 0.04 * s)
		feet[i] = walk.lerp(air, _air).lerp(sit, _sit)
		tilt[i] = lerpf(lerpf(tilt[i], -0.35, _air), 1.15, _sit)

	# Becken, Brust, Kopf
	var bob := absf(sin(_phase)) * (0.035 + 0.02 * run) * _walk
	var breath := sin(_time * 1.9) * 0.006 * (1.0 - _walk)
	var hip := Vector3(sin(_phase) * 0.012 * _walk, HIP - 0.035 * _walk - 0.03 * run + bob + breath - _squash * sin(_squash * PI) * 0.16, 0)
	hip.y -= maxf(0.0, -pitch - 0.55) * 0.35 * _work        # für Arbeit am Boden in die Knie
	hip = hip.lerp(Vector3(0, 0.12, 0.05), _sit)
	var swirl := Vector2(cos(_time * 3.2), sin(_time * 3.2)) * _sit
	var lean := -(0.05 + 0.16 * run) * _walk * -ahead.z - 0.10 * _air + (0.16 + swirl.y * 0.10) * _sit + minf(0.0, pitch + 0.3) * 0.45 * _work - _far() * _work - _squash * 0.15
	var turn := sin(_phase) * 0.10 * _walk
	var body := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, swirl.x * 0.10 - ahead.x * 0.06 * _walk)
	_p.pelvis.transform = Transform3D(Basis(Vector3.UP, -turn), hip)
	_p.chest.transform = Transform3D(body, hip)
	var look := clampf(pitch, -1.1, 0.9) * 0.8 * (1.0 - _sit)
	var head := Basis(Vector3.RIGHT, look + swirl.y * 0.28 - 0.1 * _sit) * Basis(Vector3.BACK, swirl.x * 0.30 + sin(_time * 0.7) * 0.03)
	var neck := hip + body * Vector3(0, 0.525, 0)
	_p.head.transform = Transform3D(head, neck)
	_eyes.visible = not stunned
	_dizzy.visible = stunned
	_mouth.visible = not stunned
	# Beim Sprechen geht der Mund auf und zu.
	_mouth.scale.y = lerpf(_mouth.scale.y, 1.0 + (1.6 * absf(sin(_time * 11.0) * sin(_time * 4.3 + 1.0)) if talking else 0.0), 1.0 - exp(-delta * 25.0))
	_mouth.position.y = 0.080 * (1.0 - _mouth.scale.y)
	var blink := fmod(_time, 3.7)
	_eyes.scale.y = 0.12 if blink < 0.11 else 1.0
	_eyes.position.y = 0.122 * (1.0 - _eyes.scale.y)
	if _stars:
		_stars.visible = _sit > 0.35
		_stars.transform = Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.UP, _time * 3.6), neck + head * Vector3(0, 0.38, 0))
		for i in _stars.get_child_count():
			var star: Node3D = _stars.get_child(i)
			star.basis = Basis(Vector3.UP, -PI * 0.5 - TAU * i / 4.0) * Basis(Vector3.BACK, _time * 2.0 + i)

	# Beine
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var from := hip + Vector3(s * HIP_X, 0, 0)
		var pole := Vector3(s * 0.12, 0.0, -1.0).lerp(Vector3(s * 0.25, 1.0, -0.2), _sit)
		var q := _reach(from, feet[i], THIGH, SHIN, pole)
		_p["thigh%d" % i].transform = _bone(from, q[0], pole)
		_p["shin%d" % i].transform = _bone(q[0], q[1], pole)
		_p["foot%d" % i].transform = Transform3D(Basis(Vector3.UP, -s * 0.10) * Basis(Vector3.RIGHT, tilt[i]), q[1])

	_arms(delta, hip, body)


## Bei weiter Arbeit beugt sich die Figur vor
func _far() -> float:
	return clampf((global_position.distance_to(spot[0]) - 1.6) * 0.12, 0.0, 0.18) if spot.size() == 3 else 0.0


func _arms(delta: float, hip: Vector3, body: Basis) -> void:
	var aim := Vector3(0, sin(pitch), -cos(pitch))
	var ease_hand := 1.0 - exp(-delta * 28.0)
	_spin += delta * 26.0 * _work
	for i in 3:
		if _belt[i]:
			_belt[i].visible = i != tool
	# Linke Hand: schwingt mit, hilft bei der Arbeit, geht beim Sturz an den Helm
	var from := hip + body * Vector3(-SHOULDER.x, SHOULDER.y, 0)
	var free := Vector3(-0.05, -0.47 + 0.10 * _walk, -0.05 - sin(_phase) * 0.24 * _walk)
	free = free.lerp(aim * 0.36 + Vector3(0.12, -0.14, 0), _work * 0.8)
	free = free.lerp(Vector3(-0.34, 0.10 + 0.08 * sin(_time * 14.0), -0.12), _air).lerp(Vector3(0.09, 0.22, -0.06), _sit).lerp(Vector3(0.02, 0.18, -0.42), _climb)
	var goal := from + free
	goal.y = maxf(goal.y, 0.05)
	_hand[0] = goal if not _started else (_hand[0] as Vector3).lerp(goal, ease_hand)
	var pole := Vector3(-0.55, -0.6, 0.6)
	var q := _reach(from, _hand[0], UPPER, LOWER, pole)
	var front := aim.lerp(Vector3.FORWARD, 0.5)
	_p.upper0.transform = _bone(from, q[0], front)
	_p.lower0.transform = _bone(q[0], q[1], front)

	# Rechte Hand: trägt das Werkzeug. Bei der Arbeit liegt es an der Arbeitsstelle und der Arm fährt aus.
	from = hip + body * SHOULDER
	pole = Vector3(0.55, -0.6, 0.6)
	if grip_at != Vector3.INF:
		_arm.pose(from, grip_at, Vector3.UP, pole)
		_started = true
		return
	var grip := ToolPose.grip(tool, tier)
	free = Vector3(0.05, -0.34, -0.24 - sin(_phase + PI) * 0.08 * _walk)
	free = free.lerp(Vector3(0.34, 0.10 + 0.08 * sin(_time * 14.0 + 2.0), -0.12), _air * 0.35).lerp(Vector3(0.16, -0.40, 0.24), _sit).lerp(Vector3(-0.02, 0.18, -0.42), _climb)
	var hold := _hold()
	goal = from + free
	goal.y = maxf(goal.y, 0.05)
	_hand[1] = goal if not _started else (_hand[1] as Vector3).lerp(goal, ease_hand)
	var x := Transform3D(hold.scaled(Vector3.ONE * TOOL_SIZE), _hand[1] - hold * grip[0] * TOOL_SIZE)
	if _work > 0.01:
		x = _mix(x, _at_work(aim, from), _work)
	if _tool_key != tool * 10 + tier:
		_tool_key = tool * 10 + tier
		if _tool:
			_tool.queue_free()
		_tool = ToolModels.make(tool, tier)
		add_child(_tool)
	_tool.transform = x
	ToolPose.run(_tool, tool, tier, _time * 9.5 * _work, _spin)
	_arm.pose(from, x * grip[0], x.basis * grip[1], pole)
	_started = true


## Werkzeug locker in der Hand
func _hold() -> Basis:
	if tier > 1:
		return Basis(Vector3.RIGHT, -0.35) * ToolPose.carried(tool, tier)
	match tool:
		Plan.HAMMER: return Basis(Vector3.RIGHT, 0.40) * Basis(Vector3.UP, -PI * 0.5)
		Plan.SAW: return Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.UP, PI * 0.5)
	return Basis(Vector3.RIGHT, 0.9)


func _at_work(aim: Vector3, from: Vector3) -> Transform3D:
	var to := global_transform.affine_inverse()
	var at := from + aim * 0.75
	var n := -aim
	var along := Vector3.UP
	if spot.size() == 3:
		at = to * spot[0]
		n = (to.basis * spot[1]).normalized()
		along = (to.basis * spot[2]).normalized()
	elif tool == Plan.SAW:       # ohne bekannte Stelle: vor sich hin arbeiten
		n = Vector3.UP
		along = Vector3.FORWARD
	match tool:
		Plan.HAMMER: return ToolPose.hammer(tier, at, n, eye, Vector3.RIGHT, swing, TOOL_SIZE)
		Plan.SAW: return ToolPose.saw(tier, at, n, along, eye, _time * 9.5, TOOL_SIZE)
	return ToolPose.screw(tier, at, n, eye, Vector3.RIGHT, _spin, TOOL_SIZE)


static func _mix(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	if k > 0.98:
		return b
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)
	return Transform3D(Basis(q).scaled(Vector3.ONE * TOOL_SIZE), a.origin.lerp(b.origin, k))
