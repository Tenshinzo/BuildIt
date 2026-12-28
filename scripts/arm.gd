class_name Arm
extends Node3D
## Der rechte Arm des Roboters. Oberarm und Ellbogen sind fest, der Unterarm fährt wie eine Antenne aus,
## damit die Hand das Werkzeug auch an entfernten Stellen wirklich hält. Dieselbe Klasse zeichnet den Arm
## in der eigenen Ansicht und an den Figuren der Mitspieler.

const UPPER := 0.27
const SLEEVE := 0.17             ## festes Rohr am Ellbogen, aus dem die Stufen kommen
const STAGES := 4
const WRIST := 0.062             ## vom Griff bis zum Handgelenk
const BONE := [Vector2(0.024, 0.0), Vector2(0.034, 0.03), Vector2(0.026, 0.11), Vector2(0.030, 0.20), Vector2(0.020, 0.25)]

var _upper := Node3D.new()
var _sleeve := Node3D.new()
var _stages: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _hand := Node3D.new()
var _fingers: MeshInstance3D
static var _m := {}


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _m.is_empty():
		_build()
	for n: Node3D in [_upper, _sleeve, _hand]:
		add_child(n)
	for q in _m.upper:
		Robot._show(_upper, q[0], q[1])
	for q in _m.sleeve:
		Robot._show(_sleeve, q[0], q[1])
	for i in STAGES:
		_stages.append(Robot._show(self, _m.stage, Mats.bright()))
		_rings.append(Robot._show(self, _m.ring, Mats.brass() if i == STAGES - 1 else Mats.dark()))
	Robot._show(_hand, _m.back, _m.cream)
	_fingers = Robot._show(_hand, _m.fingers, Mats.dark())


func set_shadow(on: bool) -> void:
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func gloves(on: bool) -> void:
	_fingers.material_override = glove() if on else Mats.dark()


static func glove() -> Material:
	if not _m.has("glove"):
		_m.glove = Mats.paint(Color(0.62, 0.40, 0.19), 0.75)
	return _m.glove


static func _build() -> void:
	var cream := Mats.paint(Color(0.80, 0.74, 0.62), 0.42)
	_m.cream = cream
	# Knochen zeigen nach -y wie bei Robot._bone.
	var a := MeshKit.new()
	a.lathe(Vector3(0, -UPPER, 0), BONE, 20)
	var b := MeshKit.new()
	Robot._ball(b, Vector3(0, -UPPER, 0), 0.036)
	b.tube(MeshKit.seg(Vector3.ZERO, Vector3(0, -UPPER, 0)), 0.014, 10)
	_m.upper = [[a.mesh(), cream], [b.mesh(), Mats.dark()]]
	a = MeshKit.new()
	a.lathe(Vector3(0, -SLEEVE, 0), [Vector2(0.021, 0.0), Vector2(0.031, 0.003), Vector2(0.031, 0.022), Vector2(0.027, 0.028), Vector2(0.030, 0.11), Vector2(0.018, SLEEVE - 0.015)], 24)
	b = MeshKit.new()
	b.lathe(Vector3(0, -SLEEVE + 0.040, 0), [Vector2(0.026, 0), Vector2(0.0315, 0.002), Vector2(0.0315, 0.010), Vector2(0.026, 0.012)], 24)
	b.tube(MeshKit.seg(Vector3.ZERO, Vector3(0, -SLEEVE + 0.01, 0)), 0.013, 10)
	_m.sleeve = [[a.mesh(), cream], [b.mesh(), Mats.dark()]]
	a = MeshKit.new()            # eine Stufe, 1 m lang mit Radius 1, wird passend gestreckt
	a.lathe(Vector3(0, -1, 0), [Vector2(1, 0), Vector2(1, 1)], 18)
	_m.stage = a.mesh()
	a = MeshKit.new()
	a.lathe(Vector3(0, -0.5, 0), [Vector2(0.85, 0), Vector2(1.18, 0.12), Vector2(1.18, 0.88), Vector2(0.85, 1)], 18)
	_m.ring = a.mesh()
	# Faust um einen Griff entlang y, das Handgelenk liegt bei +z
	a = MeshKit.new()
	a.box(Vector3(0, 0, 0.040), Vector3(0.050, 0.086, 0.022), Basis(), 0.009)
	a.lathe(Vector3(0, 0.044, 0.030), [Vector2(0.0, 0.0), Vector2(0.012, 0.002), Vector2(0.0, 0.008)], 12)
	_m.back = a.mesh()
	b = MeshKit.new()
	b.box(Vector3(0, 0, 0.028), Vector3(0.040, 0.078, 0.014), Basis(), 0.006)
	Robot._ball(b, Vector3(0, 0, WRIST), 0.024)
	for i in 3:
		var arc := PackedVector3Array()
		for k in 10:
			var t := lerpf(0.50, 4.9, k / 9.0)
			arc.append(Vector3(sin(t) * 0.030, (i - 1) * 0.027, cos(t) * 0.030))
		b.tube(arc, 0.0115, 10)
		Robot._ball(b, arc[0], 0.0135)
		Robot._ball(b, arc[9], 0.0113)
	var thumb := PackedVector3Array()
	for k in 7:
		var t := lerpf(-0.6, -2.7, k / 6.0)
		thumb.append(Vector3(sin(t) * 0.033, 0.030 + k * 0.004, cos(t) * 0.033))
	b.tube(thumb, 0.0115, 10)
	Robot._ball(b, thumb[6], 0.0113)
	_m.fingers = b.mesh()


## Alles im Raum des Elternknotens. grip: Mitte des Griffs, axis: Richtung des Griffs.
func pose(shoulder: Vector3, grip: Vector3, axis: Vector3, pole: Vector3, size := 1.0) -> void:
	axis = axis.normalized()
	# Das Handgelenk zeigt zur Schulter, soweit der Griff es zulässt.
	var back := (shoulder - grip).normalized() * 0.8 + Vector3.DOWN * 0.35
	back -= axis * back.dot(axis)
	back = back.normalized() if back.length() > 0.02 else axis.cross(Vector3.RIGHT).normalized()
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
