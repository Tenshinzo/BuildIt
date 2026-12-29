class_name Arrival
extends CanvasLayer
## Zwischensequenz: Der erste Zug kommt an, sobald Wände und Dach des Bahnhofs stehen. Läuft bei jedem für sich und lässt sich überspringen.

const BAR := 0.11                    ## Höhe der schwarzen Balken, Anteil am Bild
const LAST := 21.5
const BLEND := 0.35
## Einstellungen im Levelplan: Beginn, Kamera von, nach, Blick von, nach. Ohne Blick folgt sie der Lok.
const SHOTS: Array[Array] = [
	[0.0, Vector3(21, 5.6, 11.6), Vector3(19, 5.0, 11.6), Vector3(52, 1.5, 8.0), Vector3(48, 1.6, 8.0)],
	[4.6, Vector3(33.0, 1.05, 11.4), Vector3(32.0, 1.0, 11.2)],
	[8.0, Vector3(38, 4.2, 12.4), Vector3(33, 3.4, 12.0), Vector3(4, 4.2, 11.0), Vector3(4, 3.4, 10.0)],
	[14.6, Vector3(-3.4, 2.2, 14.9), Vector3(-5.4, 2.0, 14.4), Vector3(-12.5, 0.9, 14.9), Vector3(-12.5, 0.9, 13.9)],
]
const START := 4.0                   ## so weit ist der Zug zu Beginn schon auf seinem Fahrplan

var game: Node
var running := false
var _t := 0.0
var _train := -1.0                   ## Fahrplan des Zuges, -1: keiner
var _cam := Camera3D.new()
var _bars: Array[ColorRect] = []
var _fade := ColorRect.new()
var _text := Label.new()
var _skip := Label.new()


func _ready() -> void:
	layer = 20
	visible = false
	process_priority = 12            # nach Spieler und Arbeit
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 55.0
	add_child(_cam)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.anchor_bottom = BAR if i == 0 else 1.0
		b.anchor_top = 0.0 if i == 0 else 1.0 - BAR
		add_child(b)
		_bars.append(b)
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	for l: Label in [_text, _skip]:
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.anchor_top = 1.0 - BAR
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 26 if l == _text else 16)
		add_child(l)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip.offset_right = -36.0
	_skip.modulate.a = 0.7
	_skip.text = "[Space]  Skip"


## Alle Zwischensequenzen, die auf diese Baustelle passen, für die Developer Tools
func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if game.plan.kind == Plan.STATION:
		out.append({"id": &"arrival", "name": "First train arrives"})
	return out


## Zeigt nur Bilder, der Spielstand bleibt, wie er ist.
func play(id: StringName) -> void:
	if id == &"arrival" and game.plan.kind == Plan.STATION:
		arrive()


## Beginnt, sobald kein anderes Fenster offen ist. after läuft am Ende.
func arrive(after := Callable()) -> void:
	while game.playing and (not game.player.active or game.chat.typing):
		await get_tree().create_timer(0.3, false).timeout
	if not game.playing or running:
		return
	game._capture(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	running = true
	visible = true
	game.hud.visible = false
	game.worker.visible = false
	_t = 0.0
	_train = START
	_cam.current = true
	_cam.attributes = game.world.camera_attributes
	while running:
		await get_tree().process_frame
	visible = false
	game.hud.visible = true
	game.worker.visible = true
	game.player.cam.current = true
	if game.playing:
		_train = maxf(_train, Freight.LEAVE)       # draußen fährt er wieder ab
		game._capture(true)
		if after.is_valid():
			after.call()
	else:
		_train = -1.0
		game.railway.end_show()


func _input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventKey or event is InputEventMouse:
		if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.physical_keycode in [KEY_SPACE, KEY_ESCAPE]:
			running = false
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _train >= 0.0:
		_train += delta
		if running:
			_train = minf(_train, Freight.LEAVE - 1.1)       # wartet, bis die Sequenz vorbei ist
		if _train > Freight.END or not game.playing or (not running and game.site.field.freight.trains.has(0)):
			_train = -1.0
			game.railway.end_show()
		else:
			game.railway.run_train(-1, _train, delta)
	if not running:
		return
	_t += delta
	if _t >= (LAST if game.site.field.freight.open() else SHOTS[-1][0]) or not game.playing:
		running = false
		return
	show_at(_t)


## Kamera, Text und Blende zu dieser Zeit
func show_at(t: float) -> void:
	var i := 0
	while i + 1 < SHOTS.size() and t >= SHOTS[i + 1][0]:
		i += 1
	var s: Array = SHOTS[i]
	var ends: float = SHOTS[i + 1][0] if i + 1 < SHOTS.size() else LAST
	var u := clampf((t - s[0]) / (ends - s[0]), 0.0, 1.0)
	var from: Vector3 = Station.TO * (s[1] as Vector3).lerp(s[2], u)
	var to := Vector3(Freight.engine_at(START + t), 2.0, Freight.TRACKS[0].x)
	if s.size() > 3:
		to = (s[3] as Vector3).lerp(s[4], u)
	_cam.global_transform = Transform3D(Basis(), from).looking_at(Station.TO * to)
	_fade.color.a = clampf(1.0 - minf(t - s[0], ends - t) / BLEND, 0.0, 1.0)
	_text.text = ["The station is open", "Here comes the first train", "Welcome to platform 1", "Order decorations at the green placeholders. A train brings them"][i]
