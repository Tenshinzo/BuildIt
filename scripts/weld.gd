class_name Weld
extends Node3D
## Schweißen, soweit man es sieht: das Set zum Hinstellen, der Brenner in der eigenen Hand, Schlauch, Lichtbogen und
## Schutzfenster. Mitspieler zeichnet robot.gd mit denselben Bausteinen.
## Gesteuert wird alles über player.welding, player.arc und player.seam.

const HANDLE := Vector3(0, 0.330, 0)                 ## Tragebügel, im Raum des Sets
const SOCKET := Vector3(0.044, 0.078, -0.190)        ## dort steckt der Schlauch
const GRIP := Vector3(0, 0.158, 0.135)               ## Hand am Brenner, dessen Drahtspitze im Ursprung liegt
const AXIS := Vector3(0, 0.22, 0.975)
const TAIL := Vector3(0, 0.173, 0.256)

var game: Node
var _torch: MeshInstance3D
var _arm := Arm.new()
var _pose := Transform3D()
var _raise := 0.0
var _was := false
var _lid := 0.0
var _time := 0.0
var _last_cam := Transform3D()
var _flash := Flash.new()
var _pane := Pane.new()


## Das Schweiß-Set, steht mit der Unterseite auf 0. Vorn ist -z.
static func kit() -> Node3D:
	var n := Node3D.new()
	Robot._show(n, Robot.gear("Schweissset"))
	return n


## Brenner in Ruhe: Spitze nach vorn, der Griff läuft nach hinten in die Hand
static func resting(at: Vector3, pitch := 0.0) -> Transform3D:
	var b := Basis(Vector3.RIGHT, 1.02 + pitch)
	return Transform3D(b, at - b * GRIP)


## Brenner an der Naht. Er steht schräg, der Griff zeigt zum Auge, und die Spitze pendelt leicht über die Naht.
static func torch(at: Vector3, n: Vector3, along: Vector3, eye: Vector3, side: Vector3, time: float, size: float) -> Transform3D:
	var z := ToolPose._down(at, n, eye + side * 0.45, side)
	var b := Basis(n.cross(z), n, z)
	b = Basis(b.x.normalized(), -0.55) * b
	return Transform3D(b.scaled(Vector3.ONE * size), at + n * 0.004 + n.cross(along) * 0.004 * sin(time * 9.0))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 5         # nach worker.gd, vor der eigenen Figur
	top_level = true
	add_child(_arm)
	_arm.set_shadow(false)
	_arm.visible = false
	add_child(_flash)
	_pane.visible = false
	game.ui.add_child(_pane)
	game.ui.move_child(_pane, 0)


func _process(delta: float) -> void:
	var p: Player = game.player
	var on := p.welding
	var burning := on and p.arc and p.seam.size() == 3
	game.sounds.weld(game.site.tier(p.pid, Plan.WELD) if burning else -1, p.seam_done)
	if on and burning != _was:
		game.sounds.play("visor_down" if burning else "visor_up", 1.0, 0.0 if burning else -4.0)
	_was = burning
	_flash.burn(burning, p.seam[0] if burning else Vector3.ZERO, p.seam[1] if burning else Vector3.UP, delta)
	_lid = move_toward(_lid, 1.0 if burning else 0.0, delta * 5.0)
	_pane.visible = _lid > 0.0
	if _pane.visible:
		_pane.slide(smoothstep(0.0, 1.0, _lid))
	_arm.visible = on
	if _torch:
		_torch.visible = on
	if not on:
		_raise = 0.0
		p.hose_end = Vector3.INF
		return
	if _torch == null:
		_torch = Robot._show(self, Robot.gear("Schweissbrenner"))
		_torch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_time += delta
	var cam := p.cam.global_transform
	var off := Vector3(cos(p._bob) * 0.006, sin(p._bob * 2.0) * 0.006 - 0.45 * (1.0 - smoothstep(0.0, 1.0, _raise)), 0)
	var goal := cam * Transform3D(Basis(Vector3.UP, 0.20), Vector3.ZERO) * resting(Vector3(0.17, -0.20, -0.46) + off)
	var quick := 16.0
	if burning:
		var away := cam.origin.distance_to(p.seam[0])
		goal = torch(p.seam[0], p.seam[1], p.seam[2], cam.origin, cam.basis.x, _time, 1.10 + 0.15 * away)
		quick = 30.0
	if _raise == 0.0:
		_pose = goal
	elif not burning:
		_pose = cam * _last_cam.affine_inverse() * _pose
	_raise = move_toward(_raise, 1.0, delta * 4.0)
	_last_cam = cam
	_pose = _pose.interpolate_with(goal, 1.0 - exp(-delta * quick))
	_torch.global_transform = _pose
	p.hand = _pose * GRIP
	p.hose_end = _pose * TAIL
	_arm.gloves(game.site.has(p.pid, "t0"))
	_arm.pose(cam * Worker.SHOULDER, p.hand, _pose.basis * -AXIS, cam.basis * Vector3(0.7, -1.0, 0.1), lerpf(1.0, _pose.basis.get_scale().x, 0.5))


