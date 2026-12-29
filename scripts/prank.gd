class_name Prank
extends Node3D
## Mitspieler schubsen, nur zum Spaß: das Schubsgewehr in der eigenen Hand und alles, was man von Schüssen und
## Hammer-Schubsern sieht und hört. Ob ein Treffer zählt, entscheidet allein der Host in net.gd.

enum { HAMMER, RIFLE }

const RELOAD := 4.0              ## Sekunden zwischen zwei Schüssen
const WHACK_WAIT := 2.0          ## und zwischen zwei Schubsern mit dem Hammer
const SAFE := 3.0                ## so lange kann derselbe Spieler nach einem Treffer nicht wieder getroffen werden
const RANGE := 90.0
const WHACK_REACH := 2.4
const ZOOM := 24.0               ## Sichtfeld durchs Zielfernrohr
const MUZZLE := Vector3(0, 0.068, -0.80)
const FORE := Vector3(0, 0.022, -0.34)     ## dort hält die linke Hand, im Raum des Gewehrs
const SPEED := 150.0             ## so schnell fliegt der Schaumball, der Treffer selbst zählt sofort

var game: Node
var out := false                 ## Gewehr in der Hand
var aiming := false
var reload := 0.0
var _gun: MeshInstance3D
var _arms: Array[Arm] = []
var _raise := 0.0
var _scope := 0.0
var _kick := 0.0
var _glass := Scope.new()
static var _ball: Mesh
static var _streak: Mesh


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 5         # nach worker.gd, vor der eigenen Figur
	top_level = true
	for side in 2:
		var mirror := Node3D.new()
		add_child(mirror)
		var arm := Arm.new()
		mirror.add_child(arm)
		arm.set_shadow(false)
		arm.visible = false
		_arms.append(arm)
	_glass.visible = false
	game.ui.add_child(_glass)
	game.ui.move_child(_glass, 0)
	game.worker.whacked.connect(func(to: int) -> void:
		game.net.shove(HAMMER, -game.player.cam.global_basis.z, to, game.worker.whack_at))
	game.net.shoved.connect(_on_shoved)


## Schubsen ist auf dieser Baustelle erlaubt
func allowed() -> bool:
	return not game.site.peaceful


func take_out() -> bool:
	if not allowed():
		game.hud.toast("Peaceful is on, so the rifle stays packed. The host can change that in the menu")
		return false
	game.worker.release()
	game.worker.back_held = false
	out = true
	aiming = false
	_raise = 0.0
	game.sounds.play("swap")
	return true


func put_away() -> void:
	if out:
		out = false
		aiming = false
		game.sounds.play("swap")


func hint() -> String:
	return "[Click]  %s     [Right mouse]  Aim     [{use}]  Put away" % ("Shoot" if reload <= 0.0 else "Reloading %d s" % ceili(reload))


func fire() -> void:
	if not out or not game.player.can_act():
		return
	if reload > 0.0:
		game.sounds.play("early")
		return
	reload = RELOAD
	_kick = 1.0
	var cam: Camera3D = game.player.cam
	var dir := -cam.global_basis.z
	var end := cam.global_position + dir * RANGE
	var to := 0
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, end, 1 | Yard.USE_LAYER)
	var skip: Array[RID] = []
	for i in 12:                 # nur feste Dinge und Mitspieler halten den Ball auf
		q.exclude = skip
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h:
			break
		if h.collider.has_meta("mate"):
			to = h.collider.get_meta("mate")
		elif h.collider.collision_layer & 1 == 0:
			skip.append(h.rid)
			continue
		end = h.position
		break
	game.player.shake(0.02)
	game.sounds.play("shove_shot")
	_fly(_gun.global_transform * MUZZLE if _gun and _gun.visible else cam.global_position + cam.global_basis * Vector3(0.05, -0.12, -0.6), end)
	game.net.shove(RIFLE, dir, to, end)


## Jemand hat geschossen oder geschubst. to ist 0, wenn niemand getroffen wurde.
func _on_shoved(kind: int, from: int, to: int, dir: Vector3, end: Vector3) -> void:
	var net: Net = game.net
	var me: int = game.player.pid
	var by: Mate = net.mates.get(from)
	if by:
		by.robot.swing = 0.0
		if kind == RIFLE:
			by._play("shove_shot")
			_fly(by.robot.muzzle(), end)
	if to == 0:
		return
	var key := "shove_hit" if kind == RIFLE else "bonk"
	if net.mates.has(to):
		net.mates[to]._play(key)
	if to == me:
		game.sounds.play(key)
		if game.player.shove(dir, kind == RIFLE):
			game.hud.toast("%s gave you a shove" % net.people.get(from, {"name": "Somebody"}).name)
	elif from == me:
		game.hud.toast("You shoved %s" % net.people.get(to, {"name": "somebody"}).name)
		if kind == RIFLE:        # weit weg hört man den Treffer sonst nicht
			game.sounds.play(key, 1.0, -8.0)


