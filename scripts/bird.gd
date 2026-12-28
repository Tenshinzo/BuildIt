class_name Bird
extends Node3D
## Ein Rotkehlchen, das ins fertige Vogelhaus einzieht: anfliegen, landen, sich umsehen.

const FLIGHT := 4.5

var perch := Vector3()
var _time := 0.0
var _wings: Array[Node3D] = []
var _head := Node3D.new()
var _look := 0.0
var _hop := 9.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var brown := Mats.paint(Color(0.23, 0.17, 0.11), 0.9)
	var red := Mats.paint(Color(0.80, 0.24, 0.06), 0.9)
	var pale := Mats.paint(Color(0.72, 0.68, 0.60), 0.9)
	var dark := Mats.paint(Color(0.03, 0.025, 0.02), 0.35)
	var ball := func(r: float) -> Array:
		var pr := []
		for i in 13:
			var a := -PI * 0.5 + PI * i / 12.0
			pr.append(Vector2(maxf(cos(a) * r, 0.0), sin(a) * r))
		return pr
	# Der Vogel schaut nach +Z
	var m := MeshKit.new()
	m.xf = Transform3D(Basis(Vector3.RIGHT, 0.95) * Basis().scaled(Vector3(1, 1.45, 1)), Vector3(0, 0.062, 0))
	m.lathe(Vector3(), ball.call(0.036), 18)
	m.xf = Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 0.060, -0.068))
	m.box(Vector3(), Vector3(0.026, 0.006, 0.075), Basis(), 0.002)
	_put(m, brown, self)
	m = MeshKit.new()
	m.xf = Transform3D(Basis().scaled(Vector3(0.9, 1.0, 0.9)), Vector3(0, 0.077, 0.018))
	m.lathe(Vector3(), ball.call(0.034), 18)
	_put(m, red, self)
	m = MeshKit.new()
	m.xf = Transform3D(Basis().scaled(Vector3(0.85, 0.8, 0.95)), Vector3(0, 0.046, 0.002))
	m.lathe(Vector3(), ball.call(0.034), 18)
	_put(m, pale, self)
	m = MeshKit.new()
	for x: float in [-0.012, 0.012]:
		m.tube(MeshKit.seg(Vector3(x, 0.0, 0.004), Vector3(x, 0.03, 0.0)), 0.0018, 6)
		m.tube(MeshKit.seg(Vector3(x, 0.001, -0.008), Vector3(x, 0.001, 0.018)), 0.0016, 6)
	_put(m, dark, self)
	_head.position = Vector3(0, 0.103, 0.020)
	add_child(_head)
	m = MeshKit.new()
	m.lathe(Vector3(), ball.call(0.026), 18)
	_put(m, brown, _head)
	m = MeshKit.new()
	m.xf = Transform3D(Basis(), Vector3(0, -0.007, 0.006))
	m.lathe(Vector3(), ball.call(0.0235), 18)
	_put(m, red, _head)
	m = MeshKit.new()
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.0, 0.026))
	m.lathe(Vector3(), [Vector2(0.0048, 0), Vector2(0.003, 0.009), Vector2(0, 0.017)], 8)
	for x: float in [-1.0, 1.0]:
		m.xf = Transform3D(Basis(), Vector3(x * 0.0205, 0.006, 0.0165))
		m.lathe(Vector3(), ball.call(0.0042), 10)
	_put(m, dark, _head)
	for x: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(x * 0.026, 0.076, 0.004)
		add_child(w)
		m = MeshKit.new()
		m.box(Vector3(x * 0.004, -0.010, -0.026), Vector3(0.007, 0.034, 0.082), Basis(Vector3.RIGHT, -0.30), 0.003)
		_put(m, brown, w)
		_wings.append(w)
	position = _path(0.0)


func _put(m: MeshKit, mat: Material, parent: Node3D) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m.mesh()
	i.material_override = mat
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(i)


func _path(t: float) -> Vector3:
	var a := perch + Vector3(-13.0, 8.0, -4.0)
	var b := perch + Vector3(-3.0, 0.4, 9.0)
	return a.bezier_interpolate(b, perch + Vector3(0.5, 0.9, 1.4), perch, t)


func _process(delta: float) -> void:
	_time += delta
	if _time < FLIGHT:
		var t := 1.0 - pow(1.0 - _time / FLIGHT, 1.7)
		position = _path(t)
		var d := _path(minf(t + 0.02, 1.0)) - _path(t - 0.02)
		rotation = Vector3(0, atan2(d.x, d.z), 0)
		for i in 2:
			_wings[i].rotation.z = (1.0 if i == 1 else -1.0) * (1.1 + sin(_time * 42.0) * 0.9)
		return
	_hop -= delta
	if _hop < 0.0:
		_hop = randf_range(1.2, 3.5)
		_look = randf_range(-1.0, 1.0)
	var up := maxf(0.0, sin(clampf(_hop / 0.22, 0.0, 1.0) * PI)) * 0.018 if _look > 0.4 else 0.0
	position = perch + Vector3(0, up, 0)
	rotation.y = lerp_angle(rotation.y, 0.55, 1.0 - exp(-delta * 6.0))
	_head.rotation.y = lerpf(_head.rotation.y, _look, 1.0 - exp(-delta * 18.0))
	for w in _wings:
		w.rotation.z = lerpf(w.rotation.z, 0.0, 1.0 - exp(-delta * 10.0))
