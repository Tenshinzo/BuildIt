class_name Warp
extends MeshInstance3D
## Lichtsäule beim Rückruf, einmal am alten und einmal am neuen Ort. Entfernt sich selbst.

const TIME := 0.8                ## ganzer Rückruf in Sekunden, versetzt wird in der Mitte

var _t := 0.0
var _leaving := true
static var _tube: Mesh


static func show_at(parent: Node, feet: Vector3, leaving: bool) -> void:
	var w := Warp.new()
	w._leaving = leaving
	w.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(w)
	w.global_transform = Transform3D(Basis(), feet)


## Wie stark die Figur bei diesem Verlauf (0 bis 1) zum Strahl zusammengezogen ist
static func pinch(t: float) -> float:
	return smoothstep(0.24, 0.44, t) * (1.0 - smoothstep(0.56, 0.76, t))


func _ready() -> void:
	if _tube == null:
		var c := CylinderMesh.new()
		c.top_radius = 0.46
		c.bottom_radius = 0.46
		c.height = 2.3
		c.cap_top = false
		c.cap_bottom = false
		c.radial_segments = 48
		c.rings = 16
		var st := SurfaceTool.new()
		st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 1.15, 0)))
		_tube = st.commit()
	mesh = _tube
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/warp.gdshader")
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 3.6, 1.2))
	_process(0.0)


func _process(delta: float) -> void:
	_t += delta / (TIME * 0.5)
	(material_override as ShaderMaterial).set_shader_parameter("k", clampf(_t if _leaving else 1.0 - _t, 0.0, 1.0))
	if _t >= 1.0:
		queue_free()
