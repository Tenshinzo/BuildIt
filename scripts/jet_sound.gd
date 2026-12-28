class_name JetSound
extends Node3D
## Klang eines Jetpacks: zünden, brummen, Schub, ausgehen. Für den eigenen Spieler, Mitspieler und Helfer.
## Einmal anlegen, dann jedes Bild fly() aufrufen. Alle Übergänge macht dieser Knoten selbst.

const HOVER := -14.0            ## Brummen in dB, läuft auch beim Arbeiten in der Luft
const THRUST := -16.0           ## Luftstrom beim Steigen, kommt zum Brummen dazu
const START := -13.0
const STOP := -22.0
const OTHERS := -5.0            ## andere sind leiser als das eigene Jetpack

var spatial := false            ## vor add_child setzen: true für Mitspieler und Helfer, klingt dann am Ort
var _parts := {}
var _on := false
var _run := 0.0
var _push := 0.0
var _want := 0.0
var _time := 0.0
var _rest := 9.0


func _ready() -> void:
	for key: String in ["jet_hover", "jet_thrust"]:
		var s: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % key)
		s.loop = true
		_parts[key] = _voice(s)
	for key: String in ["jet_start", "jet_stop"]:
		var mix := AudioStreamRandomizer.new()
		mix.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		mix.random_pitch = 1.04
		for i in 2:
			mix.add_stream(-1, load("res://sounds/%s_%d.wav" % [key, i]))
		_parts[key] = _voice(mix)


## on: Düsen laufen. thrust: 0 schweben auf der Stelle, 1 voll steigen, dazwischen für Seitwärtsflug
func fly(on: bool, thrust := 0.0) -> void:
	_want = clampf(thrust, 0.0, 1.0) if on else 0.0
	if on == _on:
		return
	_on = on
	if on:
		# Wer die Taste schnell antippt, hört nicht jedes Mal eine volle Zündung.
		_shot("jet_start", START - 9.0 * (1.0 - clampf(_rest / 1.5, 0.0, 1.0)))
	elif _run > 0.5:
		_shot("jet_stop", STOP)
	_rest = 0.0


func _process(delta: float) -> void:
	_rest += delta
	_run = move_toward(_run, 1.0 if _on else 0.0, delta * (3.0 if _on else 4.0))
	_push = lerpf(_push, _want, 1.0 - exp(-delta * (6.0 if _want > _push else 2.5)))
	_time += delta
	var drift := 1.0 + 0.010 * sin(_time * 0.9) + 0.006 * sin(_time * 2.3)
	_hold("jet_hover", HOVER, _run * (1.0 + 0.15 * _push), (0.85 + 0.15 * _run + 0.10 * _push) * drift)
	_hold("jet_thrust", THRUST, _run * _push, (0.85 + 0.20 * _push) * drift)


func _hold(key: String, db: float, gain: float, pitch: float) -> void:
	var p: Node = _parts[key]
	if gain < 0.004:
		if p.playing:
			p.stop()
		return
	p.volume_db = db + linear_to_db(gain) + (OTHERS if spatial else 0.0)
	p.pitch_scale = pitch
	if not p.playing:
		p.play(randf() * 7.0)      # mehrere Jetpacks sollen nicht im Gleichtakt brummen


func _shot(key: String, db: float) -> void:
	var p: Node = _parts[key]
	p.volume_db = db + (OTHERS if spatial else 0.0)
	p.play()


func _voice(s: AudioStream) -> Node:
	var p: Node = AudioStreamPlayer3D.new() if spatial else AudioStreamPlayer.new()
	p.stream = s
	p.bus = &"Work"
	if spatial:
		p.unit_size = 4.0
		p.max_distance = 35.0
		p.max_db = 0.0
	add_child(p)
	return p
