class_name MoveSound
extends AudioStreamPlayer3D
## Klang von etwas, das fährt, am Ort des Geschehens: Kran ("crane_loop") und Stahlwagen ("cart_loop").
## Als Kind an Kran oder Wagen hängen, setup() und dann jedes Bild move() aufrufen. Ein- und Ausblenden geht von selbst.

var _db := 0.0
var _want := 0.0
var _now := 0.0


func setup(sounds: Sounds, key: String) -> void:
	stream = (sounds._loops[key] as AudioStreamPlayer).stream
	_db = Sounds.LOOPS[key][0]
	bus = &"Work"
	unit_size = {"crane_loop": 8.0, "train_loop": 12.0}.get(key, 4.0)
	max_distance = {"crane_loop": 60.0, "train_loop": 90.0}.get(key, 30.0)
	max_db = _db


## speed: 0 steht, 1 volle Fahrt
func move(speed: float) -> void:
	_want = clampf(speed, 0.0, 1.0)


func _process(delta: float) -> void:
	_now = move_toward(_now, _want, delta * (3.0 if _want > _now else 4.0))
	if _now < 0.01:
		if playing:
			stop()
		return
	volume_db = _db + linear_to_db(sqrt(_now))
	pitch_scale = 0.82 + 0.18 * _now
	if not playing:
		play(randf() * 3.0)