func _process(delta: float) -> void:
	var p: Player = game.player
	reload = maxf(0.0, reload - delta)
	game.worker.rough = allowed() and game.net.active()
	if out and (not allowed() or p.stun > 0.0 or p.riding() or p.unroll >= 0.0 or game.site.busy(p.pid) or not game.playing):
		put_away()
	p.rifle = out
	_raise = move_toward(_raise, 1.0 if out else 0.0, delta * 5.0)
	_scope = move_toward(_scope, 1.0 if out and aiming and p.can_act() else 0.0, delta * 7.0)
	_kick = move_toward(_kick, 0.0, delta * 3.5)
	p.zoom = smoothstep(0.35, 1.0, _scope)
	_glass.visible = _scope > 0.55
	if _glass.visible:
		_glass.show_now(clampf((_scope - 0.55) / 0.35, 0.0, 1.0), 1.0 - reload / RELOAD)
	var seen := out and _scope < 0.7
	if out and _gun == null:
		_gun = Robot._show(self, Robot.gear("Schubsgewehr"))
		_gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _gun:
		_gun.visible = seen
	for a in _arms:
		a.visible = seen
	if not out:
		return
	var up := smoothstep(0.0, 1.0, _raise)
	var k := smoothstep(0.0, 1.0, _scope)
	var back := _kick * _kick
	var at := Vector3(0.17, -0.215, -0.34).lerp(Vector3(0.0, -0.150, -0.26), k) + Vector3(cos(p._bob) * 0.005, sin(p._bob * 2.0) * 0.005 - 0.45 * (1.0 - up), 0.07 * back)
	var turn := Basis(Vector3.UP, 0.07 * (1.0 - k)) * Basis(Vector3.RIGHT, 0.02 + 0.10 * back - 0.7 * (1.0 - up))
	var cam := p.cam.global_transform
	_gun.global_transform = cam * Transform3D(turn, at)
	p.hand = _gun.global_position
	for side in 2:               # der linke Arm ist der gespiegelte rechte, wie in panes.gd
		var s := 1.0 - side * 2.0
		var flip := Vector3(s, 1, 1)
		var local := Transform3D(turn, at)
		(_arms[side].get_parent() as Node3D).global_transform = cam * Transform3D(Basis().scaled(flip), Vector3.ZERO)
		_arms[side].gloves(game.site.has(p.pid, "t0"))
		var grip := local * Vector3(0, -0.03, 0.012) if side == 0 else local * FORE
		_arms[side].pose(Vector3(0.27, -0.36, 0.10), grip * flip, (turn.y if side == 0 else turn.z) * flip, Vector3(0.8, -1.0, 0.1))


## Der Schaumball fliegt sichtbar zum Ziel und zerplatzt dort zu einem Wölkchen
func _fly(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.3:
		_puff(to)
		return
	if _ball == null:
		var s := SphereMesh.new()
		s.radius = 0.06
		s.height = 0.12
		s.radial_segments = 20
		s.rings = 10
		_ball = s
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.045
		c.height = 1.0
		c.radial_segments = 16
		c.rings = 1
		_streak = c
	var n := Node3D.new()
	add_child(n)
	var dir := (to - from).normalized()
	n.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, -dir)) if dir.y < 0.999 else Basis(Vector3.RIGHT, PI), from)
	Gear._show(n, _ball, Mats.paint(Color(1.0, 0.42, 0.05), 0.7)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far := from.distance_to(to)
	var long := minf(far * 0.5, 2.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.80, 0.55, 0.5)
	Gear._show(n, _streak, mat, Transform3D(Basis().scaled(Vector3(1, long, 1)), Vector3(0, long * 0.5, 0))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := n.create_tween()
	t.tween_property(n, "global_position", to, maxf(far / SPEED, 0.03))
	t.tween_callback(func() -> void:
		_puff(to)
		n.queue_free())


func _puff(at: Vector3) -> void:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.spread = 180.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 2.2
	m.gravity = Vector3(0, -2.0, 0)
	m.damping_min = 2.0
	m.damping_max = 4.0
	m.scale_min = 0.5
	m.scale_max = 1.3
	p.process_material = m
	var b := SphereMesh.new()
	b.radius = 0.022
	b.height = 0.044
	b.radial_segments = 8
	b.rings = 4
	b.material = Mats.paint(Color(1.0, 0.55, 0.18), 0.9)
	p.draw_pass_1 = b
	p.amount = 22
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(p.queue_free)


## Blick durchs Zielfernrohr: runder Ausschnitt mit feinem Fadenkreuz. Der Ring am Rand füllt sich beim Nachladen.
class Scope extends Control:
	var _k := 0.0
	var _ready_part := 1.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_now(k: float, part: float) -> void:
		_k = k
		_ready_part = part
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.y * 0.42
		var wide := size.length()
		draw_arc(c, r + wide * 0.5, 0, TAU, 128, Color(0.01, 0.012, 0.016, _k), wide, true)
		draw_arc(c, r, 0, TAU, 128, Color(0, 0, 0, _k), 7.0, true)
		draw_arc(c, r - 10.0, -PI * 0.5, -PI * 0.5 + TAU * _ready_part, 128, Color(UiKit.SAFETY, 0.75 * _k), 3.0, true)
		var ink := Color(0.02, 0.02, 0.03, 0.75 * _k)
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 14.0, c + d * r, ink, 1.6, true)
			draw_line(c + d * r * 0.5, c + d * r, ink, 4.0, true)
