class_name Wheel
extends Control
## Auswahlrad für die Geräte: Mausradtaste halten, in eine Richtung ziehen, loslassen.
## Gezeichnet wie ein Bauplan, das gewählte Feld in Sicherheitsgelb. Benutzt wird das Gerät danach mit G.

const INNER := 118.0
const OUTER := 262.0
const REACH := 90.0              ## so weit zählt eine Mausbewegung, danach dreht man nur noch

var gadgets: Gadgets
var open := false
var pick := -1                   ## gewähltes Feld
var _all: Array[String] = []
var _pull := Vector2.ZERO
var _show := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## false, wenn es noch nichts auszuwählen gibt
func start() -> bool:
	_all = gadgets.owned()
	if _all.is_empty():
		return false
	open = true
	visible = true
	pick = _all.find(gadgets.current)
	_pull = Vector2.ZERO
	_show = 0.0
	return true


func move(by: Vector2) -> void:
	_pull = (_pull + by).limit_length(REACH)
	if _pull.length() > REACH * 0.35:
		var now := posmod(roundi((_pull.angle() + PI * 0.5) / TAU * _all.size()), _all.size())
		if now != pick:
			pick = now
			gadgets.game.sounds.play("bench", 1.8)


func finish() -> void:
	if open and pick >= 0:
		gadgets.choose(_all[pick])
	cancel()


func cancel() -> void:
	open = false
	visible = false


