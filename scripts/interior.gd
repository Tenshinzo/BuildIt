class_name Interior
extends RefCounted
## Der Innenausbau des Empfangsgebäudes: in der Mitte die Halle von Tor zu Tor, nach vorn der Wartesaal mit Café, nach hinten der Fahrkartensaal.
## Alles steht auf dem Hallenboden und ist von dort zu erreichen. Maße wie in Station, im Levelplan.

const STAGE := 6
const WALLS: Array[float] = [11.2, 22.8]         ## Mitte der beiden Zwischenwände in z
const DEEP := 0.36                               ## so dick sind sie
const COURSE := 0.80
const COURSES := 4
const OPEN := Vector2(-8.6, -5.4)                ## Durchgang darin, in x
const IN_X := Vector2(-13.4, -0.6)               ## Innenmaße der Halle
const IN_Z := Vector2(-1.4, 35.4)
const HALL := 10                                  ## Bereiche auf der Karte
const WAITING := 11
const TICKETS := 12
const DESK := 28.9                               ## Mitte der Schalterreihe in z
const DESKS := 6
const BAR := 1.0                                 ## und der Theke im Café

var s: Station
var plan: Plan
var _panels: Array[Plan.Part] = []


static func build(on: Station) -> void:
	var i := Interior.new()
	i.s = on
	i.plan = on.plan
	i._partitions()
	i._wainscot()
	i._hall()
	i._waiting()
	i._ticket_office()
	i._lamps()


## Drehung, bei der die Vorderseite (+z des Teils) nach out zeigt
static func _face(out: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(out), Vector3.UP, out)


func _put(label: String, area: int, shape: StringName, size: Vector3, at: Vector3, out: Vector3, material: StringName, steps: Array, need: Array = []) -> Plan.Part:
	return s._put(label, area, shape, size, at + Vector3(0, Station.TOP, 0), material, steps, need, _face(out))


## Schrauben von vorn in die Fläche
func _pins(p: Plan.Part, at: Array, z: float) -> void:
	for q: Vector2 in at:
		p.screws.append(Plan._screw_at(Vector3(q.x, q.y, z), Vector3.BACK))


## Schnitt längs unter der Oberkante, von vorn
func _top_cut(p: Plan.Part, under := 0.05) -> void:
	var h := p.size * 0.5
	plan._long_cut(p, Vector3(-h.x + 0.06, h.y - under, h.z + 0.001), Vector3(h.x - 0.06, h.y - under, h.z + 0.001), Vector3.UP, Vector3.BACK)


func _partitions() -> void:
	for z: float in WALLS:
		var out := Vector3(0, 0, signf(17.0 - z))
		var tops := []                       # [a, b, Stein] der obersten Reihe
		var posts := []
		for side: Vector2 in [Vector2(IN_X.x, OPEN.x), Vector2(OPEN.y, IN_X.y)]:
			var below := []
			for r in COURSES:
				var here := []
				var joints: Array = [0.0, 1.0, 2.0, 3.0, 4.0] if r % 2 == 0 else [0.0, 0.5, 1.5, 2.5, 3.5, 4.0]
				for i in joints.size() - 1:
					var a: float = side.x + joints[i] * 1.2
					var b: float = side.x + joints[i + 1] * 1.2
					var need := below.filter(func(q: Array) -> bool: return q[0] < b - 0.05 and q[1] > a + 0.05).map(func(q: Array) -> Plan.Part: return q[2])
					var p := _put("Partition stone", HALL, &"stone", Vector3(b - a - 0.004, COURSE - 0.004, DEEP), Vector3((a + b) * 0.5, (r + 0.5) * COURSE, z), out, &"limestone", [[Plan.HAMMER, 16]], need)
					p.high = int(r >= 2)
					here.append([a, b, p])
				below = here
			tops.append_array(below)
			var x := side.y - 0.0 if side.x == IN_X.x else side.x
			var inward := 1.0 if side.x == IN_X.x else -1.0
			var post := _put("Arch post", HALL, &"archpost", Vector3(0.26, COURSES * COURSE, 0.46), Vector3(x + inward * 0.132, COURSES * COURSE * 0.5, z), out, &"walnut", [[Plan.SAW, 24], [Plan.SCREW, 16]], below.map(func(q: Array) -> Plan.Part: return q[2]))
			plan._cross_cut(post, Vector3.UP, 0.14)
			for f: float in [-1.0, 1.0]:
				plan._bracket(post, Vector3(0, -1.38, f * 0.23), Vector3(0, 0, f), Vector3.UP, 0.30, 2, 0.12)
			post.high = 1
			posts.append(post)
		for q: Vector2 in [Vector2(IN_X.x, OPEN.x - 0.6), Vector2(OPEN.x - 0.6, OPEN.y + 0.6), Vector2(OPEN.y + 0.6, IN_X.y)]:
			var need := tops.filter(func(t: Array) -> bool: return t[0] < q.y - 0.05 and t[1] > q.x + 0.05).map(func(t: Array) -> Plan.Part: return t[2])
			if q.x > IN_X.x and q.y < IN_X.y:
				need.append_array(posts)
			var c := _put("Cornice", HALL, &"cornice", Vector3(q.y - q.x - 0.004, 0.26, 0.52), Vector3((q.x + q.y) * 0.5, COURSES * COURSE + 0.13, z), out, &"walnut", [[Plan.SAW, 30], [Plan.SCREW, 16]], need)
			_top_cut(c)
			for e: float in [-1.0, 1.0]:
				plan._bracket(c, Vector3(e * (c.size.x * 0.5 - 0.35), -0.05, 0.23), Vector3.BACK, Vector3.RIGHT, 0.30, 2, 0.08)
			c.high = 1


