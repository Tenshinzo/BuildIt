class_name Mate
extends Node3D
## Ein Mitspieler. Es kommen 20 Zustände je Sekunde an. Gezeigt wird er eine Zehntelsekunde später,
## dann liegt fast immer schon der nächste Zustand vor und die Bewegung ist glatt.

const BYTES := 50
const DELAY := 0.11
const FORGET := 4.0             ## Sekunden ohne Nachricht, bis die Figur verschwindet

var _jet := JetSound.new()
var pid := 0
var title := ""
var color := 0
var sounds: Sounds
var site: Site
var raw := PackedByteArray()    ## letzter Zustand, reicht der Host an die anderen weiter
var robot: Robot
var voice := VoiceOut.new()
var radio := VoiceOut.new()     ## dieselbe Stimme aus dem Funkgerät, überall gleich laut

var _log: Array[Dictionary] = []
var _offset := INF              ## Unterschied der Uhren, das schnellste Paket zählt
var _heard := -100.0
var _strikes := -1
var _walked := 0.0
var _stroke := 0.0
var _label := Label3D.new()
var _lamp := SpotLight3D.new()
var _body := AnimatableBody3D.new()
var _ear := {}
var _running := ""
var _swap := 0.0
var _drink := 0.0
var _throw := 0.0
var _more := 0
var _warp := 0.0
var _hearing := false


static func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	robot = Robot.new(Robot.COLORS[color])
	add_child(robot)
	_jet.spatial = true
	add_child(_jet)
	_label.text = title
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.shaded = false
	_label.pixel_size = 0.0030
	_label.font_size = 56
	_label.outline_size = 16
	_label.modulate = Robot.COLORS[color].lerp(Color.WHITE, 0.45)
	_label.outline_modulate = Color(0.03, 0.03, 0.05, 0.8)
	_label.position.y = 2.06
	_label.visibility_range_end = 60.0
	add_child(_label)
	_lamp.light_color = Color(1.0, 0.87, 0.68)
	_lamp.light_energy = 1.1
	_lamp.spot_angle = 36.0
	_lamp.spot_angle_attenuation = 0.35
	_lamp.spot_attenuation = 0.5
	_lamp.light_specular = 0.3
	_lamp.spot_range = 18.0
	_lamp.position = Vector3(0, 1.72, -0.24)
	_lamp.visible = false
	add_child(_lamp)
	voice.bus = Sounds.VOICES
	voice.position.y = 1.6
	add_child(voice)
	radio.bus = Sounds.RADIO
	radio.panning_strength = 0.0
	add_child(radio)
	# Nur zum Anvisieren. Mitspieler laufen durcheinander hindurch, damit keiner den anderen einsperrt.
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.32
	s.height = 1.8
	c.shape = s
	c.position.y = 0.9
	_body.add_child(c)
	_body.collision_layer = Yard.USE_LAYER
	_body.collision_mask = 0
	_body.sync_to_physics = false      # die Figur bewegt ihn in jedem Bild selbst
	_body.set_meta("mate", pid)
	add_child(_body)
	visible = false


func silent() -> float:
	return _now() - _heard


# --- Übertragung ---

