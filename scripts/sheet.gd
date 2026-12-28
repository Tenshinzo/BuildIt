class_name Sheet
extends StyleBox
## Hintergrund aller Fenster: ein Blatt Blaupause mit Raster, Zeichnungsrahmen und Passmarken.
## Mit "tape" läuft oben ein Streifen Warnband, das kennzeichnet die großen Fenster.

const BLUE := Color(0.040, 0.135, 0.245)
const LINE := Color(0.62, 0.84, 1.0)

var alpha := 0.9
var grid := 22.0
var frame := true
var tape := false
var accent := Color.TRANSPARENT      ## farbige Kante links, für hervorgehobene Zeilen
var warn := 0.0                      ## 0 bis 1: rot aufleuchten


func _draw(item: RID, r: Rect2) -> void:
	var rs := RenderingServer
	rs.canvas_item_add_rect(item, Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.28 * alpha))
	rs.canvas_item_add_rect(item, r, Color(BLUE.lerp(Color(0.62, 0.10, 0.06), warn), alpha))
	var thin := PackedVector2Array()
	var bold := PackedVector2Array()
	for axis in 2:
		var i := 1
		while i * grid < r.size[axis] - 1.0:
			var a := r.position
			a[axis] += i * grid
			var b := a
			b[1 - axis] += r.size[1 - axis]
			(bold if i % 5 == 0 else thin).append_array([a, b])
			i += 1
	if not thin.is_empty():
		rs.canvas_item_add_multiline(item, thin, [Color(LINE, 0.045)], 1.0)
	if not bold.is_empty():
		rs.canvas_item_add_multiline(item, bold, [Color(LINE, 0.10)], 1.0)
	if frame:
		_frame(item, r)
	if accent.a > 0.0:
		rs.canvas_item_add_rect(item, Rect2(r.position, Vector2(5, r.size.y)), accent)
	if tape:
		_tape(item, Rect2(r.position, Vector2(r.size.x, 12)))


func _frame(item: RID, r: Rect2) -> void:
	var rs := RenderingServer
	var in_by := 6.0
	var q := r.grow(-in_by)
	if tape:
		q = Rect2(q.position + Vector2(0, 12), q.size - Vector2(0, 12))
	var c := [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
	for i in 4:
		rs.canvas_item_add_line(item, c[i], c[(i + 1) % 4], Color(LINE, 0.42), 1.5, true)
	if not tape:
		return
	for i in 4:       # Passmarken in den Ecken
		var to_mid: Vector2 = (q.get_center() - c[i]).sign()
		var m: Vector2 = c[i] + to_mid * 11.0
		rs.canvas_item_add_line(item, m - Vector2(6, 0), m + Vector2(6, 0), Color(LINE, 0.55), 1.0)
		rs.canvas_item_add_line(item, m - Vector2(0, 6), m + Vector2(0, 6), Color(LINE, 0.55), 1.0)


func _tape(item: RID, r: Rect2) -> void:
	var rs := RenderingServer
	rs.canvas_item_add_rect(item, r, UiKit.SAFETY)
	var h := r.size.y
	var x := r.position.x - h
	while x < r.end.x:
		var p := PackedVector2Array()
		for q: Vector2 in [Vector2(x, r.end.y), Vector2(x + h, r.position.y), Vector2(x + h * 2.0, r.position.y), Vector2(x + h, r.end.y)]:
			p.append(Vector2(clampf(q.x, r.position.x, r.end.x), q.y))
		if p[2].x - p[1].x > 0.5 or p[3].x - p[0].x > 0.5:
			rs.canvas_item_add_polygon(item, p, [Color(0.07, 0.07, 0.08)])
		x += h * 2.0