const PANEL := Vector2(2.0, 0.06)                ## Höhe und Dicke der Täfelung

## Täfelung an den Außenwänden, zwischen den Fenstern und Toren
func _wainscot() -> void:
	for x: float in [IN_X.x, IN_X.y]:
		for q: Array in [[-1.4, 2.0, 3], [4.0, 8.0, 4], [10.0, 11.02, 1], [11.38, 13.9, 2], [20.1, 22.62, 2], [22.98, 24.0, 1], [26.0, 30.0, 4], [32.0, 35.4, 3]]:
			for i: int in q[2]:
				var w: float = (q[1] - q[0]) / q[2]
				_panel(Vector3(x, 0, q[0] + w * (i + 0.5)), Vector3(signf(-7.0 - x), 0, 0), w)
	for z: float in [IN_Z.x, IN_Z.y]:
		for q: Array in [[-13.33, -11.27, 2], [-9.13, -4.87, 4], [-2.73, -0.67, 2]]:
			for i: int in q[2]:
				var w: float = (q[1] - q[0]) / q[2]
				_panel(Vector3(q[0] + w * (i + 0.5), 0, z), Vector3(0, 0, signf(17.0 - z)), w)


func _panel(at: Vector3, out: Vector3, w: float) -> void:
	var area := WAITING if at.z < WALLS[0] else (HALL if at.z < WALLS[1] else TICKETS)
	var p := _put("Wall panel", area, &"wainscot", Vector3(w - 0.006, PANEL.x, PANEL.y), at + out * (PANEL.y * 0.5 + 0.002) + Vector3(0, PANEL.x * 0.5, 0), out, &"walnut", [[Plan.SAW, 16], [Plan.SCREW, 12]])
	_top_cut(p)
	var x := p.size.x * 0.5 - 0.055
	_pins(p, [Vector2(-x, 0.80), Vector2(x, 0.80), Vector2(-x, -0.75), Vector2(x, -0.75)], PANEL.y * 0.5)
	_panels.append(p)


## Täfelung hinter einem Möbelstück: Die kommt zuerst, sonst käme man nicht mehr heran.
func _behind(at: Vector3, half: float) -> Array:
	return _panels.filter(func(p: Plan.Part) -> bool:
		var d := Station.TO.affine_inverse() * p.xform.origin - at
		return maxf(absf(d.x), absf(d.z)) < half + p.size.x * 0.5 and minf(absf(d.x), absf(d.z)) < 0.6)


