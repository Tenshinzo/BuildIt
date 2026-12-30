class_name Player
extends CharacterBody3D
## Ich-Perspektive: laufen, springen, umsehen. Die Arbeit selbst macht worker.gd.

const WALK := 4.2
const JUMP := 4.6
const EYE := 1.66
const STEP := 0.36
const GRAVITY := 12.5
const FALL := 2.5 * JUMP * JUMP / (2.0 * GRAVITY)    ## tiefer als zweieinhalb Sprunghöhen tut weh, etwa 2,1 m
const SIP := 1.6
const TOSS := 0.4
const JET := 0.8              ## Sekunden Schub, reicht etwa ein Stockwerk hoch
const GRAB := 1.05            ## so hoch über den Füßen greift man im Sprung nach einer Kante

var site: Site
var pid := 1
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var shade := BodyShadow.new()
var active := true            ## false, solange ein Fenster offen ist
var sensitivity := 1.0
var invert := false
var jumps := 0
var tied := Vector3.INF        ## der Mitspieler am anderen Ende des Stahlteils, setzt panes.gd
var tie := 0.0                 ## so weit steht man dabei auseinander
var yaw := 0.0
var pitch := 0.0
var walked := 0.0
var auto_move := Vector2.ZERO  ## für die Testläufe
var pushing := false             ## schiebt den Stahlwagen, setzt auch gear.gd
var hauling := false             ## trägt eine Materialkiste, setzt gear.gd
var bearing := false             ## trägt ein Dekostück, setzt railway.gd
var aloft := false               ## und zwar über dem Kopf
var loaded := false              ## trägt gerade sichtbar Glas oder Stahl, setzt panes.gd
var lean := 0.0                ## so weit beugt man sich bei der Arbeit vor, setzt worker.gd
var hand := Vector3.INF        ## wo die rechte Hand das Werkzeug hält, für den Schatten
signal stepped
signal jetted(on: bool)
signal hooked
signal landed
signal dropped(height: float)  ## jede Landung aus einer Höhe
signal crashed(height: float)

var stun := 0.0                ## Sekunden, die man noch benommen am Boden sitzt
var lying := 0.0               ## 0 steht, 1 sitzt, für Kamera und Anzeige
var climbing := 0.0            ## 0 bis 1, während man sich an einer Kante hochzieht
var auto_jump := false         ## für die Testläufe
var _top := 0.0                ## Höhe, von der aus man zuletzt abgesprungen oder heruntergefallen ist
var jet := 0.0                 ## Schub, 0 bis 1
var hovering := false
var fuel := 1.0                ## Tank des Jetpacks, 0 bis 1
var hook := Vector3.INF        ## dorthin zieht der Seilhaken gerade
var flown := false             ## seit dem letzten Bodenkontakt mit dem Jetpack unterwegs
var unroll := -1.0             ## rollt gerade die Karte aus oder ein, 0 bis 1, setzt chart.gd
var map_out := false           ## die eigene Karte liegt am Boden
var reading := false           ## schaut auf eine Karte, setzt chart.gd
var _kneel := 0.0
var sip := 0.0                 ## trinkt gerade Kaffee, Sekunden bis zum Ende
var warp := 0.0                ## Rückruf, läuft von 0 auf 1, versetzt wird in der Mitte
var _warp_goal := Vector3.ZERO
var _veil: ColorRect
var welding := false           ## hat das Schweiß-Set in den Händen
var hose_end := Vector3.INF    ## Ende des Brenners in der eigenen Sicht, setzt weld.gd
var arc := false               ## und der Lichtbogen brennt
var seam_done := 0.0          ## und wie weit sie schon ist, 0 bis 1
var seam: Array[Vector3] = []  ## Schweißnaht in der Welt: Stelle, Normale und Richtung
var rifle := false             ## hat das Schubsgewehr in der Hand, setzt prank.gd
var zoom := 0.0                ## Blick durchs Zielfernrohr, 0 bis 1, setzt prank.gd
var settling := false          ## nach dem Chat: Tasten vom Tippen zählen erst wieder, wenn alle losgelassen sind
var on_air := false            ## spricht gerade ins Funkgerät, setzt main.gd
var on_lift := -1              ## steht auf der Platte eines Aufzugs, setzt gear.gd
var smoking := false           ## steht schon lange still und raucht eine, setzt main.gd
var _soft := 0.0               ## geschubst: so lange tut kein Sturz weh und das Glas bleibt heil. Läuft nur am Boden ab.
var toss := 0.0                ## wirft gerade Material
var auto_jet := false          ## für die Testläufe
var _again := false            ## Leertaste seit dem Absprung losgelassen
var _shift := false
var _dash := 0.0
var _dash_dir := Vector3.ZERO
var _pull := 0.0
var _cling := 0.0
var _cling_dir := Vector3.ZERO
var _rope := []                ## [Start, Ziel, Weg in Metern] an der Seilrutsche
var _ledge := []               ## [Start, Ziel, Dauer, Richtung] beim Hochziehen

