class_name Cigarette
extends Node3D
## Zigarette für die Pause: Filter am Ursprung, die Glut zeigt nach -z. Dazu ein dünner Rauchfaden und der ausgeatmete Rauch.

const LONG := 0.105

var breath := _smoke(16, 2.4, 0.16, 0.20, Vector2(0.25, 0.45), 11.0)      ## steht vor dem Mund, setzt robot.gd
var _wisp := _smoke(14, 2.8, 0.05, 0.16, Vector2(0.05, 0.10), 5.0)
var _ember := MeshInstance3D.new()
var _flame := MeshInstance3D.new()


func _init() -> void:
	_rod(0.030, 0.0068, -0.015, Mats.paint(Color(0.80, 0.48, 0.20), 0.8))
	_rod(LONG - 0.036, 0.0064, -0.030 - (LONG - 0.036) * 0.5, Mats.paint(Color(0.93, 0.92, 0.88), 0.8))
	_ember = _rod(0.007, 0.0066, -LONG + 0.003, Mats.glowing(Color(1.0, 0.32, 0.08), 2.0))
	var s := SphereMesh.new()
	s.radius = 0.008
	s.height = 0.034
	_flame.mesh = s
	_flame.material_override = Mats.glowing(Color(1.0, 0.66, 0.22), 4.0)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.position = Vector3(0, -0.004, -LONG - 0.004)
	add_child(_flame)
	_wisp.position.z = -LONG
	add_child(_wisp)


func _rod(long: float, thick: float, z: float, mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = thick
	c.bottom_radius = thick
	c.height = long
	c.radial_segments = 16
	c.rings = 1
	var m := MeshInstance3D.new()
	m.mesh = c
	m.material_override = mat
	m.rotation.x = PI * 0.5
	m.position.z = z
	add_child(m)
	return m


## lit: brennt schon, draw: Zug von 0 bis 1, flame: Flamme zum Anzünden
func burn(lit: bool, draw: float, flame: bool) -> void:
	_ember.visible = lit
	_ember.scale = Vector3.ONE * (1.0 + 0.25 * draw)
	_ember.transparency = 0.35 * (1.0 - draw)
	_wisp.emitting = lit and is_visible_in_tree()
	_flame.visible = flame
	_flame.scale.y = 1.0 + 0.2 * sin(Time.get_ticks_msec() * 0.03)


static func _smoke(count: int, life: float, alpha: float, size: float, push: Vector2, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 1, 0) if count == 14 else Vector3(0, 0.15, -1)
	m.spread = spread
	m.initial_velocity_min = push.x
	m.initial_velocity_max = push.y
	m.damping_min = 0.10
	m.damping_max = 0.16
	m.gravity = Vector3(0.02, 0.07, 0.0)
	m.scale_min = 0.7
	m.scale_max = 1.2
	var c := Curve.new()                  # wird im Aufsteigen breiter
	c.add_point(Vector2(0, 0.12))
	c.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(0.80, 0.83, 0.88, alpha)
	look.roughness = 1.0
	look.metallic_specular = 0.0
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	look.albedo_texture = soft
	q.material = look
	p.draw_pass_1 = q
	p.amount = count
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