func _hall() -> void:
	var walls := plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Partition stone")
	for z: float in WALLS:
		var out := Vector3(0, 0, signf(17.0 - z))
		for x: float in [-11.0, -3.0]:           # Fahrpläne
			var on := walls.filter(func(p: Plan.Part) -> bool:
				var q := Station.TO.affine_inverse() * p.xform.origin
				return absf(q.z - z) < 0.1 and absf(q.x - x) < 1.7)
			var b := _put("Timetable board", HALL, &"timetable", Vector3(2.30, 1.50, 0.10), Vector3(x, 1.75, z) + out * (DEEP * 0.5 + 0.052), out, &"mahogany", [[Plan.SAW, 24], [Plan.SCREW, 16]], on)
			_top_cut(b)
			_pins(b, [Vector2(-1.09, 0.60), Vector2(1.09, 0.60), Vector2(-1.09, -0.60), Vector2(1.09, -0.60)], 0.05)
		for x: float in [-9.3, -4.7]:            # Sockel neben den Durchgängen, für Statuen und Vasen
			var p := _put("Pedestal", HALL, &"stone", Vector3(0.70, 0.95, 0.70), Vector3(x, 0.475, z) + out * (DEEP * 0.5 + 0.41), out, &"limestone", [[Plan.HAMMER, 24], [Plan.SAW, Station.STONE_CUT]], walls.filter(func(w: Plan.Part) -> bool:
				var q := Station.TO.affine_inverse() * w.xform.origin
				return absf(q.z - z) < 0.1 and absf(q.x - x) < 1.0))
			plan._chamfer(p, Vector3.BACK, Vector3.UP, Vector2(0.12, 0.12))
			p.trim = &"pedestal"
	# Die Uhr in der Mitte, mit einem Zifferblatt nach jeder Seite
	var c := Vector3(-7, 0, 17)
	var foot := []
	for f: float in [-1.0, 1.0]:
		foot.append(_put("Clock plinth", HALL, &"stone", Vector3(1.30, 0.50, 0.646), c + Vector3(0, 0.25, f * 0.325), Vector3(0, 0, f), &"limestone", [[Plan.HAMMER, 24]]))
		foot[-1].trim = &"plinth"
	var post := _put("Clock post", HALL, &"clockpost", Vector3(0.34, 1.90, 0.34), c + Vector3(0, 1.45, 0), Vector3.BACK, &"walnut", [[Plan.SAW, 24], [Plan.SCREW, 16]], foot)
	plan._cross_cut(post, Vector3.UP, 0.14)
	for f: float in [-1.0, 1.0]:
		plan._bracket(post, Vector3(0, -0.78, f * 0.17), Vector3(0, 0, f), Vector3.UP, 0.26, 2, 0.14)
	var head := _put("Clock case", HALL, &"clockcase", Vector3(0.96, 1.00, 0.96), c + Vector3(0, 2.90, 0), Vector3.BACK, &"walnut", [[Plan.SAW, 30], [Plan.SCREW, 16]], [post])
	plan._long_cut(head, Vector3(-0.40, 0.44, 0.481), Vector3(0.40, 0.44, 0.481), Vector3.UP, Vector3.BACK)
	_pins(head, [Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(-0.42, 0.36), Vector2(0.42, 0.36)], 0.48)
	head.high = 1
	for out: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var d := _put("Clock face", HALL, &"dial", Vector3(0.74, 0.74, 0.03), c + Vector3(0, 2.90, 0) + out * 0.496, out, &"plaster", [[Plan.HAMMER, 10]], [head])
		d.high = 1
		d.solid = false