var _jam := 0.0                ## bis zur nächsten Prüfung, ob man im Bau steckt
var _asked := -100.0           ## wann der Knopf "Unstuck" zuletzt gedrückt wurde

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
	collision_mask = 1 | Gear.CAR_LAYER
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.25
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 74.0
	cam.near = 0.04
	cam.far = 400.0
	add_child(cam)
	lamp.light_color = Color(1.0, 0.87, 0.68)
	lamp.light_energy = 1.0              # nachts ist die Belichtung hoch: mehr blendet und wäre heller als der Tag
	lamp.spot_angle = 36.0
	lamp.spot_angle_attenuation = 0.35   # weicher Rand
	lamp.spot_range = 24.0
	lamp.spot_attenuation = 0.5          # nah nicht grell, weiter weg noch hell genug
	lamp.light_specular = 0.3
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = 0.5
	lamp.position = Vector3(0.0, 0.16, 0.05)
	lamp.visible = false
	lamp.shadow_caster_mask &= ~BodyShadow.LAYER
	cam.add_child(lamp)
	shade.player = self
	add_child(shade)


func look(relative: Vector2) -> void:
	relative *= lerpf(1.0, Prank.ZOOM / 74.0, zoom)
	yaw -= relative.x * 0.0022 * sensitivity
	pitch = clampf(pitch - relative.y * 0.0022 * sensitivity * (-1.0 if invert else 1.0), -1.52, 1.52)


## Darf gerade etwas tun: kein Fenster offen und nicht benommen
func can_act() -> bool:
	return active and not settling and stun <= 0.0 and unroll < 0.0 and warp <= 0.0


## Harmloser Schubs von einem Mitspieler. Wer gerade nichts tun kann oder irgendwo hängt, bleibt stehen.
func shove(dir: Vector3, hard: bool) -> bool:
	if not can_act() or not _ledge.is_empty() or riding():
		return false
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.05 else Basis(Vector3.UP, yaw).z
	velocity = flat * (9.0 if hard else 5.5) + Vector3.UP * (3.2 if hard else 2.2)
	_soft = 1.0
	_cling = 0.0
	shake(0.03)
	return true


func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 0.05)


func speed() -> float:
	var v := WALK * (1.1 if site.has(pid, "m0") else 1.0)
	if site.has(pid, "m1") and Keys.down("sprint"):
		v *= 1.5
	if hauling or pushing or bearing:
		v = minf(v, WALK) * 0.75
	elif site.paired(pid):         # im Gleichschritt mit dem anderen
		v = WALK
	elif site.slowed(pid):         # Stahl ohne Magnetgriffe
		v = minf(v, WALK) * 0.70
	return v