func _process(delta: float) -> void:
	if open:
		_show = move_toward(_show, 1.0, delta * 9.0)
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var grow := lerpf(0.86, 1.0, smoothstep(0.0, 1.0, _show))
	draw_set_transform(c, 0.0, Vector2.ONE * grow * minf(1.0, size.y / 720.0))
	modulate.a = _show
	var n := _all.size()
	var step := TAU / n
	var gap := 0.018 if n > 1 else 0.002      # ganz geschlossen ließe sich der Ring nicht füllen
	for i in n:
		var mid := i * step - PI * 0.5
		var on := i == pick
		var out := OUTER + (12.0 if on else 0.0)
		var shape := _ring(mid - step * 0.5 + gap, mid + step * 0.5 - gap, INNER, out)
		draw_colored_polygon(shape, Color(UiKit.SAFETY, 0.94) if on else Color(UiKit.INK, 0.84))
		shape.append(shape[0])
		draw_polyline(shape, Color(0.10, 0.075, 0.02) if on else Color(Sheet.LINE, 0.65), 2.5 if on else 1.5, true)
		_icon(_all[i], Vector2.from_angle(mid) * (INNER + out) * 0.5, Color(0.10, 0.075, 0.02) if on else UiKit.PAPER)
	draw_circle(Vector2.ZERO, INNER - 10.0, Color(UiKit.INK, 0.90))
	draw_arc(Vector2.ZERO, INNER - 10.0, 0, TAU, 72, Color(Sheet.LINE, 0.65), 1.5, true)
	for i in 36:                 # Skala wie an einem Winkelmesser
		var d := Vector2.from_angle(TAU * i / 36.0)
		draw_line(d * (INNER - 10.0), d * (INNER - (20.0 if i % 3 == 0 else 15.0)), Color(Sheet.LINE, 0.55), 1.2, true)
	if _pull.length() > REACH * 0.35:
		var d := _pull.normalized()
		var side := d.orthogonal() * 8.0
		draw_colored_polygon(PackedVector2Array([d * (INNER + 2.0), d * (INNER - 12.0) + side, d * (INNER - 12.0) - side]), UiKit.SAFETY)
	if pick >= 0:
		var words := String(Upgrades.find(_all[pick]).name).split(" ")
		var lines := PackedStringArray([""])
		for w in words:
			if lines[-1] and (lines[-1] + " " + w).length() > 11:
				lines.append(w)
			else:
				lines[-1] = (lines[-1] + " " + w).strip_edges()
		for i in lines.size():
			draw_string(UiKit.SIGN, Vector2(-100, 0 + (i - (lines.size() - 1) * 0.5) * 28.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 200, 24, UiKit.PAPER)
		draw_string(ThemeDB.fallback_font, Vector2(-80, 52), "then press G", HORIZONTAL_ALIGNMENT_CENTER, 160, 15, UiKit.MUTED)


static func _ring(from: float, to: float, r0: float, r1: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n := maxi(3, int((to - from) * 14.0))
	for i in n + 1:
		p.append(Vector2.from_angle(lerpf(from, to, float(i) / n)) * r1)
	for i in n + 1:
		p.append(Vector2.from_angle(lerpf(to, from, float(i) / n)) * r0)
	return p


## Einfache Strichzeichnungen auf einem Feld von etwa 64 x 64
func _icon(id: String, at: Vector2, ink: Color) -> void:
	var line := func(points: Array, width := 3.5) -> void:
		var p := PackedVector2Array()
		for q: Array in points:
			p.append(at + Vector2(q[0], q[1]))
		draw_polyline(p, ink, width, true)
	var ring := func(x: float, y: float, r: float, from := 0.0, to := TAU, width := 3.5) -> void:
		draw_arc(at + Vector2(x, y), r, from, to, 32, ink, width, true)
	var dot := func(x: float, y: float, r: float) -> void:
		draw_circle(at + Vector2(x, y), r, ink, true, -1.0, true)
	match id:
		"vk":        # Kiste
			line.call([[-26, -14], [26, -14], [26, 20], [-26, 20], [-26, -16]])
			line.call([[-26, 3], [26, 3]])
			line.call([[-14, -14], [-14, 20]], 2.5)
			line.call([[14, -14], [14, 20]], 2.5)
		"vs":        # Schubkarre
			line.call([[32, -18], [16, -14], [-14, -14], [-24, 6], [8, 6], [18, -14]])
			line.call([[8, 6], [14, 22]])
			ring.call(-22, 16, 8.0)
		"vd":        # Drohne
			for s: float in [-1.0, 1.0]:
				line.call([[0, -2], [s * 24, -10]])
				line.call([[s * 10, -16], [s * 38, -16]])
				line.call([[s * 24, -16], [s * 24, -8]])
			line.call([[-9, -6], [9, -6], [9, 6], [-9, 6], [-9, -8]])
			line.call([[-9, 12], [9, 12], [9, 26], [-9, 26], [-9, 10]], 2.5)
		"ms":        # Seilhaken
			line.call([[0, -28], [0, 14]])
			ring.call(0, 6, 18.0, 0.0, PI)
			line.call([[-25, 12], [-18, 3], [-10, 11]])
			line.call([[25, 12], [18, 3], [10, 11]])
			ring.call(0, -26, 5.0, 0.0, TAU, 3.0)
		"mz":        # Seilrutsche
			line.call([[-32, -22], [32, 0]])
			ring.call(2, -4, 6.0)
			line.call([[2, 2], [2, 14]])
			line.call([[-9, 14], [13, 14]])
			line.call([[-28, -20], [-28, 26]], 2.5)
			line.call([[28, 0], [28, 26]], 2.5)
		"mr":        # Rückruf
			ring.call(0, 2, 22.0, -PI * 0.35, PI * 1.15)
			line.call([[-30, -8], [-20, -7], [-15, -17]])
			line.call([[-11, 4], [0, -7], [11, 4]])
			line.call([[-7, 3], [-7, 13], [7, 13], [7, 3]])
		"ro":        # Robos schicken
			line.call([[-16, -10], [16, -10], [16, 14], [-16, 14], [-16, -12]])
			dot.call(-7, 1, 3.5)
			dot.call(7, 1, 3.5)
			line.call([[0, -10], [0, -22]])
			dot.call(0, -24, 4.0)
			line.call([[-24, -2], [-24, 8]])
			line.call([[24, -2], [24, 8]])
			line.call([[-9, 24], [9, 24]])
		"ia":        # Arbeitslampe
			line.call([[-15, -26], [15, -26], [15, -6], [-15, -6], [-15, -28]])
			line.call([[0, -6], [0, 8]])
			line.call([[-16, 26], [0, 8], [16, 26]])
			line.call([[-22, -16], [-30, -16]], 2.5)
			line.call([[22, -16], [30, -16]], 2.5)
		"im":        # Flutlichtmast
			line.call([[0, -12], [0, 26]])
			line.call([[-12, 26], [12, 26]])
			line.call([[-24, -28], [24, -28], [24, -12], [-24, -12], [-24, -30]])
			line.call([[-8, -28], [-8, -12]], 2.5)
			line.call([[8, -28], [8, -12]], 2.5)
			line.call([[-9, 26], [0, 6], [9, 26]], 2.5)
		"iv":        # Vorschau
			ring.call(0, 20, 34.0, -PI * 0.83, -PI * 0.17)
			ring.call(0, -20, 34.0, PI * 0.17, PI * 0.83)
			dot.call(0, 0, 8.0)
		"if":        # Farbfilter
			for q: Array in [[0, -10], [-11, 9], [11, 9]]:
				ring.call(q[0], q[1], 15.0)
		"sn":        # Schubsgewehr
			line.call([[-34, 2], [-18, -2], [14, -2]])
			line.call([[14, -2], [36, -2]], 5.0)
			line.call([[-34, 2], [-34, 14], [-16, 6], [8, 6], [8, -2]])
			line.call([[-10, 6], [-14, 20]])
			line.call([[-14, -12], [8, -12]], 5.0)
			line.call([[-8, -12], [-8, -2]], 2.5)
			line.call([[2, -12], [2, -2]], 2.5)