func _waiting() -> void:
	for x: float in [-10.4, -3.6]:
		for z: float in [3.6, 7.0]:
			for f: float in [-1.0, 1.0]:         # Rücken an Rücken
				s._bench(Vector3(x, Station.TOP, z + f * 0.30), WAITING, [], Basis(Vector3.UP, 0.0 if f > 0.0 else PI))
				plan.parts[-1].trim = &"hallarms"
				plan.parts[-1].material = &"mahogany"
				plan.parts[-2].material = &"mahogany"
	for i in 3:
		_desk("Café counter", WAITING, Vector3(-8.4 + i * 1.4, 0, BAR), Vector3.BACK, 1.4)
	for x: float in [-8.05, -5.95]:
		_shelf("Café shelf", WAITING, Vector3(x, 0, IN_Z.x), Vector3.BACK)
	for x: float in [-11.7, -2.3]:
		var at := Vector3(x, 0, 9.4)
		var t := _put("Café table", WAITING, &"table", Vector3(1.10, 0.72, 0.70), at + Vector3(0, 0.36, 0), Vector3.BACK, &"mahogany", [[Plan.SAW, 12], [Plan.SCREW, 12]])
		_top_cut(t, 0.04)
		_pins(t, [Vector2(-0.50, 0.24), Vector2(0.50, 0.24), Vector2(-0.50, -0.24), Vector2(0.50, -0.24)], 0.35)
		_put("Table top", WAITING, &"slab", Vector3(1.20, 0.05, 0.80), at + Vector3(0, 0.746, 0), Vector3.BACK, &"stone", [[Plan.HAMMER, 12]], [t])
		for e: float in [-1.0, 1.0]:
			var stool := _put("Stool", WAITING, &"stool", Vector3(0.40, 0.45, 0.40), at + Vector3(e * 0.95, 0.225, 0), Vector3.BACK, &"mahogany", [[Plan.SAW, 8], [Plan.SCREW, 8]])
			_top_cut(stool, 0.03)
			_pins(stool, [Vector2(-0.165, 0.10), Vector2(0.165, 0.10), Vector2(-0.165, -0.15), Vector2(0.165, -0.15)], 0.20)


## Theke aus Unterbau und Steinplatte
func _desk(label: String, area: int, at: Vector3, out: Vector3, w: float) -> Plan.Part:
	var d := _put(label, area, &"bar" if area == WAITING else &"counter", Vector3(w - 0.006, 1.00, 0.60), at + Vector3(0, 0.50, 0), out, &"mahogany", [[Plan.SAW, 24], [Plan.SCREW, 20]])
	_top_cut(d)
	var x := w * 0.5 - 0.055
	_pins(d, [Vector2(-x, 0.80 - 0.5), Vector2(x, 0.80 - 0.5), Vector2(-x, -0.36), Vector2(x, -0.36)], 0.30)
	return _put("Counter top", area, &"slab", Vector3(w - 0.004, 0.06, 0.74), at + Vector3(0, 1.031, 0), out, &"stone", [[Plan.HAMMER, 18]], [d])


func _shelf(label: String, area: int, wall: Vector3, out: Vector3) -> void:
	var p := _put(label, area, {"Café shelf": &"cafeshelf", "Ticket shelf": &"ticketshelf"}.get(label, &"luggage"), Vector3(1.90, 1.96, 0.40), wall + out * (PANEL.y + 0.206) + Vector3(0, 0.98, 0), out, &"mahogany", [[Plan.SAW, 24], [Plan.SCREW, 20]], _behind(wall, 0.9))
	_top_cut(p, 0.03)
	_pins(p, [Vector2(-0.92, 0.78), Vector2(0.92, 0.78), Vector2(-0.92, -0.78), Vector2(0.92, -0.78)], 0.20)


func _ticket_office() -> void:
	const W := 1.5
	for i in DESKS:
		var at := Vector3(-13.3 + W * (i + 0.5), 0, DESK)
		var top := _desk("Ticket counter", TICKETS, at, Vector3.FORWARD, W)
		if i in [0, DESKS - 1]:                  # der äußere Tresen steht nah an der Täfelung
			for p: Plan.Part in _behind(Vector3(IN_X.x, 0, DESK), 0.4) if i == 0 else []:
				plan.parts[top.need[0]].need.append(p.id)
		var f := _put("Ticket window", TICKETS, &"wicket", Vector3(W - 0.01, 1.15, 0.12), at + Vector3(0, 1.062 + 0.575, 0), Vector3.FORWARD, &"walnut", [[Plan.SAW, 24], [Plan.SCREW, 16]], [top])
		_top_cut(f, 0.045)
		_pins(f, [Vector2(-0.70, 0.40), Vector2(0.70, 0.40), Vector2(-0.70, -0.50), Vector2(0.70, -0.50)], 0.06)
		var hole := wicket(f.size)
		var g := _put("Ticket glass", TICKETS, &"pane", Vector3(hole.size.x - 0.04, hole.size.y - 0.04, 0.02), at + Vector3(0, 1.062 + 0.575 + hole.get_center().y, 0), Vector3.FORWARD, &"glass", [[Plan.PLACE, 1], [Plan.SCREW, 12]], [f])
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				g.screws.append(Plan._screw_at(Vector3(x * (hole.size.x * 0.5 - 0.025), y * (hole.size.y * 0.5 - 0.12), Shapes.LIP_Z), Vector3.BACK))
	for x: float in [-8.05, -5.95]:
		_shelf("Ticket shelf", TICKETS, Vector3(x, 0, IN_Z.y), Vector3.FORWARD)
	for z: float in [26.96, 28.96]:
		_shelf("Luggage rack", TICKETS, Vector3(IN_X.y, 0, z), Vector3.LEFT)