func _physics_process(delta: float) -> void:
	if settling:
		settling = ["forward", "left", "back", "right", "jump", "sprint", "down"].any(Keys.down)
	stun = maxf(stun - delta, 0.0)
	sip = maxf(sip - delta, 0.0)
	toss = maxf(toss - delta, 0.0)
	if warp > 0.0:
		_warping(delta)
		return
	_jam -= delta
	if _jam <= 0.0:
		_jam = 0.15
		_free()
	var dir := auto_move if stun <= 0.0 else Vector2.ZERO
	if can_act():
		dir += Vector2(float(Keys.down("right")) - float(Keys.down("left")), float(Keys.down("back")) - float(Keys.down("forward")))
	dir = dir.limit_length(1.0)
	var want := Basis(Vector3.UP, yaw) * Vector3(dir.x, 0, dir.y) * speed()
	if tied != Vector3.INF:
		want = _keep_pace(want)
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(want, 1.0 - exp(-delta * (14.0 if is_on_floor() else 4.0)))
	velocity.x = flat.x
	velocity.z = flat.z
	var jump := can_act() and Keys.down("jump") or auto_jump and stun <= 0.0
	if not _ledge.is_empty():
		_pull_up(delta)
		return
	if not _rope.is_empty():
		_slide(delta, jump)
		return
	if hook != Vector3.INF:
		_reel(delta)
		return
	_fly(delta, jump or auto_jet and not is_on_floor(), want)
	if is_on_floor():
		if jump:
			velocity.y = JUMP
			jumps += 1
	else:
		if jet > 0.0:
			velocity.y = move_toward(velocity.y, 4.3, 24.0 * delta)
		elif hovering:
			velocity.y = move_toward(velocity.y, -3.0 if Keys.down("down") else 0.0, 22.0 * delta)
		else:
			velocity.y -= GRAVITY * delta
		if jump and want.length() > 0.5 and _grab(want.normalized()):
			return
		_cling -= delta                # am Seilhaken angekommen: von selbst über die Kante
		if _cling > 0.0 and _grab(_cling_dir):
			_cling = 0.0
			return
	if is_on_floor() and want.length() > 0.5:
		_climb(flat * delta)
	var before := global_position
	var fall := -velocity.y
	var air := not is_on_floor()
	if not air or jet > 0.0 or hovering:
		_top = before.y
	move_and_slide()
	if air and is_on_floor() and fall > 2.5:
		landed.emit()
	if is_on_floor() and _soft > 0.0:
		_soft -= delta
		_top = global_position.y
	if air and is_on_floor() and _top > global_position.y + 0.1:
		dropped.emit(_top - global_position.y)
	if air and is_on_floor() and _top - global_position.y > FALL:
		stun = clampf(1.6 + (_top - global_position.y) * 0.35, 2.4, 4.0)
		crashed.emit(_top - global_position.y)
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z)
	if is_on_floor():                # auf der Draisine zählt nur, was man selbst geht
		moved -= Vector2(get_platform_velocity().x, get_platform_velocity().z) * delta
	_walk(moved.length())
	# Auf der Baustelle bleiben
	var c := Vector2(global_position.x, global_position.z) - World.middle
	if c.length() > World.radius - 8.0:
		c = c.limit_length(World.radius - 8.0) + World.middle
		global_position = Vector3(c.x, global_position.y, c.y)
	if global_position.y < -5.0:
		global_position = World.DEPOT
		_top = global_position.y


func _walk(moved: float) -> void:
	walked += moved
	if is_on_floor():
		_stride += moved
		if _stride > 1.9:
			_stride = 0.0
			stepped.emit()


## Zu zweit tragen: Wer wegläuft, wird gebremst, und beide rücken sanft auf den richtigen Abstand.
## Beide Seiten rechnen mit dem, was sie vom anderen sehen. Die Kraft ist so schwach, dass sich auch mit Verzögerung nichts aufschaukelt.
func _keep_pace(want: Vector3) -> Vector3:
	var to := Vector3(tied.x - global_position.x, 0, tied.z - global_position.z)
	var far := to.length()
	if far < 0.1:
		return want
	var n := to / far
	var over := far - tie
	var along := want.dot(n)
	if along * over < 0.0:       # läuft in die falsche Richtung
		want -= n * along * clampf(absf(over) / 1.4, 0.0, 1.0)
	if absf(over) > 0.12:
		want += n * clampf(over - signf(over) * 0.12, -0.9, 1.2) * 1.2
	return want


