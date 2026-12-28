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
	"screw_tight": [3, -11.0, 2, true],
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
	"perfect": [1, -21.0, 4, false],
	"done": [1, -14.0, 3, false],
	"stage": [1, -7.0, 1, false],
	"buy": [1, -8.0, 2, false],
	"bench": [1, -13.0, 1, false],
}
## Meldungen der Oberfläche hallen nicht im Raum.
const FLAT: Array[String] = ["deny", "perfect", "done", "stage", "buy"]
const MATERIALS: Array[String] = ["take_stone", "take_wood", "take_screws"]
const SILENT := -80.0
const VOICES := &"Voices"         ## Stimmen der Mitspieler

var _one := {}
var _screw: AudioStreamPlayer
var _beds := {}
var _screw_mix := 0.0
var _room := 0.0
var _night := 0.0
var _last_take := 0
var _reverb := AudioEffectReverb.new()
var _muffle := AudioEffectLowPassFilter.new()
var screw_goal := 0.0
var screw_pitch := 1.0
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
	_screw = _loop("screw_loop", &"Work")
	for key: String in ["day", "night", "wind"]:
		_beds[key] = _loop(key, &"Outside")


func play(key: String, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _one[key]
	p.pitch_scale = pitch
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


func hammer(material: StringName, perfect: bool) -> void:
	var key := "hammer_stone"
	if material == &"plaster":
		key = "hammer_panel"
	elif String(material).begins_with("slate"):
		key = "hammer_slate"
	play(key, 1.04 if perfect else 0.97)


## Beim Beladen kommen bis zu 18 Stück in der Sekunde, hörbar bleibt etwa jedes zweite.
func take(material: int, fill: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_take < 90:
		return
	_last_take = now
	play(MATERIALS[material], 0.92 + 0.2 * fill)


func _process(delta: float) -> void:
	_screw_mix = move_toward(_screw_mix, screw_goal, delta * 12.0)
	_screw.volume_db = _db(_screw_mix * 0.24)
	_screw.pitch_scale = screw_pitch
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
static func set_voices(value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(VOICES), linear_to_db(maxf(value * value * 4.0, 0.0001)))


static func _db(gain: float) -> float:
	return maxf(linear_to_db(maxf(gain, 0.0001)), SILENT)


func _loop(key: String, bus: StringName) -> AudioStreamPlayer:
	var s: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % key)
	s.loop = true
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
	for q in [[&"Work", _reverb], [&"Outside", _muffle]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, q[0])
		AudioServer.set_bus_send(i, &"Master")
		AudioServer.add_bus_effect(i, q[1])