static func pack(p: Player, w: Worker, tint: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	b[0] = tint
	b.encode_u32(1, Time.get_ticks_msec())
	for i in 3:
		b.encode_float(5 + i * 4, p.global_position[i])
		b.encode_half(21 + i * 2, p.velocity[i])
	b.encode_half(17, wrapf(p.yaw, -PI, PI))
	b.encode_half(19, p.pitch)
	b[27] = int(p.is_on_floor()) | int(p.stun > 0.0) << 1 | int(p.lamp.visible) << 2 | int(p.climbing > 0.0) << 3 | int(w.tool == Plan.SAW and w.cut.get("through", false)) << 4
	b[28] = w.tool | w.tier() << 2 | (w.action() + 1) << 5
	b[29] = w.strikes & 255
	var s := p.seam if p.welding else w.spot()            # Arbeitsstelle, damit das Werkzeug auch bei anderen genau dort aufliegt
	if s.size() == 3:
		for i in 3:
			b.encode_half(30 + i * 2, s[0][i] - p.global_position[i])
			b.encode_s8(36 + i, roundi(s[1][i] * 127.0))
			b.encode_s8(39 + i, roundi(s[2][i] * 127.0))
	b[42] = int(p.jet > 0.0) | int(p.hovering) << 1 | int(p.hanging()) << 3 | int(p.sip > 0.0) << 4 | int(p.toss > 0.0) << 5 | int(p.hook != Vector3.INF) << 6 | int(p.warp > 0.0) << 7
	if p.hook != Vector3.INF:
		for i in 3:
			b.encode_half(43 + i * 2, p.hook[i] - p.global_position[i])
	b[49] = int(p.rifle) | int(p.on_air) << 1 | int(p.welding) << 2 | int(p.welding and p.arc) << 3 | int(p.smoking) << 4
	return b


func receive(b: PackedByteArray) -> void:
	if b.size() != BYTES:
		return
	var at := Vector3(b.decode_float(5), b.decode_float(9), b.decode_float(13))
	var v := Vector3(b.decode_half(21), b.decode_half(23), b.decode_half(25))
	var yaw := b.decode_half(17)
	var pitch := b.decode_half(19)
	# Unsinnige Werte einer kaputten Gegenstelle gar nicht erst anfassen
	if not (at.is_finite() and v.is_finite() and is_finite(yaw) and is_finite(pitch)) or at.length() > 500.0 or (b[28] & 3) > 2:
		return
	var spot: Array[Vector3] = []
	var off := Vector3(b.decode_half(30), b.decode_half(32), b.decode_half(34))
	var n := Vector3(b.decode_s8(36), b.decode_s8(37), b.decode_s8(38))
	var along := Vector3(b.decode_s8(39), b.decode_s8(40), b.decode_s8(41))
	if off.is_finite() and off.length() < 6.0 and n.length() > 60.0 and along.length() > 60.0 and absf(n.normalized().dot(along.normalized())) < 0.99:
		spot = [at + off, n.normalized(), along.normalized()]
	var hook := Vector3(b.decode_half(43), b.decode_half(45), b.decode_half(47))
	hook = at + hook if b[42] & 64 and hook.is_finite() and hook.length() < 30.0 else Vector3.INF
	var t := b.decode_u32(1) * 0.001
	if not _log.is_empty() and t <= _log[-1].t and _log[-1].t - t < 5.0:
		return
	raw = b
	_heard = _now()
	_offset = minf(_offset + 0.0005, _heard - t)
	if absf(_heard - t - _offset) > 3.0 or not _log.is_empty() and t < _log[-1].t:
		_offset = _heard - t
		_log.clear()
	_log.append({"t": t, "at": at, "v": v, "yaw": yaw, "pitch": pitch, "flags": b[27], "tool": b[28], "strikes": b[29], "spot": spot, "more": b[42], "extra": b[49], "hook": hook})
	if _log.size() > 20:
		_log.pop_front()


# --- Anzeige ---

func _process(delta: float) -> void:
	visible = not _log.is_empty() and silent() < FORGET
	_body.collision_layer = Yard.USE_LAYER if visible else 0
	if not visible:
		return
	var t := _now() - _offset - DELAY
	while _log.size() > 2 and _log[1].t <= t:
		_log.pop_front()
	var a: Dictionary = _log[0]
	var b: Dictionary = _log[1] if _log.size() > 1 else a
	var before := global_position
	var k := clampf((t - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0) if b != a else 1.0
	if (a.at as Vector3).distance_to(b.at) > 4.0:     # zurückgesetzt, nicht gelaufen
		k = 1.0
	var at: Vector3 = (a.at as Vector3).lerp(b.at, k)
	if t > b.t:                  # Paket verloren: kurz weiterlaufen lassen
		at += b.v * minf(t - b.t, 0.12)
	global_position = at
	var yaw := lerp_angle(a.yaw, b.yaw, k)
	var s: Dictionary = b if k > 0.5 else a
	robot.rotation.y = yaw
	robot.pitch = lerpf(a.pitch, b.pitch, k)
	robot.velocity = Basis(Vector3.UP, -yaw) * (a.v as Vector3).lerp(b.v, k)
	robot.grounded = s.flags & 1
	robot.stunned = s.flags & 2
	robot.climbing = s.flags & 8
	if s.tool >> 5 > 0:
		robot.through = s.flags & 16
	if robot.tool != s.tool & 3:
		_swap = 0.0 if site and site.players.has(pid) and site.has(pid, "tg") else 1.0
	robot.tool = s.tool & 3
	robot.tier = mini(s.tool >> 2 & 7, 4)
	robot.action = (s.tool >> 5) - 1
	_moves(s, delta)
	if not s.spot.is_empty():       # beim Loslassen bleibt die letzte Stelle, bis der Arm zurück ist
		robot.spot = s.spot
	robot.swing += delta
	if site and site.players.has(pid):
		robot.wear(site, pid)
	_lamp.visible = s.flags & 4
	_lamp.rotation = Vector3(robot.pitch, yaw, 0)
	if s.strikes != _strikes:
		if _strikes >= 0:
			robot.swing = 0.0
			_play("hammer_stone")
			if robot.tier > 1:
				_play("power_hit" if robot.tier == 2 else "jack_hit")
		_strikes = s.strikes
	robot.talking = voice.talking > 0.0 or radio.talking > 0.0
	robot.rifle = bool(s.extra & 1)
	robot.on_air = bool(s.extra & 2)
	robot.smoking = bool(s.extra & 16)
	robot.welding = bool(s.extra & 4)
	robot.arc = robot.welding and bool(s.extra & 8)
	_listen()
	robot.animate(delta)
	var ear := get_viewport().get_camera_3d()
	voice.set_loudness(Net.loudness(voice.global_position.distance_to(ear.global_position)) if ear else 0.0)
	_label.position.y = lerpf(_label.position.y, 1.35 if robot.stunned else 2.06, 1.0 - exp(-delta * 8.0))
	if robot.grounded and not robot.stunned:
		_walked += Vector2(at.x - before.x, at.z - before.z).length()
		if _walked > 1.9:
			_walked = 0.0
			_play("step_wood" if at.y > 0.2 else "step_grass")
	_run(Sounds.WELDERS[site.tier(pid, Plan.WELD) if site and site.players.has(pid) else 0] + "_loop" if robot.arc else Sounds.loop_of(robot.action, robot.tier) if robot.action >= 0 else "")
	if robot.action == Plan.SAW and robot.tier < 2:
		var half := floori(_stroke / PI)
		_stroke += delta * 9.5
		if floori(_stroke / PI) != half:
			_play(Sounds.stroke_of(robot.tier, half % 2 == 0))


## Bewegungen, die mit den späteren Upgrades kommen
func _moves(s: Dictionary, delta: float) -> void:
	_swap = move_toward(_swap, 0.0, delta / Worker.SWAP)
	if s.more & 16 and not _more & 16:
		_drink = 0.001
	if s.more & 32 and not _more & 32:
		_throw = 1.0
	if s.more & 128 and not _more & 128 and _warp <= 0.0:
		_warp = 0.001
		Warp.show_at(get_parent(), global_position, true)
	_more = s.more
	if _warp > 0.0:
		var half := _warp < 0.5
		_warp += delta / Warp.TIME
		if half and _warp >= 0.5:
			Warp.show_at(get_parent(), global_position, false)
		if _warp >= 1.0:
			_warp = 0.0
	robot.warp = _warp
	if _drink > 0.0:
		_drink += delta / Player.SIP
		if _drink >= 1.0:
			_drink = 0.0
	_throw = move_toward(_throw, 0.0, delta / Player.TOSS)
	robot.swap = _swap
	robot.jet = 1.0 if s.more & 1 else 0.0
	robot.hover = bool(s.more & 2)
	robot.haul = site != null and (site.field.hands(pid) >= 0 or site.field.freight.carried(pid) >= 0)
	robot.aloft = site != null and site.field.freight.aloft(pid)
	_jet.fly(robot.jet > 0.0 or robot.hover, maxf(robot.jet, 0.25 if Vector2(robot.velocity.x, robot.velocity.z).length() > 1.0 else 0.0))
	robot.hang = bool(s.more & 8)
	robot.drink = _drink
	robot.throwing = _throw
	robot.hook = s.hook


## Leises Knacken, wenn der Funk auf- und zugeht
func _listen() -> void:
	var on := radio.talking > 0.0
	if on != _hearing and sounds:
		sounds.play("radio_on" if on else "radio_off")
	_hearing = on


## Laufendes Werkzeug an- und abstellen
func _run(what: String) -> void:
	if sounds == null or what == _running:
		return
	if _ear.has(_running):
		_ear[_running].stop()
	_running = what
	if what == "":
		return
	if not _ear.has(what):
		_ear[what] = sounds.loop_in_space(what)
		_ear[what].position.y = 1.0
		add_child(_ear[what])
	_ear[what].play()


func _play(what: String) -> void:
	if sounds == null:
		return
	if not _ear.has(what):
		_ear[what] = sounds.in_space(what)
		_ear[what].position.y = 1.0
		add_child(_ear[what])
	_ear[what].play()
