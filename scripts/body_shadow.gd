class_name BodyShadow
extends Node3D
## Einfache Figur mit Helm, die man selbst nie sieht: Sie wirft nur den Schatten zum Werkzeug.
## Für den Mehrspieler kann hier später das richtige Modell mit "nur Schatten" stehen.

const LAYER := 2           ## eigene Ebene, damit die Stirnlampe sie auslässt
const HIP := 0.92
const SHOULDER := 1.42

var player: Player
var _limbs: Array[MeshInstance3D] = []


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10      # nach Kamera und Werkzeug
	var body := MeshKit.new()
	body.xf = Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.62)), Vector3())
	body.lathe(Vector3(), [Vector2(0, 0.84), Vector2(0.15, 0.86), Vector2(0.15, 1.02), Vector2(0.20, 1.34), Vector2(0.17, 1.46), Vector2(0.06, 1.50), Vector2(0.055, 1.56), Vector2(0, 1.56)], 14)
	body.xf = Transform3D()
	body.lathe(Vector3(), [Vector2(0, 1.52), Vector2(0.075, 1.55), Vector2(0.095, 1.64), Vector2(0.17, 1.675), Vector2(0.125, 1.70), Vector2(0.115, 1.76), Vector2(0.07, 1.81), Vector2(0, 1.825)], 16)
	_add(body.mesh())
	var limb := CylinderMesh.new()      # Länge 1, wird zwischen zwei Gelenke gespannt
	limb.top_radius = 0.045
	limb.bottom_radius = 0.055
	limb.height = 1.0
	limb.radial_segments = 8
	limb.rings = 1
	for i in 8:
		_limbs.append(_add(limb))


func _add(mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.layers = LAYER
	add_child(m)
	return m


func _process(_delta: float) -> void:
	var at := player.get_global_transform_interpolated().origin - Vector3(0, player._eye_lag, 0)
	global_transform = Transform3D(Basis(Vector3.UP, player.yaw), at)
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	var swing := sin(player._bob) * clampf(v / 4.0, 0.0, 1.3) * 0.30
	var air := 0.0 if player.is_on_floor() else 0.16
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		var step := swing * side
		_bend(s * 2, Vector3(side * 0.10, HIP, 0), Vector3(side * 0.11, 0.05 + maxf(0.0, step) * 0.35 + air, -step + air * 0.5), 0.46, Vector3(0, 0, -1))
		var hand := Vector3(side * 0.27, 0.86, -0.06 + step * 0.7)
		if s == 1 and player.hand != Vector3.INF:
			hand = to_local(player.hand)
		_bend(4 + s * 2, Vector3(side * 0.21, SHOULDER, 0), hand, 0.31, Vector3(side * 0.4, -1, 0.4))


## Zwei gleich lange Glieder von a nach b, das Gelenk knickt in Richtung "out".
func _bend(i: int, a: Vector3, b: Vector3, length: float, out: Vector3) -> void:
	var d := (b - a).limit_length(length * 1.98)
	var dir := d.normalized()
	var side := (out - dir * out.dot(dir)).normalized()
	var joint := a + d * 0.5 + side * sqrt(maxf(length * length - d.length_squared() * 0.25, 0.0))
	_span(_limbs[i], a, joint)
	_span(_limbs[i + 1], joint, a + d)


func _span(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	var x := y.cross(Vector3.BACK if absf(y.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	m.transform = Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5)