## Im Sprung nach einer Kante greifen: Mauer, Balken, Dach oder Geländer
func _grab(dir: Vector3) -> bool:
	if site.busy(pid):      # mit vollen Händen klettert niemand
		return false
	var gloves := site.has(pid, "mk")
	var high := GRAB + (0.5 if gloves else 0.0)
	var space := get_world_3d().direct_space_state
	for i in 13:
		var over := global_position + dir * (0.25 + i * 0.05)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3.UP * high, over + Vector3.UP * 0.2, 1))
		if not h or h.normal.y < 0.7:
			continue
		# Auf einer Schräge steht der flache Fuß mit der Kante auf.
		var to: Vector3 = h.position + Vector3.UP * (0.02 + 0.28 * sqrt(1.0 - h.normal.y * h.normal.y) / h.normal.y)
		# Schmales wie ein Geländer überspringt man, statt darauf stehen zu bleiben.
		var behind := over + dir * 0.16
		var thin := space.intersect_ray(PhysicsRayQueryParameters3D.create(behind + Vector3.UP * high, Vector3(behind.x, to.y - 0.3, behind.z), 1)).is_empty()
		if thin and _railing(h.collider):
			to += dir * 0.36
		var up := Vector3.UP * (to.y - global_position.y)
		if test_move(global_transform, up) or test_move(global_transform.translated(up), to - global_position - up):
			continue
		_ledge = [global_position, to, (0.22 + 0.22 * up.y) * (0.5 if gloves else 1.0), dir]
		climbing = 0.001
		velocity = Vector3.ZERO
		return true
	return false


## Jetpack: Leertaste in der Luft noch einmal drücken und halten. Mit Schwebedüse bleibt man danach oben.
func _fly(delta: float, space: bool, want: Vector3) -> void:
	var was := jet > 0.0
	jet = 0.0
	hovering = false
	_dash -= delta
	if is_on_floor():
		_again = false
		flown = false
		fuel = minf(1.0, fuel + delta / 1.2)
	if not space:
		_again = true
	var endless := site.has(pid, "mu")
	if endless:
		fuel = 1.0
	var tank := JET * (2.0 if site.has(pid, "mt") else 1.0)
	if not is_on_floor() and can_act() and site.has(pid, "mj") and fuel > 0.0:
		if space and (_again or auto_jet):
			jet = 1.0
			flown = true
			fuel -= delta / tank
		elif flown and site.has(pid, "mh"):
			hovering = true
			fuel -= delta / tank * 0.08
		var shift := Keys.down("sprint")
		if shift and not _shift and site.has(pid, "mn") and _dash <= 0.0 and want.length() > 0.5:
			_dash = 0.45
			_dash_dir = want.normalized()
			flown = true
			fuel -= 0.25
			jetted.emit(true)
	_shift = Keys.down("sprint")
	fuel = clampf(fuel, 0.0, 1.0)
	if _dash > 0.0:
		velocity.x = _dash_dir.x * 14.0
		velocity.z = _dash_dir.z * 14.0
		velocity.y = maxf(velocity.y, 0.0)
		_top = global_position.y
	if was != (jet > 0.0):
		jetted.emit(jet > 0.0)


## Seilhaken: zieht bis dicht vor die Stelle, dort geht es mit einem kleinen Schwung nach oben weiter.
func launch(at: Vector3) -> void:
	hook = at
	_pull = 0.0
	hooked.emit()


func _reel(delta: float) -> void:
	_pull += delta
	var to := hook - (global_position + Vector3(0, 1.0, 0))
	var before := global_position
	velocity = to.normalized() * 15.0
	move_and_slide()
	_top = global_position.y
	if to.length() < 1.1 or _pull > 2.5 or _pull > 0.15 and global_position.distance_to(before) < 0.03:
		var on := Vector3(to.x, 0, to.z).normalized()
		velocity = on * 2.5 + Vector3.UP * (5.6 if hook.y > global_position.y + 0.3 else 1.0)
		_cling = 0.9 if hook.y > global_position.y + 0.3 else 0.0
		_cling_dir = on
		hook = Vector3.INF


func riding() -> bool:
	return not _rope.is_empty() or hook != Vector3.INF


func hanging() -> bool:
	return not _rope.is_empty()


const ROPE := Robot.HANG_ROPE  ## Höhe des Seils über den Fußpunkten


## So tief hängt das Seil in der Mitte durch
static func sag(far: float) -> float:
	return 0.10 * clampf(far / 30.0, 0.0, 1.0)


func ride(ends: Array[Vector3], from: int) -> void:
	if ends.size() == 2:
		_rope = [ends[from], ends[1 - from], 0.0]


