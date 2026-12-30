class_name MapSheet
extends Control
## Die Zeichnung auf der Blaupausen-Karte: links der Grundriss je Ebene, rechts der Fortschritt je Bereich.
## Liest nur plan.areas, plan.levels und die Bauteile. Ein neues Gebäude braucht deshalb nur neue Daten im Bauplan.

const SIZE := Vector2(1500, 1000)
const LIST_X := 1010.0
const MOST_LEVELS := 2           ## so viele Ebenen passen nebeneinander, gezeigt werden die um den Spieler
const LINE := Color(0.72, 0.89, 1.0)

var game: Node
var _cells: Array = []           ## gezeichnete Ebenen: {level, box, k, o}, um von der Karte in die Welt zu rechnen
var _shapes: Array = []          ## je Bauteil die vier Ecken im Grundriss


func _ready() -> void:
	size = SIZE
	measure()


## Grundrisse aller Bauteile, neu nach einem Wechsel der Baustelle
func measure() -> void:
	_shapes.clear()
	for p: Plan.Part in game.plan.parts:
		var x := p.xform
		var h := p.size * 0.5
		var a := x.basis.x * h.x
		var b := x.basis.y * h.y
		var c := x.basis.z * h.z
		var half := Vector2(absf(a.x) + absf(b.x) + absf(c.x), absf(a.z) + absf(b.z) + absf(c.z))
		var r := Rect2(Vector2(x.origin.x, x.origin.z) - half, half * 2.0)
		_shapes.append(r)


## Die Ebene, auf der jemand steht, und ihre Nachbarn
func _levels() -> Array:
	var all: Array = game.plan.levels
	if all.size() <= MOST_LEVELS:
		return all
	var y: float = game.player.global_position.y + 0.5
	var mine := 0
	for i in all.size():
		if y >= all[i].from:
			mine = i
	return all.slice(clampi(mine, 0, all.size() - MOST_LEVELS), clampi(mine, 0, all.size() - MOST_LEVELS) + MOST_LEVELS)


func _text(at: Vector2, text: String, px: int, c := LINE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, sign := false) -> void:
	draw_string(UiKit.SIGN if sign else get_theme_default_font(), at, text, align, width, px, c)


func _draw() -> void:
	var site: Site = game.site
	var plan: Plan = game.plan
	draw_rect(Rect2(Vector2(), SIZE), Color(0.016, 0.075, 0.170))
	for i in range(1, 60):
		var c := Color(LINE, 0.16 if i % 5 == 0 else 0.06)
		draw_line(Vector2(i * 25, 0), Vector2(i * 25, SIZE.y), c)
		draw_line(Vector2(0, i * 25), Vector2(SIZE.x, i * 25), c)
	draw_rect(Rect2(Vector2(18, 18), SIZE - Vector2(36, 36)), LINE, false, 4.0)
	_text(Vector2(50, 92), net_name(), 58, UiKit.BRASS, 900, HORIZONTAL_ALIGNMENT_LEFT, true)
	var total := 0.0
	for d in site.done:
		total += d
	_text(Vector2(LIST_X, 92), "%d %% built" % floori(100.0 * total / plan.total_points() + 0.001), 50, LINE)

	_cells.clear()
	var levels := _levels()
	# Nebeneinander oder übereinander, je nachdem, wie die Zeichnung größer wird
	var n := levels.size()
	var beside := Vector2((LIST_X - 80.0) / n, 830.0)
	var above := Vector2(LIST_X - 80.0, 830.0 / n)
	var a := INF
	var b := INF
	for l: Dictionary in levels:
		a = minf(a, _scale(_around(l), beside - Vector2(20, 85)))
		b = minf(b, _scale(_around(l), above - Vector2(20, 85)))
	for i in n:
		var cell := beside if a >= b else above
		_level(levels[i], Rect2(Vector2(45, 115) + cell * (Vector2(i, 0) if a >= b else Vector2(0, i)), cell - Vector2(20, 20)))
	_list(site, plan)
	_draw_marks()


## Die Stelle in der Welt zu einem Punkt auf der Zeichnung, null außerhalb der Grundrisse.
## Auf einem Bauteil ist es dieses Bauteil, sonst der Boden der Ebene.
func spot(at: Vector2, space: World3D) -> Variant:
	for c: Dictionary in _cells:
		if not c.box.has_point(at):
			continue
		var flat: Vector2 = (at - c.o) / c.k
		var best: Plan.Part = null
		for p: Plan.Part in game.plan.parts:
			var y := p.xform.origin.y
			if y >= c.level.from and y < c.level.to and _shapes[p.id].grow(0.05).has_point(flat) and (best == null or _shapes[p.id].get_area() < _shapes[best.id].get_area()):
				best = p
		if best:
			return best.xform.origin
		var top := Vector3(flat.x, minf(c.level.to, 12.0), flat.y)
		var h := space.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, Vector3(flat.x, -3.0, flat.y), 1))
		return h.position if h else Vector3(flat.x, 0.0, flat.y)
	return null


