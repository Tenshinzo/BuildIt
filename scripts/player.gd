class_name Player
extends CharacterBody3D
## Ich-Perspektive: laufen, springen, umsehen. Die Arbeit selbst macht worker.gd.

const WALK := 4.2
const JUMP := 4.6
const EYE := 1.66
const STEP := 0.36
const GRAVITY := 12.5
const FALL := 2.5 * JUMP * JUMP / (2.0 * GRAVITY)    ## tiefer als zweieinhalb Sprunghöhen tut weh, etwa 2,1 m
const GRAB := 1.05            ## so hoch über den Füßen greift man im Sprung nach einer Kante

var site: Site
var pid := 1
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var shade := BodyShadow.new()
var active := true            ## false, solange ein Fenster offen ist
var sensitivity := 1.0
var yaw := 0.0
var pitch := 0.0
var walked := 0.0
var auto_move := Vector2.ZERO  ## für die Testläufe
var loaded := false              ## trägt gerade sichtbar Glas, setzt panes.gd
var lean := 0.0                ## so weit beugt man sich bei der Arbeit vor, setzt worker.gd
var hand := Vector3.INF        ## wo die rechte Hand das Werkzeug hält, für den Schatten
signal stepped
signal landed
signal dropped(height: float)  ## jede Landung aus einer Höhe
signal crashed(height: float)

var stun := 0.0                ## Sekunden, die man noch benommen am Boden sitzt
var lying := 0.0               ## 0 steht, 1 sitzt, für Kamera und Anzeige
var climbing := 0.0            ## 0 bis 1, während man sich an einer Kante hochzieht
var auto_jump := false         ## für die Testläufe
var _top := 0.0                ## Höhe, von der aus man zuletzt abgesprungen oder heruntergefallen ist
var _ledge := []               ## [Start, Ziel, Dauer, Richtung] beim Hochziehen

var _bob := 0.0
var _eye_lag := 0.0
var _shake := 0.0
var _stride := 0.0


func _ready() -> void:
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()      # flacher Boden, damit Stufen sicher tragen
	s.radius = 0.28
	s.height = 1.78
	c.shape = s
	c.position.y = 0.89
	add_child(c)
	collision_layer = 0
	collision_mask = 1
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.25
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 74.0
	cam.near = 0.04
	cam.far = 400.0
	add_child(cam)
	lamp.light_color = Color(1.0, 0.87, 0.68)
	lamp.light_energy = 9.0
	lamp.spot_angle = 27.0
	lamp.spot_range = 24.0
	lamp.spot_attenuation = 0.9
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = 0.7
	lamp.position = Vector3(0.0, 0.16, 0.05)
	lamp.visible = false
	lamp.shadow_caster_mask &= ~BodyShadow.LAYER
	cam.add_child(lamp)
	shade.player = self
	add_child(shade)


func look(relative: Vector2) -> void:
	yaw -= relative.x * 0.0022 * sensitivity
	pitch = clampf(pitch - relative.y * 0.0022 * sensitivity, -1.52, 1.52)


## Darf gerade etwas tun: kein Fenster offen und nicht benommen
func can_act() -> bool:
	return active and stun <= 0.0


func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 0.05)


func speed() -> float:
	var v := WALK * (1.1 if site.has(pid, "m0") else 1.0)
	if site.has(pid, "m1") and Input.is_physical_key_pressed(KEY_SHIFT):
		v *= 1.5
	return v


func _physics_process(delta: float) -> void:
	stun = maxf(stun - delta, 0.0)
	var dir := auto_move if stun <= 0.0 else Vector2.ZERO
	if can_act():
		dir += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	dir = dir.limit_length(1.0)
	var want := Basis(Vector3.UP, yaw) * Vector3(dir.x, 0, dir.y) * speed()
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(want, 1.0 - exp(-delta * (14.0 if is_on_floor() else 4.0)))
	velocity.x = flat.x
	velocity.z = flat.z
	var jump := can_act() and Input.is_physical_key_pressed(KEY_SPACE) or auto_jump and stun <= 0.0
	if not _ledge.is_empty():
		_pull_up(delta)
		return
	if is_on_floor():
		if jump:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
		if jump and want.length() > 0.5 and _grab(want.normalized()):
			return
	if is_on_floor() and want.length() > 0.5:
		_climb(flat * delta)
	var before := global_position
	var fall := -velocity.y
	var air := not is_on_floor()
	if not air:
		_top = before.y
	move_and_slide()
	if air and is_on_floor() and fall > 2.5:
		landed.emit()
	if air and is_on_floor() and _top > global_position.y + 0.1:
		dropped.emit(_top - global_position.y)
	if air and is_on_floor() and _top - global_position.y > FALL:
		stun = clampf(1.6 + (_top - global_position.y) * 0.35, 2.4, 4.0)
		crashed.emit(_top - global_position.y)
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	walked += moved
	if is_on_floor():
		_stride += moved
		if _stride > 1.9:
			_stride = 0.0
			stepped.emit()
	# Auf der Baustelle bleiben
	var c := Vector2(global_position.x, global_position.z - 10.0)
	if c.length() > World.RADIUS - 8.0:
		c = c.limit_length(World.RADIUS - 8.0)
		global_position = Vector3(c.x, global_position.y, c.y + 10.0)
	if global_position.y < -5.0:
		global_position = World.DEPOT
		_top = global_position.y


