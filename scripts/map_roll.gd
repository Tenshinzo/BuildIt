class_name MapRoll
extends Node3D
## Blaupausenrolle auf dem Boden. Ursprung: Mitte des nahen Rands, die Karte liegt in Richtung -z und wird
## von dort gelesen, wo die Figur kniet. Ein einziger Wert steuert alles: progress läuft beim Ausrollen
## von 0 auf 1 und beim Einrollen zurück.

const SIZE := Vector2(1.5, 1.0)
const AHEAD := 0.50              ## so weit vor den Füßen liegt der nahe Rand
const TIME := 1.7                ## empfohlene Dauer in Sekunden
const LAY := 0.22                ## bis hier wird die Rolle erst hingelegt

var progress := 0.0:
	set(v):
		progress = clampf(v, 0.0, 1.0)
		_update()

var _sheet := MeshInstance3D.new()
var _mat := ShaderMaterial.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := PlaneMesh.new()
	m.size = SIZE
	m.subdivide_depth = 260
	m.subdivide_width = 6
	_mat.shader = load("res://shaders/map_roll.gdshader")
	_mat.set_shader_parameter("len", SIZE.y)
	m.material = _mat
	_sheet.mesh = m
	_sheet.custom_aabb = AABB(Vector3(-SIZE.x * 0.5, -0.05, -SIZE.y - 0.05), Vector3(SIZE.x, 0.20, SIZE.y + 0.10))
	_sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_sheet)


func _ready() -> void:
	_update()


func _exit_tree() -> void:
	get_tree().call_group("meadow", "flatten", get_instance_id(), Vector3.ZERO, 0.0)


## Was auf der Karte zu sehen ist, Seitenverhältnis 3 zu 2, zum Beispiel aus einem SubViewport
func show_map(t: Texture2D) -> void:
	_mat.set_shader_parameter("map", t)
	_mat.set_shader_parameter("has_map", t != null)


## Vor die Füße einer Figur legen
func lay(feet: Vector3, yaw: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw), feet) * Transform3D(Basis(), Vector3(0, 0.012, -AHEAD))
	_update()


static func _open(t: float) -> float:
	return smoothstep(LAY, 1.0, t)


static func _lift(t: float) -> Vector3:
	return Vector3(0, 0.42, 0.12) * (1.0 - smoothstep(0.0, LAY, t))


func _update() -> void:
	_sheet.position = _lift(progress)
	_mat.set_shader_parameter("open", _open(progress))
	if is_inside_tree():
		get_tree().call_group("meadow", "flatten", get_instance_id(), global_transform * Vector3(0, 0, -SIZE.y * 0.5), 1.08 if progress > LAY * 0.5 else 0.0)


## Wo eine Hand der knienden Figur anfasst (Raum der Figur), side ist -1 für links. Erst schiebt sie die Rolle, dann hält sie den nahen Rand fest.
static func grip(t: float, side: float) -> Vector3:
	var f := _open(t) * SIZE.y
	var roll := _lift(t) + Vector3(side * 0.24, 0.055, -minf(f, 0.36) + 0.02)
	return Vector3(0, 0.012, -AHEAD) + roll.lerp(Vector3(side * 0.36, 0.025, -0.05), smoothstep(0.34, 0.60, f))
