class_name Sounds
extends Node
## Spielt alle Geräusche ab. Die Dateien in sounds/ entstehen mit tools/sound/bauen.py.

## Name -> [Fassungen, Lautstärke in dB, gleichzeitige Stimmen, Tonhöhe streuen]
const LIST := {
	"hammer_stone": [6, -5.0, 4, true],
	"hammer_panel": [4, -5.0, 4, true],
	"hammer_slate": [4, -8.0, 4, true],
	"saw_push": [4, -9.0, 2, true],
	"saw_pull": [3, -15.0, 2, true],
	"japan_pull": [3, -11.0, 2, true],
	"japan_push": [2, -20.0, 2, true],
	"power_hit": [3, -10.0, 2, true],
	"jack_hit": [3, -10.0, 2, true],
	"screw_tight": [3, -15.0, 2, true],
	"take_stone": [3, -12.0, 4, true],
	"take_wood": [3, -14.0, 4, true],
	"take_screws": [4, -14.0, 4, true],
	"take_glass": [2, -17.0, 2, true],
	"set_glass": [2, -15.0, 2, true],
	"glass_break": [4, -6.0, 3, true],
	"step_grass": [4, -21.0, 3, true],
	"step_path": [5, -21.0, 3, true],
	"step_wood": [4, -15.0, 3, true],
	"step_stone": [4, -20.0, 3, true],
	"land": [2, -13.0, 2, true],
	"offcut": [3, -9.0, 3, true],
	"swap": [2, -17.0, 1, true],
	"early": [2, -20.0, 2, true],
	"deny": [1, -15.0, 1, false],
	"stick_start": [2, -17.0, 2, true],
	"stick_stop": [2, -21.0, 2, true],
	"mig_start": [2, -18.0, 2, true],
	"mig_stop": [2, -22.0, 2, true],
	"laser_start": [1, -20.0, 2, false],
	"laser_stop": [1, -23.0, 2, false],
	"visor_down": [2, -15.0, 1, true],
	"visor_up": [2, -17.0, 1, true],
	"take_steel": [3, -13.0, 3, true],
	"set_steel": [3, -11.0, 3, true],
	"fit_steel": [3, -11.0, 3, true],
	"crane_set": [2, -10.0, 2, true],
	"weld_done": [1, -18.0, 3, false],
	"marker": [1, -17.0, 3, false],
	"perfect": [1, -22.0, 4, false],
	"done": [3, -17.0, 3, false],
	"stage": [1, -12.0, 1, false],
	"buy": [1, -12.0, 2, false],
	"bench": [1, -13.0, 1, false],
	"shove_shot": [3, -13.0, 2, true],
	"shove_hit": [3, -12.0, 2, true],
	"bonk": [3, -12.0, 2, true],
	"train_whistle": [1, -14.0, 1, false],
	"train_hiss": [1, -19.0, 2, true],
	"radio_on": [1, -26.0, 2, false],
	"radio_off": [1, -26.0, 2, false],
}
## Laufende Werkzeuge: Name -> [Lautstärke in dB, läuft hoch und aus wie ein Motor].
## Bewusst leiser als die Hammerschläge, denn sie sind minutenlang zu hören.
const LOOPS := {
	"screw_loop": [-14.0, false],
	"ratchet_loop": [-12.0, false],
	"driver_loop": [-13.0, true],
	"impact_loop": [-12.0, true],
	"jigsaw_loop": [-11.0, true],
	"circular_loop": [-10.0, true],
	"stick_loop": [-14.0, true],
	"mig_loop": [-14.0, true],
	"laser_loop": [-15.0, true],
	"crane_loop": [-13.0, true],
	"cart_loop": [-14.0, true],
	"train_loop": [-12.0, true],
}
## Meldungen der Oberfläche hallen nicht im Raum.
const FLAT: Array[String] = ["deny", "perfect", "done", "stage", "buy", "radio_on", "radio_off", "weld_done", "marker"]
## Sind aufeinander gestimmt. Eine andere Tonhöhe würde schief klingen, play() übergeht sie hier.
const TUNED: Array[String] = ["perfect", "done", "stage", "weld_done", "marker"]
const WELDERS: Array[String] = ["stick", "mig", "laser"]      ## einfach, Schutzgas, Laser
const MATERIALS: Array[String] = ["take_stone", "take_wood", "take_screws"]
const SILENT := -80.0
const VOICES := &"Voices"         ## Stimmen der Mitspieler
const RADIO := &"Radio"           ## Stimmen aus dem Funkgerät, schmal und leicht verzerrt