## Im Sprung nach einer Kante greifen: Mauer, Balken, Dach oder Geländer
func _grab(dir: Vector3) -> bool:
	if site.carrying(pid) >= 0:      # mit Glas in den Händen klettert niemand
		return false
	var space := get_world_3d().direct_space_state
	for i in 13:
		var over := global_position + dir * (0.25 + i * 0.05)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3.UP * GRAB, over + Vector3.UP * 0.2, 1))
		if not h or h.normal.y < 0.7:
			continue
		# Auf einer Schräge steht der flache Fuß mit der Kante auf.
		var to: Vector3 = h.position + Vector3.UP * (0.02 + 0.28 * sqrt(1.0 - h.normal.y * h.normal.y) / h.normal.y)
		# Schmales wie ein Geländer überspringt man, statt darauf stehen zu bleiben.
		var behind := over + dir * 0.16
		var thin := space.intersect_ray(PhysicsRayQueryParameters3D.create(behind + Vector3.UP * GRAB, Vector3(behind.x, to.y - 0.3, behind.z), 1)).is_empty()
		if thin and _railing(h.collider):
			to += dir * 0.36
		var up := Vector3.UP * (to.y - global_position.y)
		if test_move(global_transform, up) or test_move(global_transform.translated(up), to - global_position - up):
			continue
		_ledge = [global_position, to, 0.22 + 0.22 * up.y, dir]
		climbing = 0.001
		velocity = Vector3.ZERO
		return true
	return false


func _railing(body: Object) -> bool:
	return body.has_meta("railing")


func _pull_up(delta: float) -> void:
	climbing = minf(climbing + delta / _ledge[2], 1.0)
	var a: Vector3 = _ledge[0]
	var b: Vector3 = _ledge[1]
	var side := smoothstep(0.55, 1.0, climbing)
	global_position = Vector3(lerpf(a.x, b.x, side), lerpf(a.y, b.y, smoothstep(0.0, 0.65, climbing)), lerpf(a.z, b.z, side))
	if climbing >= 1.0:
		velocity = _ledge[3] * 1.6
		climbing = 0.0
		_ledge = []


## Kleine Stufen wie das Fundament einfach hochgehen
func _climb(motion: Vector3) -> void:
	motion.y = 0.0
	if motion.length() < 0.001 or not test_move(global_transform, motion):
		return
	var up := Vector3.UP * STEP
	if test_move(global_transform, up):
		up = Vector3.UP * 0.12      # niedrige Decke, etwa unter dem Türsturz
		if test_move(global_transform, up):
			return
	var ahead := global_transform.translated(up)
	var push := motion.normalized() * maxf(motion.length(), 0.08)
	if test_move(ahead, push):
		return
	ahead = ahead.translated(push)
	var hit := KinematicCollision3D.new()
	if test_move(ahead, -up, hit) and hit.get_normal().y > 0.7:
		var to := ahead.origin + hit.get_travel()
		_eye_lag += to.y - global_position.y
		global_position = to
		reset_physics_interpolation()


func _process(delta: float) -> void:
	_eye_lag = lerpf(_eye_lag, 0.0, 1.0 - exp(-delta * 12.0))
	_shake = move_toward(_shake, 0.0, delta * 0.16)
	lying = lerpf(lying, 1.0 if stun > 0.45 else 0.0, 1.0 - exp(-delta * (11.0 if stun > 0.45 else 5.0)))
	var daze := Time.get_ticks_msec() * 0.0032
	var v := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	_bob += delta * v * 1.75
	var amp := clampf(v / 4.0, 0.0, 1.2)
	var body := get_global_transform_interpolated().origin
	cam.global_position = body + Vector3(0, EYE - 0.98 * lying - _eye_lag + sin(_bob * 2.0) * 0.018 * amp, 0) + Basis(Vector3.UP, yaw) * Vector3(cos(_bob) * 0.012 * amp, 0, 0)
	cam.rotation = Vector3(pitch + sin(daze) * 0.06 * lying + randf_range(-1, 1) * _shake * 0.4, yaw + randf_range(-1, 1) * _shake * 0.4, cos(_bob) * 0.0016 * amp + cos(daze) * 0.11 * lying)
	cam.global_position -= cam.global_basis.z * lean


## Für Aufnahmen und Testläufe: direkt hinschauen
func face(target: Vector3) -> void:
	var d := target - (global_position + Vector3(0, EYE, 0))
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
