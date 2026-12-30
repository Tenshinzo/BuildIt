class_name Arm
extends Node3D
## Der rechte Arm des Roboters. Oberarm und Ellbogen sind fest, der Unterarm fährt wie eine Antenne aus,
## damit die Hand das Werkzeug auch an entfernten Stellen wirklich hält. Dieselbe Klasse zeichnet den Arm
## in der eigenen Ansicht und an den Figuren der Mitspieler.

const UPPER := 0.27
const SLEEVE := 0.17             ## festes Rohr am Ellbogen, aus dem die Stufen kommen
const STAGES := 4
const WRIST := 0.062             ## vom Griff bis zum Handgelenk

var _upper := Node3D.new()
var _sleeve := Node3D.new()
var _stages: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _hand := Node3D.new()
var _fingers: MeshInstance3D
var _cuff: MeshInstance3D
static var _m := {}


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _m.is_empty():
		_build()
	for n: Node3D in [_upper, _sleeve, _hand]:
		add_child(n)
	Robot._show(_upper, Craft.mesh("Oberarm_rechts", "arm"))
	Robot._show(_sleeve, Craft.mesh("Unterarm_rechts", "arm"))
	for i in STAGES:
		_stages.append(Robot._show(self, _m.stage, Mats.bright()))
		_rings.append(Robot._show(self, _m.ring, Mats.brass() if i == STAGES - 1 else Mats.dark()))
	Robot._show(_hand, Craft.mesh("Faust", "arm"))
	_fingers = Robot._show(_hand, Craft.mesh("Faust_Finger", "arm"))


func set_shadow(on: bool) -> void:
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## climb: Kletterhandschuhe aus Gummi mit Manschette
func gloves(on: bool, climb := false) -> void:
	_fingers.material_override = Mats.rubber() if climb else glove() if on else null
	if climb and _cuff == null:
		_cuff = Robot._show(_hand, Robot.gear("Klettermanschette_rechts"))
		_cuff.layers = _fingers.layers
		_cuff.cast_shadow = _fingers.cast_shadow
	if _cuff:
		_cuff.visible = climb


## Leder für Teile ohne Craft-Oberfläche
static func leather() -> Material:
	if not _m.has("leather"):
		_m.leather = Mats.paint(Color(0.62, 0.40, 0.19), 0.75)
	return _m.leather


## Lederhandschuh: dieselbe Hand, nur die Farben von Schale und Guss sind Leder
static func glove() -> Material:
	if not _m.has("glove"):
		var m: ShaderMaterial = Craft.material("arm").duplicate()
		var all: Array = m.get_shader_parameter("palette").duplicate()
		all[15] = Color(0.60, 0.38, 0.17)
		all[16] = Color(0.34, 0.20, 0.09)
		all[7] = Color(0.22, 0.13, 0.07)
		m.set_shader_parameter("palette", all)
		_m.glove = m
	return _m.glove


## Nur die ausfahrenden Stufen entstehen hier, weil sie je nach Entfernung gestreckt werden. Der Rest ist aus Blender.
static func _build() -> void:
	var a := MeshKit.new()       # 1 m lang mit Radius 1
	a.lathe(Vector3(0, -1, 0), [Vector2(1, 0), Vector2(1, 1)], 32)
	_m.stage = a.mesh()
	a = MeshKit.new()
	a.lathe(Vector3(0, -0.5, 0), [Vector2(0.85, 0), Vector2(1.10, 0.04), Vector2(1.18, 0.16), Vector2(1.18, 0.84), Vector2(1.10, 0.96), Vector2(0.85, 1)], 32)
	_m.ring = a.mesh()


## Alles im Raum des Elternknotens. grip: Mitte des Griffs, axis: Richtung des Griffs, dorthin zeigen Daumen und Zeigefinger, twist: so weit dreht die Hand sich um ihn.
func pose(shoulder: Vector3, grip: Vector3, axis: Vector3, pole: Vector3, size := 1.0, twist := 0.0) -> void:
	axis = axis.normalized()
	# Das Handgelenk zeigt zur Schulter, soweit der Griff es zulässt.
	var to := (shoulder - grip).normalized()
	# Läuft der Griff vom Arm weg nach vorn wie bei der Säge, liegt die Hand von oben darauf. Von unten wäre sie verdreht: Finger innen, Daumen außen.
	var back := to * 0.8 + Vector3.DOWN * lerpf(0.35, -1.0, smoothstep(0.40, 0.75, -axis.dot(to)))
	back -= axis * back.dot(axis)
	back = back.normalized() if back.length() > 0.02 else axis.cross(Vector3.RIGHT).normalized()
	if twist != 0.0:
		back = back.rotated(axis, twist)
	_hand.transform = Transform3D(Basis(axis.cross(back), axis, back) * Basis().scaled(Vector3.ONE * size), grip)
	var wrist := grip + back * WRIST * size
	var far := shoulder.distance_to(wrist)
	var lower := maxf(SLEEVE + 0.075, far - UPPER * 0.93)
	var q := Robot._reach(shoulder, wrist, UPPER, lower, pole)
	var elbow: Vector3 = q[0]
	_upper.transform = Robot._bone(shoulder, elbow, pole)
	var bone := Robot._bone(elbow, wrist, pole)
	_sleeve.transform = bone
	var rest := maxf(elbow.distance_to(wrist) - SLEEVE, 0.01) / STAGES
	for i in STAGES:
		var r := 0.0205 - i * 0.0032
		_stages[i].transform = bone * Transform3D(Basis().scaled(Vector3(r, rest, r)), Vector3(0, -SLEEVE - rest * i, 0))
		_rings[i].transform = bone * Transform3D(Basis().scaled(Vector3(r, 0.012, r)), Vector3(0, -SLEEVE - rest * (i + 1) + 0.006, 0))