var _one := {}
var _loops := {}
var _mix := {}
var _drift := 0.0
var _beds := {}
var _room := 0.0
var _night := 0.0
var _last_take := 0
var _reverb := AudioEffectReverb.new()
var _muffle := AudioEffectLowPassFilter.new()
var running := ""               ## Schleife des Werkzeugs, das gerade läuft
var gauge := 0.0                ## Fortschritt der Schraube, 0 bis 1
var _weld := ""
var _weld_gauge := 0.0
var _weld_rest := 9.0
var room := 0.0                 ## 0 im Freien, 1 im fertigen Raum
var night := 0.0                ## 0 Tag, 1 Nacht


func _ready() -> void:
	_buses()
	for key: String in LIST:
		var row: Array = LIST[key]
		var mix := AudioStreamRandomizer.new()
		mix.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		for i: int in row[0]:
			mix.add_stream(-1, load("res://sounds/%s_%d.wav" % [key, i]))
		if row[3]:
			mix.random_pitch = 1.05
			mix.random_volume_offset_db = 1.5
		var p := AudioStreamPlayer.new()
		p.stream = mix
		p.volume_db = row[1]
		p.max_polyphony = row[2]
		p.bus = &"Master" if FLAT.has(key) else &"Work"
		add_child(p)
		_one[key] = p
	for key: String in LOOPS:
		_loops[key] = _loop(key, &"Work")
		_loops[key].stream_paused = true
		_mix[key] = 0.0
	for key: String in ["day", "night", "wind"]:
		_beds[key] = _loop(key, &"Outside")


func play(key: String, pitch := 1.0, db := 0.0) -> void:
	var p: AudioStreamPlayer = _one[key]
	p.volume_db = LIST[key][1] + db
	p.pitch_scale = 1.0 if TUNED.has(key) else pitch
	p.play()