func _slide(delta: float, jump: bool) -> void:
	var far: float = (_rope[0] as Vector3).distance_to(_rope[1])
	_rope[2] += delta * minf(9.0, 3.0 + _rope[2] * 3.0)
	var k: float = clampf(_rope[2] / far, 0.0, 1.0)
	global_position = (_rope[0] as Vector3).lerp(_rope[1], k) + Vector3.UP * (ROPE - Robot.HANG_ROPE - sag(far) * sin(k * PI))
	velocity = Vector3.ZERO
	_top = global_position.y
	if k >= 1.0 or jump and _rope[2] > 1.0:
		_rope = []


## An eine andere Stelle versetzen, ohne dass es als Sturz zählt
func jump_to(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_top = at.y
	_rope = []
	hook = Vector3.INF
	reset_physics_interpolation()


## Ist um einen herum ein Bauteil fertig geworden, geht es an die nächste freie Stelle.
func _free() -> void:
	if not _ledge.is_empty() or riding():
		return
	var space := get_world_3d().direct_space_state
	if not Unstuck.inside(space, global_position):
		return
	var to := Unstuck.nearest(space, global_position)
	if to.is_finite():
		_eye_lag += clampf(to.y - global_position.y, -0.8, 0.8)
		jump_to(to)


## Knopf im Pausenmenü: auf stabilen Boden in der Nähe. Gibt es keinen oder half es gerade eben nicht, ans Lager.
func unstuck() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var to := Unstuck.solid(get_world_3d().direct_space_state, global_position) if now - _asked > 20.0 else Vector3.INF
	_asked = now
	stun = 0.0
	warp_to(to if to.is_finite() else World.DEPOT + Vector3(-0.9, 0.05, 0.0))


## Rückruf: wie jump_to, aber mit Lichtsäule und kurzer Blende
func warp_to(at: Vector3) -> void:
	if warp > 0.0:
		return
	_warp_goal = at
	warp = 0.001
	velocity = Vector3.ZERO
	jet = 0.0
	hovering = false
	climbing = 0.0
	_ledge = []
	_rope = []
	hook = Vector3.INF
	Warp.show_at(get_parent(), global_position, true)


func _warping(delta: float) -> void:
	var before := warp
	warp += delta / Warp.TIME
	if before < 0.5 and warp >= 0.5:
		jump_to(_warp_goal)
		Warp.show_at(get_parent(), global_position, false)
	if warp >= 1.0:
		warp = 0.0


## Blende vor den Augen beim Rückruf
func _show_veil() -> void:
	if _veil == null:
		if warp <= 0.0:
			return
		var layer := CanvasLayer.new()
		layer.layer = -1               # unter der Anzeige
		add_child(layer)
		_veil = ColorRect.new()
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.material = ShaderMaterial.new()
		_veil.material.shader = load("res://shaders/warp_view.gdshader")
		layer.add_child(_veil)
	_veil.visible = warp > 0.0
	_veil.material.set_shader_parameter("k", smoothstep(0.0, 0.46, warp) * (1.0 - smoothstep(0.54, 1.0, warp)))
	_veil.material.set_shader_parameter("side", 1.0 if warp < 0.5 else -1.0)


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
	cam.fov = lerpf(cam.fov, 46.0 if reading else lerpf(74.0, Prank.ZOOM, zoom) + 30.0 * Warp.pinch(warp), 1.0 - exp(-delta * (16.0 if warp > 0.0 or rifle else 6.0)))
	_show_veil()
	_kneel = lerpf(_kneel, 1.0 if unroll >= 0.0 and stun <= 0.0 else 0.0, 1.0 - exp(-delta * 7.0))
	cam.global_position = body + Vector3(0, EYE - Robot.KNEEL * _kneel - 0.98 * lying - _eye_lag + sin(_bob * 2.0) * 0.018 * amp, 0) + Basis(Vector3.UP, yaw) * Vector3(cos(_bob) * 0.012 * amp, 0, 0)
	cam.rotation = Vector3(pitch + sin(daze) * 0.06 * lying + randf_range(-1, 1) * _shake * 0.4, yaw + randf_range(-1, 1) * _shake * 0.4, cos(_bob) * 0.0016 * amp + cos(daze) * 0.11 * lying)
	cam.global_position -= cam.global_basis.z * lean


## Für Aufnahmen und Testläufe: direkt hinschauen
func face(target: Vector3) -> void:
	var d := target - (global_position + Vector3(0, EYE, 0))
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