## Markierungen der Spieler. Was außerhalb liegt, rutscht an den Rand der passenden Ebene.
func _draw_marks() -> void:
	for m: Dictionary in game.marks.list.values():
		var cell := {}
		for c: Dictionary in _cells:
			if cell.is_empty() or m.at.y >= c.level.from - 0.05:
				cell = c
		if cell.is_empty():
			continue
		var at: Vector2 = cell.o + Vector2(m.at.x, m.at.z) * cell.k
		at = at.clamp(cell.box.position + Vector2(20, 60), cell.box.end - Vector2(20, 10))
		var a := Marks.shown(m)
		var wave := fposmod(m.age, 1.1) / 1.1
		draw_arc(at, 14.0 + 46.0 * wave, 0, TAU, 40, Color(m.color, a * (1.0 - wave)), 6.0, true)
		var c := at - Vector2(0, 42)
		for q: Array in [[Color(0, 0, 0, a), 27.0, 0.0], [Color(m.color, a), 21.0, 7.0]]:
			draw_circle(c, q[1], q[0])
			draw_colored_polygon(PackedVector2Array([at - Vector2(0, q[2]), c + Vector2(q[1] * 0.84, 10), c + Vector2(-q[1] * 0.84, 10)]), q[0])
		draw_circle(c, 8, Color(0, 0, 0, a))


## Der Ausschnitt einer Ebene: alle ihre Bauteile mit etwas Rand
func _around(level: Dictionary) -> Rect2:
	var out := Rect2()
	for p: Plan.Part in game.plan.parts:
		if p.xform.origin.y >= level.from and p.xform.origin.y < level.to:
			out = _shapes[p.id] if out.size == Vector2.ZERO else out.merge(_shapes[p.id])
	return out.grow(1.0)


static func _scale(r: Rect2, room: Vector2) -> float:
	return minf(room.x / r.size.x, room.y / r.size.y)


func net_name() -> String:
	if game.sandbox:
		return "Test world"
	return game.net.world_name if game.net.world_name else "Building site"


func _level(level: Dictionary, room: Rect2) -> void:
	var site: Site = game.site
	_text(Vector2(room.position.x, room.position.y + 34), level.name, 34, LINE)
	var box := Rect2(room.position + Vector2(0, 55), room.size - Vector2(0, 55))
	draw_rect(box, Color(LINE, 0.35), false, 2.0)
	var bounds := _around(level)
	var k := _scale(bounds, box.size)
	var o := box.get_center() - bounds.get_center() * k
	_cells.append({"level": level, "box": box, "k": k, "o": o})
	for p: Plan.Part in game.plan.parts:
		var y := p.xform.origin.y
		if y < level.from or y >= level.to:
			continue
		var r: Rect2 = _shapes[p.id]
		r = Rect2(o + r.position * k, (r.size * k).max(Vector2.ONE * 3.0))
		if site.is_done(p.id):
			draw_rect(r, Color(0.80, 0.92, 1.0, 0.50))
			draw_rect(r, Color(LINE, 0.9), false, 1.5)
		elif site.is_open(p.id):
			var c := Mats.TONES[site.act(p.id)]
			draw_rect(r, Color(c, 0.55))
			draw_rect(r, c, false, 3.0)
		else:
			draw_rect(r, Color(LINE, 0.40 if p.stage == site.stage else 0.18), false, 1.5)
	var who := {game.player.pid: game.player}
	who.merge(game.net.mates)
	for pid: int in who:
		var at: Vector3 = who[pid].global_position
		var q := o + Vector2(at.x, at.z) * k
		if at.y + 0.5 < level.from or at.y + 0.5 >= level.to or not box.has_point(q):
			continue
		var c: Color = Robot.COLORS[game.net.people[pid].color] if game.net.people.has(pid) else UiKit.BRASS
		draw_circle(q, 13, Color.BLACK)
		draw_circle(q, 10, c)
		if game.net.people.has(pid):
			_text(q + Vector2(18, 9), str(game.net.people[pid].name), 26, Color.WHITE)


## Bereiche mit Balken. Fertige rutschen nach unten, wenn nicht alle Platz haben.
func _list(site: Site, plan: Plan) -> void:
	var have := []
	for i in plan.areas.size():
		have.append([0.0, 0.0, i])
	for p in plan.parts:
		have[p.area][0] += site.done[p.id]
		have[p.area][1] += p.total()
	have = have.filter(func(a: Array) -> bool: return a[1] > 0.0)
	if have.size() > 8:
		have.sort_custom(func(a: Array, b: Array) -> bool:
			var x: bool = a[0] >= a[1]
			var y: bool = b[0] >= b[1]
			return a[2] < b[2] if x == y else y)
	for i in mini(have.size(), 8):
		var a: Array = have[i]
		var share: float = a[0] / a[1]
		var y := 165.0 + i * 82.0
		var ready: bool = share > 0.9999
		_text(Vector2(LIST_X, y), plan.areas[a[2]], 32, UiKit.GOOD if ready else LINE, 350)
		_text(Vector2(LIST_X, y), "Done" if ready else "%d %%" % floori(share * 100.0), 32, UiKit.GOOD if ready else LINE, 440, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(LIST_X, y + 14, 440, 16), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(LIST_X, y + 14, 440 * share, 16), UiKit.GOOD if ready else UiKit.BRASS)
	for i in 5:
		var at := Vector2(LIST_X + (i % 3) * 150, 880 + (i / 3) * 48)
		draw_rect(Rect2(at - Vector2(0, 24), Vector2(28, 28)), Mats.TONES[i])
		_text(at + Vector2(40, 2), ["Hammer", "Saw", "Screw", "Fit", "Weld"][i], 28)