## Dasselbe Geräusch an einem Ort im Raum, für Mitspieler
func in_space(key: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = (_one[key] as AudioStreamPlayer).stream
	p.volume_db = LIST[key][1]
	p.max_polyphony = 2
	p.unit_size = 5.0
	p.max_distance = 45.0
	p.bus = &"Work"
	return p


## Schleife zu Werkzeug und Stufe, leer bei Werkzeugen, die in einzelnen Zügen oder Schlägen klingen
static func loop_of(tool: int, tier: int) -> String:
	if tool == Plan.SCREW:
		return ["screw_loop", "ratchet_loop", "driver_loop", "impact_loop"][mini(tier, 3)]
	if tool == Plan.SAW and tier > 1:
		return "jigsaw_loop" if tier == 2 else "circular_loop"
	return ""


## Ein Zug der Handsägen. Die erste schneidet auf Stoß, die Japansäge auf Zug.
static func stroke_of(tier: int, push: bool) -> String:
	if tier == 0:
		return "saw_push" if push else "saw_pull"
	return "japan_push" if push else "japan_pull"


## Schweißen, jedes Bild aufrufen. tier: 0 einfach, 1 Schutzgas, 2 Laser, -1 aus. seam: Fortschritt der Naht, 0 bis 1.
## Zünden, Übergang und Aufhören macht diese Funktion selbst.
func weld(tier: int, seam := 0.0) -> void:
	var now: String = WELDERS[mini(tier, 2)] if tier >= 0 else ""
	if now != "":
		_weld_gauge = seam
	if now == _weld:
		return
	if now != "":
		play(now + "_start", 1.0, -8.0 * (1.0 - clampf(_weld_rest, 0.0, 1.0)))      # kurzes Absetzen zündet leiser
	else:
		play(_weld + "_stop")
	_weld_rest = 0.0
	_weld = now


## Laufendes Werkzeug eines Mitspielers
func loop_in_space(key: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = (_loops[key] as AudioStreamPlayer).stream
	p.volume_db = LOOPS[key][0] - 3.0
	p.max_db = p.volume_db
	p.unit_size = 4.0
	p.max_distance = 30.0
	p.bus = &"Work"
	return p


func hammer(material: StringName, perfect: bool, tier := 0) -> void:
	var key := "hammer_stone"
	if material == &"plaster":
		key = "hammer_panel"
	elif String(material).begins_with("slate"):
		key = "hammer_slate"
	elif material == &"steel":
		play("fit_steel", 0.92, -6.0)
	var pitch := 1.04 if perfect else 0.97
	if tier < 2:
		play(key, pitch * (0.86 if tier == 1 else 1.0))      # der Fäustel ist schwerer
		return
	play(key, pitch * 0.9, -7.0)
	play("power_hit" if tier == 2 else "jack_hit", pitch)


## Beim Beladen kommen bis zu 18 Stück in der Sekunde, hörbar bleibt etwa jedes zweite.
func take(material: int, fill: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_take < 90:
		return
	_last_take = now
	play(MATERIALS[material], 0.92 + 0.2 * fill)


func _process(delta: float) -> void:
	_drift += delta
	_weld_rest += delta
	for key: String in LOOPS:
		var on := running == key or _weld != "" and key == _weld + "_loop"
		var was: float = _mix[key]
		if was == 0.0 and not on:
			continue
		var motor: bool = LOOPS[key][1]
		var now := move_toward(was, 1.0 if on else 0.0, delta * ((9.0 if on else 5.0) if motor else 12.0))
		_mix[key] = now
		var p: AudioStreamPlayer = _loops[key]
		p.stream_paused = now == 0.0
		p.volume_db = _db(db_to_linear(LOOPS[key][0]) * now)
		var pitch := 0.94 + (_weld_gauge if WELDERS.has(key.trim_suffix("_loop")) else gauge) * (0.08 if motor else 0.20)
		if motor:      # hochlaufen, und ein wenig schwanken, sonst ermüdet der gleiche Ton
			pitch *= 0.72 + 0.28 * now + 0.012 * sin(_drift * 1.3) + 0.008 * sin(_drift * 3.1)
		p.pitch_scale = pitch
	_room = move_toward(_room, room, delta * 2.0)
	_reverb.wet = _room * 0.20
	_muffle.cutoff_hz = lerpf(16000.0, 1500.0, sqrt(_room))
	_night = move_toward(_night, night, delta * 0.15)
	var outside := 1.0 - 0.45 * _room
	_beds.day.volume_db = _db(sqrt(1.0 - _night) * 0.10 * outside)
	_beds.night.volume_db = _db(sqrt(_night) * 0.14 * outside)
	_beds.wind.volume_db = _db(0.08 * outside)


static func set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value < 0.005)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value * value, 0.0001)))


## value 0 bis 1, bei 0.5 unverändert
## Teilregler: 1 ist die normale Lautstärke
static func set_part(bus: StringName, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, value < 0.005)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value * value, 0.0001)))


static func set_voices(value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(VOICES), linear_to_db(maxf(value * value * 4.0, 0.0001)))


static func _db(gain: float) -> float:
	return maxf(linear_to_db(maxf(gain, 0.0001)), SILENT)


func _loop(key: String, bus: StringName) -> AudioStreamPlayer:
	var s: AudioStream
	if ResourceLoader.exists("res://sounds/%s.ogg" % key):
		s = load("res://sounds/%s.ogg" % key)
		s.loop = true
	else:                          # selbst gerechnet
		s = load("res://sounds/%s.wav" % key)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = roundi(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = SILENT
	p.bus = bus
	add_child(p)
	p.play()
	return p


func _buses() -> void:
	if AudioServer.get_bus_index(&"Work") >= 0:
		return
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)
	_reverb.room_size = 0.32
	_reverb.damping = 0.55
	_reverb.hipass = 0.15
	_reverb.dry = 1.0
	_reverb.wet = 0.0
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, VOICES)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	AudioServer.add_bus()
	var on_air := AudioServer.bus_count - 1
	AudioServer.set_bus_name(on_air, RADIO)
	AudioServer.set_bus_send(on_air, VOICES)
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 380.0
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 3000.0
	var rough := AudioEffectDistortion.new()
	rough.mode = AudioEffectDistortion.MODE_OVERDRIVE
	rough.drive = 0.12
	rough.post_gain = -2.0
	for e: AudioEffect in [low, rough, high]:
		AudioServer.add_bus_effect(on_air, e)
	for q in [[&"Work", _reverb], [&"Outside", _muffle]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, q[0])
		AudioServer.set_bus_send(i, &"Master")
		AudioServer.add_bus_effect(i, q[1])