const LAMPS := 2.35                 ## Mitte aller Wandlampen über dem Boden: auf dem Stein über der Täfelung, vom Boden aus erreichbar

## Lampen im Stein: neben den Durchgängen, zwischen den Fenstern und über den Regalen, alle gleich hoch
func _lamps() -> void:
	var walls := plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Partition stone")
	for post: Plan.Part in plan.parts.filter(func(q: Plan.Part) -> bool: return q.label == "Arch post"):
		var o := Station.TO.affine_inverse() * post.xform.origin
		var x := OPEN.x - 0.17 if o.x < -7.0 else OPEN.y + 0.17
		var on := walls.filter(func(p: Plan.Part) -> bool:
			var q := Station.TO.affine_inverse() * p.xform.origin
			return absf(q.z - o.z) < 0.1 and absf(q.x - x) < p.size.x * 0.5 and absf(q.y - Station.TOP - LAMPS) < COURSE)
		for f: float in [-1.0, 1.0]:
			_lamp(Vector3(x, LAMPS, o.z + f * DEEP * 0.5), Vector3(0, 0, f), HALL if signf(17.0 - o.z) == f else (WAITING if o.z < 17.0 else TICKETS), on)
	for x: float in [IN_X.x, IN_X.y]:
		for z: float in [0.3, 6.5, 33.7]:
			_lamp(Vector3(x, LAMPS, z), Vector3(signf(-7.0 - x), 0, 0), WAITING if z < 17.0 else TICKETS, _behind(Vector3(x, 0, z), 0.0))
	for z: float in [IN_Z.x, IN_Z.y]:
		_lamp(Vector3(-7, LAMPS, z), Vector3(0, 0, signf(17.0 - z)), WAITING if z < 17.0 else TICKETS, _behind(Vector3(-7, 0, z), 0.0))


func _lamp(at: Vector3, out: Vector3, area: int, need: Array) -> void:
	var p := _put("Wall lamp", area, &"lamp", Vector3(0.15, 0.46, 0.05), at + out * 0.026, out, &"walnut", [[Plan.SAW, 6], [Plan.SCREW, 6]], need)
	plan._cross_cut(p, Vector3.UP, 0.07)
	_pins(p, [Vector2(0, 0.17), Vector2(0, -0.17)], 0.025)
	p.solid = false
	p.high = int(at.y > 2.0)


# --- Modelle, der Rest steht in fittings.gd ---

## Öffnung im Schalterfenster für das Glas. Darunter bleibt ein Schlitz zum Durchreichen.
static func wicket(size: Vector3) -> Rect2:
	var h := size * 0.5
	return Rect2(-h.x + 0.09, -h.y + 0.26, size.x - 0.18, size.y - 0.35)


## Das Licht einer fertigen Lampe: eine leuchtende Glaskugel und ein Lichtkreis ohne Schatten
static func glow(size: Vector3) -> Node3D:
	var root := MeshInstance3D.new()
	var kit := MeshKit.new()
	kit.lathe(Vector3(0, 0, 0.16), [Vector2(0.040, 0.02), Vector2(0.066, 0.06), Vector2(0.075, 0.11), Vector2(0.066, 0.16), Vector2(0.050, 0.195)], 16)
	root.mesh = kit.mesh()
	root.material_override = Mats.glowing(Color(1.0, 0.78, 0.48), 2.2)
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.12, size.z + 0.25)
	l.light_color = Color(1.0, 0.76, 0.48)
	l.light_energy = 1.8
	l.omni_range = 5.2           # weiter oder mit Schein im Nebel kosten die Lampen zusammen eine Millisekunde mehr
	l.light_volumetric_fog_energy = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 10.0
	root.add_child(l)
	return root


# --- Robos ---

