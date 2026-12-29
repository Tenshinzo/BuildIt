class_name Clouds
extends Node
## Räumliche Wolken. Weil sie weit weg sind, sieht sie jeder fast gleich, egal wo er steht: Deshalb werden sie nicht
## für jeden Bildpunkt gerechnet, sondern auf eine Karte der Himmelskuppel, je Bild nur ein kleines Feld davon.
## Der Himmel zeigt die letzten beiden Karten, mit dem Wind verschoben und ineinander überblendet.
## Der Wind hängt an der Uhrzeit, so sehen alle Mitspieler dieselben Wolken.

const WIND := 12.0                      ## Kilometer je Tag, genau eine Kachel des Rauschens: Um Mitternacht gibt es keinen Sprung
const FIELDS := 16                      ## die Karte entsteht in 16 x 16 Feldern, alle paar Sekunden eine neue
const SIDE: Array[int] = [768, 1280, 2048]
const STEPS: Array[int] = [20, 30, 44]

var sky := ShaderMaterial.new()
var _maps: Array[SubViewport] = []
var _rects: Array[ColorRect] = []
var _clocks: Array[float] = [0.0, 0.0, 0.0]
var _making := 2                        ## diese Karte entsteht gerade, die beiden anderen sind am Himmel
var _field := 0
var _clock := 0.0
var _side := 0
var _fresh := 0                         ## so viele ganze Karten fehlen noch: am Anfang und nach einem Zeitsprung
var _drawn := true


func _init() -> void:
	sky.shader = load("res://shaders/sky.gdshader")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	for i in 3:
		var v := SubViewport.new()
		v.disable_3d = true
		v.use_hdr_2d = true
		v.transparent_bg = true
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(v)
		var r := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/clouds.gdshader")
		m.set_shader_parameter("noise", load("res://textures/clouds.png"))
		r.material = m
		v.add_child(r)
		_maps.append(v)
		_rects.append(r)
	RenderingServer.frame_post_draw.connect(func() -> void: _drawn = true)
	set_quality(2)


func set_quality(q: int) -> void:
	if _maps.is_empty():
		return
	for r in _rects:
		(r.material as ShaderMaterial).set_shader_parameter("steps", STEPS[q])
	if _side == SIDE[q]:
		return
	_side = SIDE[q]
	for i in 3:
		_maps[i].size = Vector2i(_side, _side)
		(_rects[i].material as ShaderMaterial).set_shader_parameter("side", float(_side))
	_fresh = 2


## Farben für diese Tageszeit. light: Farbe mal Stärke der Sonne oder des Mondes, dusk: Dämmerung
func paint(top: Color, horizon: Color, ground: Color, light: Color, day: float) -> void:
	var l := Vector3(light.r, light.g, light.b)
	sky.set_shader_parameter("top", top)
	sky.set_shader_parameter("horizon", horizon)
	sky.set_shader_parameter("ground", ground)
	sky.set_shader_parameter("sun_light", l)
	var t := top.srgb_to_linear()
	var h := horizon.srgb_to_linear()
	var mean := Vector3(t.r + h.r, t.g + h.g, t.b + h.b) * 0.5
	sky.set_shader_parameter("cloud_sun", l * lerpf(0.30, 0.20, day))
	sky.set_shader_parameter("cloud_sky", mean * lerpf(0.9, 1.15, day))


func set_clock(clock: float) -> void:
	if absf(wrapf(clock - _clock, -0.5, 0.5)) > 0.05:
		_fresh = 2
	_clock = clock


func _process(_delta: float) -> void:
	if not _drawn:                      # nur zählen, was wirklich gezeichnet wurde
		_move()
		return
	_drawn = false
	if _field == 0:
		_clocks[_making] = _clock
		(_rects[_making].material as ShaderMaterial).set_shader_parameter("drift", _clock * WIND)
	var part := float(_side) / FIELDS
	if _fresh > 0:
		_rects[_making].position = Vector2.ZERO
		_rects[_making].size = Vector2(_side, _side)
		_clocks[_making] = _clock
		_field = FIELDS * FIELDS
		_fresh -= 1
	else:
		@warning_ignore("integer_division")
		_rects[_making].position = Vector2(_field % FIELDS, _field / FIELDS) * part
		_rects[_making].size = Vector2(part, part)
		_field += 1
	_maps[_making].render_target_update_mode = SubViewport.UPDATE_ONCE
	if _field >= FIELDS * FIELDS:       # Unterfenster zeichnen vor dem Hauptbild, die Karte ist also gleich fertig
		_field = 0
		sky.set_shader_parameter("now_map", _maps[_making].get_texture())
		sky.set_shader_parameter("old_map", _maps[(_making + 2) % 3].get_texture())
		_making = (_making + 1) % 3
	_move()


func _move() -> void:
	var now := (_making + 2) % 3
	var old := (_making + 1) % 3
	RenderingServer.global_shader_parameter_set("cloud_move", Vector4(_way(now), _way(old), float(_field) / (FIELDS * FIELDS), 1.0))


## So weit sind die Wolken seit dieser Karte gezogen
func _way(i: int) -> float:
	return wrapf(_clock - _clocks[i], -0.5, 0.5) * WIND