## Schlauch vom Set zum Brenner. Er hängt durch und wird nur neu gerechnet, wenn sich ein Ende bewegt.
class Hose extends MeshInstance3D:
	const RINGS := 14
	const SIDES := 8
	const THICK := 0.0075
	var _from := Vector3.INF
	var _to := Vector3.INF
	var _im := ImmediateMesh.new()

	func _init() -> void:
		mesh = _im
		material_override = Mats.rubber()
		gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	func lay(from: Vector3, out: Vector3, to: Vector3, back: Vector3) -> void:
		if from.distance_to(_from) + to.distance_to(_to) < 0.0015:
			return
		_from = from
		_to = to
		var pull := clampf(from.distance_to(to) * 0.45, 0.12, 0.60)
		var a := from + out * pull + Vector3.DOWN * 0.10
		var b := to + back * pull + Vector3.DOWN * 0.16
		var rows := []
		for i in RINGS + 1:
			var t := float(i) / RINGS
			var at := from.bezier_interpolate(a, b, to, t)
			var dir := from.bezier_derivative(a, b, to, t).normalized()
			var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
			var up := side.cross(dir)
			var ring := []
			for k in SIDES + 1:
				var n := side * cos(TAU * k / SIDES) + up * sin(TAU * k / SIDES)
				ring.append([at + n * THICK, n])
			rows.append(ring)
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in RINGS:
			for k in SIDES:
				for q: Array in [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i][k], rows[i + 1][k + 1], rows[i + 1][k]]:
					_im.surface_set_normal(q[1])
					_im.surface_add_vertex(q[0])
		_im.surface_end()


## Lichtbogen: heller Punkt, Licht und Funken. Das Licht schwankt nur leicht, damit es nicht blitzt.
class Flash extends Node3D:
	var _light := OmniLight3D.new()
	var _core := MeshInstance3D.new()
	var _sparks := GPUParticles3D.new()
	var _smoke := GPUParticles3D.new()
	var _glow := 0.0
	var _t := 0.0

	func _init() -> void:
		top_level = true
		visible = false
		_light.light_color = Color(0.62, 0.80, 1.0)
		_light.omni_range = 5.0
		_light.shadow_enabled = false
		add_child(_light)
		var s := SphereMesh.new()
		s.radius = 0.011
		s.height = 0.022
		s.radial_segments = 16
		s.rings = 8
		_core.mesh = s
		_core.material_override = Mats.glowing(Color(0.75, 0.88, 1.0), 14.0)
		_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_core)
		_setup(_sparks, 46, 0.55, 62.0, Vector2(1.0, 3.2), Vector3(0, -7.0, 0))
		var b := BoxMesh.new()
		b.size = Vector3(0.0035, 0.024, 0.0035)
		b.material = Mats.glowing(Color(1.0, 0.62, 0.22), 9.0)
		_sparks.draw_pass_1 = b
		(_sparks.process_material as ParticleProcessMaterial).particle_flag_align_y = true
		_setup(_smoke, 12, 1.6, 14.0, Vector2(0.15, 0.35), Vector3(0, 0.25, 0))
		var q := QuadMesh.new()
		q.size = Vector2(0.10, 0.10)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_color = Color(0.75, 0.79, 0.85, 0.10)
		var round_ := GradientTexture2D.new()
		round_.fill = GradientTexture2D.FILL_RADIAL
		round_.fill_from = Vector2(0.5, 0.5)
		round_.fill_to = Vector2(0.5, 0.0)
		round_.gradient = Gradient.new()
		round_.gradient.set_color(0, Color.WHITE)
		round_.gradient.set_color(1, Color(1, 1, 1, 0))
		m.albedo_texture = round_
		q.material = m
		_smoke.draw_pass_1 = q

	func _setup(p: GPUParticles3D, count: int, life: float, spread: float, push: Vector2, gravity: Vector3) -> void:
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3.UP
		m.spread = spread
		m.initial_velocity_min = push.x
		m.initial_velocity_max = push.y
		m.gravity = gravity
		m.scale_min = 0.5
		m.scale_max = 1.4
		var c := Curve.new()
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0.1))
		var ct := CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
		p.process_material = m
		p.amount = count
		p.lifetime = life
		p.emitting = false
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)

	func burn(on: bool, at: Vector3, n: Vector3, delta: float) -> void:
		_sparks.emitting = on
		_smoke.emitting = on
		_glow = move_toward(_glow, 1.0 if on else 0.0, delta * 9.0)
		_core.visible = on
		_light.light_energy = _glow * 2.6
		if not on:
			_t = maxf(_t - delta, 0.0)
			visible = _t > 0.0          # die letzten Funken noch fallen lassen
			return
		visible = true
		_t = 1.7
		var time := Time.get_ticks_msec() * 0.001
		var k := 1.0 + 0.10 * sin(time * 31.0) + 0.06 * sin(time * 53.0)
		_light.light_energy *= k
		_core.scale = Vector3.ONE * k
		global_transform = Transform3D(Worker._up_basis(n), at + n * 0.006)
		_light.position = Vector3(0, 0.10, 0)


## Blick durchs heruntergeklappte Visier: getönte Scheibe mit dunklem Rand, der von oben hereinfährt
class Pane extends Control:
	var _k := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func slide(k: float) -> void:
		_k = k
		queue_redraw()

	func _draw() -> void:
		var drop := -size.y * 1.15 * (1.0 - _k)
		var edge := size * Vector2(0.045, 0.07)
		var hole := Rect2(edge + Vector2(0, drop), size - edge * 2.0)
		draw_rect(hole, Color(0.01, 0.10, 0.05, 0.42))
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.border_color = Color(0.016, 0.018, 0.022)
		rim.set_border_width_all(int(size.x * 0.25))
		rim.set_corner_radius_all(int(size.x * 0.25 + 60.0))
		draw_style_box(rim, hole.grow(size.x * 0.25))
