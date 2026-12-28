class_name Sounds
extends Node
## Alle Geräusche werden beim Start berechnet, es gibt keine Audiodateien.

const RATE := 22050

var _one := {}
var _saw: AudioStreamPlayer
var _drive: AudioStreamPlayer
var _saw_mix := 0.0
var _drive_mix := 0.0
var saw_goal := 0.0
var drive_goal := 0.0
var drive_pitch := 1.0


func _ready() -> void:
	seed(7)
	_add("stone", _mix([_burst(0.22, 0.55, 26.0), _ring(0.22, [[2140.0, 0.30], [3270.0, 0.18], [4890.0, 0.08]], 34.0), _ring(0.22, [[150.0, 0.7]], 22.0)], 0.75), -6.0, 4)
	_add("perfect", _ring(0.9, [[1318.5, 0.35], [1976.0, 0.22], [2637.0, 0.12]], 6.5), -14.0, 4)
	_add("early", _burst(0.10, 0.2, 50.0), -14.0)
	_add("done", _chime([659.3, 987.8], 0.09, 1.1), -13.0, 3)
	_add("stage", _chime([392.0, 493.9, 587.3, 784.0, 987.8, 1174.7], 0.13, 2.8), -8.0)
	_add("buy", _chime([1046.5, 1568.0], 0.06, 0.8), -12.0)
	_add("deny", _ring(0.22, [[196.0, 0.6], [185.0, 0.6]], 16.0), -14.0)
	_add("fall", _mix([_burst(0.18, 0.35, 28.0), _ring(0.18, [[310.0, 0.5], [470.0, 0.3]], 26.0)], 0.6), -9.0, 3)
	_add("step", _burst(0.09, 0.18, 46.0), -21.0, 3)
	_add("pick0", _mix([_burst(0.10, 0.4, 44.0), _ring(0.10, [[900.0, 0.4]], 50.0)], 0.6), -15.0, 4)
	_add("pick1", _ring(0.12, [[420.0, 0.6], [610.0, 0.3]], 42.0), -14.0, 4)
	_add("pick2", _ring(0.10, [[3100.0, 0.3], [4400.0, 0.25], [5230.0, 0.15]], 40.0), -18.0, 4)
	_add("swap", _ring(0.12, [[720.0, 0.3], [1080.0, 0.2]], 38.0), -18.0)
	_saw = _loop(_saw_noise())
	_drive = _loop(_ratchet())
	var wind := _loop(_wind())
	wind.volume_db = -30.0
	randomize()
	if AudioServer.get_bus_effect_count(0) == 0:
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -3.0
		AudioServer.add_bus_effect(0, limit)


func play(name: String, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _one[name]
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()


func _process(delta: float) -> void:
	_saw_mix = move_toward(_saw_mix, saw_goal, delta * 9.0)
	_drive_mix = move_toward(_drive_mix, drive_goal, delta * 12.0)
	_saw.volume_db = linear_to_db(maxf(_saw_mix * 0.30, 0.0001))
	_drive.volume_db = linear_to_db(maxf(_drive_mix * 0.22, 0.0001))
	_drive.pitch_scale = drive_pitch


static func set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value < 0.005)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value * value, 0.0001)))


func _add(name: String, data: PackedFloat32Array, db: float, voices := 1) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(data, false)
	p.volume_db = db
	p.max_polyphony = voices
	add_child(p)
	_one[name] = p


func _loop(data: PackedFloat32Array) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(data, true)
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


static func _wav(data: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var peak := 0.001
	for v in data:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(data[i] / peak * 29000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w


static func _burst(length: float, tone: float, decay: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	var low := 0.0
	for i in int(length * RATE):
		low = lerpf(low, randf_range(-1, 1), tone)
		d.append(low * exp(-decay * i / RATE))
	return d


static func _ring(length: float, tones: Array, decay: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	for i in int(length * RATE):
		var t := float(i) / RATE
		var v := 0.0
		for q in tones:
			v += sin(TAU * q[0] * t) * q[1] * exp(-decay * t * (0.6 + q[0] / 4000.0))
		d.append(v * minf(1.0, t * 900.0))
	return d


static func _chime(notes: Array, gap: float, length: float) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(int(length * RATE))
	for k in notes.size():
		var start := int(gap * k * RATE)
		for i in d.size() - start:
			var t := float(i) / RATE
			d[start + i] += (sin(TAU * notes[k] * t) + 0.35 * sin(TAU * notes[k] * 2.0 * t) + 0.12 * sin(TAU * notes[k] * 3.01 * t)) * exp(-3.2 * t) * minf(1.0, t * 400.0)
	return d


static func _mix(layers: Array, first: float) -> PackedFloat32Array:
	var d: PackedFloat32Array = layers[0].duplicate()
	for i in d.size():
		d[i] *= first
		for k in range(1, layers.size()):
			if i < layers[k].size():
				d[i] += layers[k][i] * 0.6
	return d


## Zwei Züge vor und zurück, eine Sekunde
static func _saw_noise() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	var a := 0.0
	var b := 0.0
	for i in RATE:
		var t := float(i) / RATE
		var stroke := absf(sin(TAU * t * 1.5))
		a = lerpf(a, randf_range(-1, 1), 0.55)
		b = lerpf(b, a, 0.12)
		d.append((a - b) * pow(stroke, 0.7) * (0.75 + 0.25 * sin(TAU * t * 170.0)) * (1.0 if fmod(t * 3.0, 2.0) < 1.0 else 0.65))
	return d


static func _ratchet() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	for i in RATE:
		var t := fmod(float(i) / RATE, 1.0 / 14.0)
		d.append((sin(TAU * 1900.0 * t) * 0.6 + randf_range(-1, 1) * 0.5) * exp(-t * 170.0) + sin(TAU * 84.0 * i / RATE) * 0.10)
	return d


static func _wind() -> PackedFloat32Array:
	var n := RATE * 4
	var d := PackedFloat32Array()
	var low := 0.0
	for i in n + RATE:
		low = lerpf(low, randf_range(-1, 1), 0.035)
		d.append(low * (0.7 + 0.3 * sin(TAU * i / (n * 0.5))))
	for i in RATE:   # weiche Naht
		d[i] = lerpf(d[n + i], d[i], float(i) / RATE)
	return d.slice(0, n)