## Wo ein Robo steht, wenn er hier arbeitet
static func spot(site: Site, p: Plan.Part, high: int) -> Vector3:
	var inv := Station.TO.affine_inverse()
	var o := inv * p.xform.origin
	var out := inv.basis * p.xform.basis.z
	if high == 1:                # hält sich vor dem Teil an der Wand fest
		return Station.TO * (o + out * (p.size.z * 0.5 + 0.34) + Vector3(0, -0.45, 0))
	var at := o + out * (p.size.z * 0.5 + 0.55)
	if p.shape == &"pane":
		at = o + out * 0.95
	at.y = 0.0
	at = Station.TO * at
	at.y = Station.deck(site, at)
	return at


static func contains(q: Vector3) -> bool:
	return q.y < 4.4 and q.x > IN_X.x and q.x < IN_X.y and q.z > IN_Z.x and q.z < IN_Z.y


const CELL := 0.20                               ## Raster, auf dem die Robos ihren Weg suchen
const ROOM_FOR := 0.24                           ## so weit bleibt die Mitte eines Robos von allem weg, was schon steht
static var _grid: AStarGrid2D
static var _grid_of := 0


## Weg innerhalb des Gebäudes, um alles herum, was schon steht. Beide Enden gehören dazu.
static func way(site: Site, a: Vector3, b: Vector3) -> Array:
	_prepare(site)
	var from := _free(a)
	var to := _free(b)
	var ids := _grid.get_id_path(from, to)
	if ids.is_empty():
		return [a, b]
	var out := [a]
	var at := 0
	if from != _cell(a):                 # steht noch in etwas drin, erst einmal heraus
		out.append(_middle(from))
	while at < ids.size() - 1:           # so weit geradeaus, wie nichts im Weg ist
		var next := at + 1
		while next < ids.size() - 1 and _clear(_middle(ids[at]), _middle(ids[next + 1])):
			next += 1
		at = next
		if at < ids.size() - 1:
			out.append(_middle(ids[at]))
	if to != _cell(b):
		out.append(_middle(to))
	out.append(b)
	return out


static func _prepare(site: Site) -> void:
	var now := site.get_instance_id()
	var there: Array[Plan.Part] = []
	for p in site.plan.parts:
		if p.stage == STAGE and p.solid and site.is_done(p.id):
			there.append(p)
			now = hash([now, p.id])
	if _grid and now == _grid_of:
		return
	_grid_of = now
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, int((IN_X.y - IN_X.x) / CELL), int((IN_Z.y - IN_Z.x) / CELL))
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for p in there:
		var box: AABB = (Station.TO.affine_inverse() * p.xform) * AABB(p.size * -0.5, p.size)
		if box.position.y > 1.6 or box.end.y < 0.2:
			continue
		var low := Vector2(box.position.x - IN_X.x, box.position.z - IN_Z.x) - Vector2.ONE * ROOM_FOR
		var far := low + Vector2(box.size.x, box.size.z) + Vector2.ONE * ROOM_FOR * 2.0
		var u := Vector2i((low / CELL - Vector2.ONE * 0.5).ceil())           # alle Zellen, deren Mitte zu nah liegt
		var v := Vector2i((far / CELL - Vector2.ONE * 0.5).floor())
		_grid.fill_solid_region(Rect2i(u, v - u + Vector2i.ONE).intersection(_grid.region))


static func _cell(q: Vector3) -> Vector2i:
	return Vector2i(((Vector2(q.x - IN_X.x, q.z - IN_Z.x)) / CELL).floor()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


static func _middle(c: Vector2i) -> Vector3:
	return Vector3(IN_X.x + (c.x + 0.5) * CELL, 0, IN_Z.x + (c.y + 0.5) * CELL)


## Nächste freie Zelle
static func _free(q: Vector3) -> Vector2i:
	var c := _cell(q)
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, 12):
		var best := c
		var near := INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				if _grid.region.has_point(n) and not _grid.is_point_solid(n):
					var d := _middle(n).distance_squared_to(q * Vector3(1, 0, 1))
					if d < near:
						near = d
						best = n
		if near < INF:
			return best
	return c


static func _clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / (CELL * 0.25))
	for i in range(1, n):
		if _grid.is_point_solid(_cell(a.lerp(b, float(i) / n))):
			return false
	return true
