class_name Station
extends RefCounted
## Der Hauptbahnhof als Bauplan. Sieben Abschnitte: Gleis 1 mit der Draisine, Bahnsteig 1 und 2, das Empfangsgebäude, Gleis 2 bis 4, Bahnsteig 3, das Stahldach und der Innenausbau (Interior).
## Die Teile stehen in der Reihenfolge, in der sie dazukamen: Bahnsteig 1, Gleis 1, Bahnsteig 2, Gebäude, Innenausbau, Laternen, Bahnsteig 3, Gleis 2 bis 4, Stahldach. Gebaut wird nach stage, so passen alte Spielstände.
## Maße wie im Levelplan: x läuft an den Gleisen entlang, z quer dazu vom Lager weg, y nach oben.
## put() dreht das in die Welt, dort liegt das Lager am Kopf von Bahnsteig 1.

const TO := Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), Vector3(14, 0, 10))
const FROM := 8.0                    ## Anfang und Länge der Bahnsteige
const LONG := 60.0
const HIGH := 0.55                   ## Oberkante der Kantensteine
const TOP := 0.53                    ## und der Bodenplatten
const PLATFORMS: Array[float] = [0.0, 14.0, 28.0]      ## vordere Kante, jeder ist WIDE breit
const WIDE := 6.0
const EDGES := 80                    ## so viele Kantensteine kommen je Bahnsteig vor den Bodenplatten
const SECOND := 352                  ## erster Kantenstein von Bahnsteig 2
const TRACKS: Array[float] = [8.0, 12.0, 22.0, 26.0]      ## Mitte der Gleise, der Reihe nach
const SERVED: Array[int] = [0, 1, 1, 2]                   ## Bahnsteig daran
const STEEL := 5                     ## Stahl auf dem Dach des Empfangsgebäudes, dafür steht das Gerüst noch einmal
const ROOFED := 3                    ## ab diesem Abschnitt steht das Empfangsgebäude, und Züge kommen
const GAP := Vector2(11.0, 17.0)     ## hier fehlt das Geländer, davor liegen die Stufen
const RAIL := 2.6                    ## Länge eines Gleisstücks, so lang wie ein Stahlträger aus dem Regal
const SLEEPERS := 69
const TRACK_PARTS := 20 + SLEEPERS + SLEEPERS / 3
## Arbeit je Bauwerk, mit WAGES zusammen aus der Zeitrechnung im Levelplan. Das Gleis geht leicht von der Hand, denn erst wenn es
## ganz liegt, fährt die Draisine. Was dort gespart ist, steckt in Bahnsteig 1, zu dem sie das Material bringt.
const EFFORT := {"track": 0.16, "platform 1": 0.675, "platform 2": 0.80, "building": 1.15, "interior": 2.0, "tracks": 0.9, "platform 3": 1.3}
const EFFORT_7 := {"track": 0.45, "platform 1": 0.55}      ## bis Bauplan-Version 7, für alte Spielstände
const WAGES: Array[float] = [0.35, 0.25, 0.26, 0.22, 0.22, 0.22, 0.22]
const STONE_CUT := 40.0             ## Stein wird nur für Schrägen gesägt. Das dauert lange, dafür gibt es das Diamantblatt

const CAR_FROM := 10.2               ## Mitte der Draisine am Anfang des Gleises
const CAR_END := 2.2                 ## so weit vor dem Ende des letzten Gleisstücks hält sie
const CAR_DECK := 0.94
const CAR_SPEED := 8.0

var plan: Plan
var _stage := 0
var _effort := 1.0
var _before := 1.0                  ## Arbeit bis Version 7 im Verhältnis zu heute
var _bays := 0                       ## erste Nummer der Bereiche dieses Abschnitts
var _tops: Array = []
var _canopies: Array[Dictionary] = []  ## Bahnsteigdächer, die später Stahl bekommen


static func fill(p: Plan) -> void:
	var s := Station.new()
	s.plan = p
	p.title = "station"
	p.stages = ["Track 1", "Platforms 1 & 2", "Station building", "Tracks 2, 3 & 4", "Platform 3", "Steel roof", "Station interior"]
	p.areas = ["Track 1", "Platform 1", "Railing, roofs & benches", "Platform 2", "Roofs & benches", "Floors", "Walls & windows", "Roof", "Tracks 2, 3 & 4", "Platform 3", "Main hall", "Waiting room & café", "Ticket office", "Steel roof"]
	p.levels = [{"name": "Station", "from": -1.0, "to": EAVE}, {"name": "Roof", "from": EAVE, "to": 30.0}]
	p.wages = WAGES
	p.center = TO * Vector3(38, 0, 10)
	p.tracks = TRACKS
	p.pads = [_area(-17.2, -5.0, 8.6, 38.0), _area(8.0, -1.2, 69.0, 6.2), _area(8.0, 13.8, 69.0, 20.2), _area(8.0, 27.8, 69.0, 34.2)]
	p.gravel = [_area(8.0, 6.2, 69.0, 13.8), _area(8.0, 20.2, 69.0, 27.8), _area(69.0, 3.6, 69.0 + FAR + 30.0, 30.4)]
	p.middle = Vector2(-14, 1)
	p.radius = 64.0
	p.spot = Vector4(-13, -7, 43, 19)
	s._stage = 1
	s._effort = EFFORT["platform 1"]
	s._before = EFFORT_7["platform 1"] / s._effort
	s._platform(0, 1)
	s._railing()
	for x: float in [14.0, 44.0]:
		s._canopy(x, 2.2, 3, 2, 1.0)
	s._benches(1.3, [20.0, 32.0, 38.0, 58.0], 2)
	s._stage = 0
	s._effort = EFFORT.track
	s._before = EFFORT_7.track / s._effort
	s._track(0, 0)
	s._stage = 1
	s._effort = EFFORT["platform 2"]
	s._before = 1.0
	s._platform(1, 3)
	for x: float in [14.0, 42.0]:
		s._canopy(x, 17.0, 4, 4, -1.0)
	s._benches(17.0, [34.0, 38.0, 63.0], 4)
	s._stage = 2
	s._effort = EFFORT.building
	s._ground_floor(5)
	s._building()
	s._stage = Interior.STAGE
	s._effort = EFFORT.interior
	Interior.build(s)
	s._stage = 2
	s._effort = EFFORT.building
	s._piers()
	s._stage = 1
	s._effort = EFFORT["platform 2"]
	s._lanterns()
	s._stage = 4
	s._effort = EFFORT["platform 3"]
	s._platform(2, 9)
	for x: float in [14.0, 42.0]:
		s._canopy(x, 31.0, 4, 9, -1.0)
	s._benches(31.0, [34.0, 38.0, 63.0], 9)
	s._stage = 3
	s._effort = EFFORT.tracks
	for nr: int in [1, 2, 3]:
		s._track(nr, 8)
	s._stage = STEEL
	s._effort = 1.0
	s._steel_roof(13)
	s._steel_canopies(13)


func _put(label: String, area: int, shape: StringName, size: Vector3, at: Vector3, material: StringName, steps: Array, need: Array = [], turn := Basis()) -> Plan.Part:
	var work := steps.map(func(s: Array) -> Array: return [s[0], s[1] * _effort if s[0] != Plan.PLACE else s[1]])
	var p := plan._add(label, _stage, shape, size, TO * at, material, work, need, TO.basis * turn)
	p.area = area
	if _before != 1.0:
		for s: Array in work:
			p.last += s[1] * _before if s[0] != Plan.PLACE else s[1]
	p.high = 0
	p.late = _stage > 0
	p.shy = _stage in [2, STEEL, Interior.STAGE] or shape != &"stone" and shape != &"paving"
	p.since = {2: 5, 3: 10, 4: 10, STEEL: 11, Interior.STAGE: 7}.get(_stage, 1)
	return p


## Straßenlaternen neben Bahnsteig 1 und an den Ecken des Vorplatzes: ein Stahlpfahl zum Einschlagen, obendrauf der Leuchtkopf, ringsum angeschweißt.
## Es sind acht, mehr Löcher kennt der Boden nicht.
const LANTERNS: Array[Vector2] = [Vector2(21, -0.45), Vector2(35, -0.45), Vector2(49, -0.45), Vector2(63, -0.45), Vector2(7.4, -0.55), Vector2(7.4, 36.55), Vector2(-16.95, 13.8), Vector2(-16.95, 20.2)]
const LANTERN := Vector3(0.36, 0.80, 0.36)

func _lanterns() -> void:
	var first := plan.parts.size()
	for q in LANTERNS:
		var post := plan.post("Lamp post", _stage, TO * Vector3(q.x, 0, q.y))
		post.area = 2
		var head := _put("Lantern", 2, &"lantern", LANTERN, Vector3(q.x, Plan.POST + LANTERN.y * 0.5, q.y), &"iron", [[Plan.WELD, 10]], [post])
		head.high = 1
		head.past = 16.0 * _effort
		for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:      # die Unterkante der Hülse auf dem Pfahl
			var side := n.cross(Vector3.UP) * 0.085
			var mid := n * 0.090 + Vector3(0, -0.394, 0)
			head.seams.append({"a": mid - side, "b": mid + side, "n": n})
	for i in range(first, plan.parts.size()):
		plan.parts[i].since = 9
		plan.parts[i].late = true
		plan.parts[i].shy = true


## Kantensteine an beiden Seiten, dazwischen drei Reihen Bodenplatten. deck() verlässt sich auf diese Reihenfolge.
func _platform(nr: int, area: int) -> void:
	var z: float = PLATFORMS[nr]
	var edges: Array[Plan.Part] = []
	_tops = []
	for k in EDGES / 2:
		for side: float in [0.3, WIDE - 0.3]:
			var x := FROM + 0.75 + k * 1.5
			edges.append(_put("Edge stone", area, &"stone", Vector3(1.48, HIGH, 0.60), Vector3(x, HIGH * 0.5, z + side), &"stone", [[Plan.HAMMER, 14]]))
	for k in 30:
		var row: Array[Plan.Part] = []
		for r: int in [0, 2, 1]:       # die mittlere zuletzt, wenn beide Nachbarn liegen
			var x := FROM + 1.0 + k * 2.0
			var need := []
			if r != 1:
				need = edges.filter(func(e: Plan.Part) -> bool: return e.id % 2 == (edges[0].id + r / 2) % 2 and absf((TO.affine_inverse() * e.xform.origin).x - x) < 1.6)
			var p := _put("Paving slab", area, &"paving", Vector3(1.985, TOP, 1.585), Vector3(x, TOP * 0.5, z + 1.4 + r * 1.6), &"stone", [[Plan.HAMMER, 16]], need)
			if k % 3 == 0:
				p.prior = 24.0 * _effort * _before
			row.append(p)
		row[2].need = PackedInt32Array([row[0].id, row[1].id])
		_tops.append(row)


## Bodenplatten, auf denen ein Teil an dieser Stelle steht
func _under(at: Vector3, half: float) -> Array:
	var out := []
	for row: Array in _tops:
		for p: Plan.Part in row:
			var q := TO.affine_inverse() * p.xform.origin
			if absf(q.x - at.x) < 1.0 + half and absf(q.z - at.z) < 0.85:
				out.append(p)
	return out


func _railing() -> void:
	for k in 4:
		_put("Step", 1, &"stone", Vector3(1.48, 0.28, 0.55), Vector3(GAP.x + 0.75 + k * 1.5, 0.14, -0.29), &"stone", [[Plan.HAMMER, 12]])
	for k in 20:
		var x := FROM + 1.5 + k * 3.0
		if x > GAP.x and x < GAP.y:
			continue
		var on := plan.parts.filter(func(e: Plan.Part) -> bool:
			var q := TO.affine_inverse() * e.xform.origin
			return e.label == "Edge stone" and q.z < 1.0 and absf(q.x - x) < 2.0)
		var p := _put("Railing", 2, &"railing", Vector3(2.72, 1.0, 0.10), Vector3(x, HIGH + 0.5, 0.14), &"oak", [[Plan.SAW, 8], [Plan.SAW, 8], [Plan.SCREW, 16]], on)
		p.prior = 30.0 * _effort * _before
		plan._cross_cut(p, Vector3.RIGHT, 0.13)          # erst der Rahmen, seine Holme stehen am Ende über
		plan._brace_cut(p, 1, Shapes.brace_ends())       # dann die Kreuze darin
		for e: float in [-1.28, 0.0, 1.28]:
			plan._bracket(p, Vector3(e, -0.38, 0.05), Vector3.BACK, Vector3.UP, 0.18, 2, 0.07)


const TILT := 0.17                   ## Neigung der Bahnsteigdächer, zu Gleis 1 hin steigen sie an

## Schräges Holzdach auf einer Reihe Pfosten. bays: Felder von 4 m, up: zu dieser Seite in z steigt es an
func _canopy(from: float, z: float, bays: int, area: int, up: float) -> void:
	var beams: Array[Plan.Part] = []
	_canopies.append({"from": from, "z": z, "bays": bays, "up": up, "beams": beams})
	var turn := Basis(Vector3.UP, 0.0 if up > 0.0 else PI)
	var lean := turn * Basis(Vector3.RIGHT, -TILT)
	for i in bays + 1:
		var at := Vector3(from + i * 4.0, 0, z)
		var post := _put("Roof post", area, &"prop", Vector3(0.22, 2.90, 0.22), at + Vector3(0, TOP + 1.45, 0), &"oak", [[Plan.SAW, 12], [Plan.SCREW, 12]], _under(at, 0.2), turn)
		plan._cross_cut(post, Vector3.UP, 0.16)
		for s: float in [-1.0, 1.0]:
			plan._bracket(post, Vector3(s * 0.11, -1.30, 0), Vector3(s, 0, 0), Vector3.UP, 0.24, 2, 0.12)
		var beam := _put("Roof beam", area, &"beam", Vector3(0.18, 0.22, 4.40), at + Vector3(0, TOP + 3.01, 0), &"oak", [[Plan.SAW, 20], [Plan.SCREW, 12]], [post], lean)
		plan._cross_cut(beam, Vector3.BACK if i % 2 else Vector3.FORWARD, 0.20)
		for s: float in [-1.0, 1.0]:
			plan._bracket(beam, Vector3(s * 0.09, -0.04, 0), Vector3(s, 0, 0), Vector3.BACK, 0.34, 2, 0.10)
		beam.high = 1
		beams.append(beam)
	for i in bays:
		for k in 4:
			var b := _put("Roof board", area, &"planks", Vector3(3.86, 0.06, 1.10), Vector3(from + 2.0 + i * 4.0, TOP + 3.01, z) + lean * Vector3(0, 0.14, -1.665 + k * 1.11), &"oak", [[Plan.SAW, 12], [Plan.SCREW, 12]], [beams[i], beams[i + 1]], lean)
			b.trim = [&"skin_low", &"", &"", &"skin_high"][k]
			plan._long_cut(b, Vector3(-1.45, -0.031, 0.46), Vector3(1.45, -0.031, 0.46), Vector3.BACK, Vector3.DOWN)      # von unten, die Enden liegen auf den Balken
			for e: float in [-1.0, 1.0]:
				plan._bracket(b, Vector3(e * 1.76, -0.03, 0), Vector3.DOWN, Vector3.BACK, 0.60, 2, 0.08)
			b.high = 2


func _benches(z: float, xs: Array, area: int) -> void:
	for x: float in xs:
		_bench(Vector3(x, TOP, z), area, _under(Vector3(x, TOP, z), 0.9))


func _bench(at: Vector3, area: int, on: Array, turn := Basis()) -> void:
	var frame := _put("Bench frame", area, &"benchframe", Vector3(1.80, 0.42, 0.45), at + Vector3(0, 0.21, 0), &"oak", [[Plan.SAW, 10], [Plan.SCREW, 12]], on, turn)
	plan._long_cut(frame, Vector3(-0.80, 0.211, 0.18), Vector3(0.80, 0.211, 0.18), Vector3.BACK)
	for e: float in [-0.70, 0.70]:
		plan._bracket(frame, Vector3(e, -0.10, 0.225), Vector3.BACK, Vector3.UP, 0.16, 2, 0.06)
	var seat := _put("Bench seat", area, &"benchseat", Vector3(2.0, 0.55, 0.52), at + Vector3(0, 0.42 + 0.275, 0), &"oak", [[Plan.SAW, 2], [Plan.SAW, 2], [Plan.SAW, 2], [Plan.SAW, 2], [Plan.SAW, 1], [Plan.SAW, 1], [Plan.SCREW, 12]], [frame], turn)
	for i in 6:                  # je Latte ein kurzer Schnitt, abwechselnd hin und zurück
		var s: Array = Shapes.slat(i)
		var far := Vector3(0.90 if i % 2 else -0.90, 0, 0)
		var line: Vector3 = s[0] + s[1] * Vector3(0, s[2].y * 0.5 + 0.001, s[2].z * 0.3)
		plan._slat_cut(seat, i, line + far, line - far, s[1] * Vector3.BACK, s[1] * Vector3.UP)
	for e: float in [-0.70, 0.0, 0.70]:
		for w: float in [Shapes.slat(0)[0].z, Shapes.slat(2)[0].z]:
			seat.screws.append(Plan._screw_at(Vector3(e, -0.225, w), Vector3.UP))


## Schotter, Schwellen und Gleisstücke. Ein Stück trägt man als Stahlträger heran, es liegt dann auf drei Schwellen.
func _track(nr: int, area: int) -> void:
	var beds: Array[Plan.Part] = []
	for k in 20:
		beds.append(_put("Ballast bed", area, &"gravel", Vector3(2.98, 0.20, 3.20), Vector3(FROM + 1.5 + k * 3.0, 0.10, TRACKS[nr]), &"gravel", [[Plan.HAMMER, 18]]))
		beds[-1].shy = false
	var sleepers: Array[Plan.Part] = []
	for k in SLEEPERS:
		var x := FROM + (k + 0.5) * RAIL / 3.0
		var s := _put("Sleeper", area, &"beam", Vector3(0.28, 0.18, 2.50), Vector3(x, 0.27, TRACKS[nr]), &"oak", [[Plan.SAW, 8], [Plan.SCREW, 8]], beds.filter(func(b: Plan.Part) -> bool: return absf((TO.affine_inverse() * b.xform.origin).x - x) < 1.64))
		plan._cross_cut(s, Vector3.BACK if k % 2 else Vector3.FORWARD, 0.20)
		for e: float in [-0.72, 0.72]:
			plan._bracket(s, Vector3(0, 0.09, e), Vector3.UP, Vector3.BACK, 0.36, 2, 0.16)
		sleepers.append(s)
	for k in SLEEPERS / 3:
		var r := _put("Track section", area, &"rails", Vector3(RAIL - 0.006, 0.16, 1.54), Vector3(FROM + (k + 0.5) * RAIL, 0.45, TRACKS[nr]), &"steel", [[Plan.PLACE, 1], [Plan.SCREW, 16]], sleepers.slice(k * 3, k * 3 + 3))
		for x: float in [-RAIL / 3.0, RAIL / 3.0]:
			for e: float in [-1.0, 1.0]:
				plan._bracket(r, Vector3(x, -0.07, e * 0.60), Vector3.UP, Vector3.BACK, 0.12, 2, 0.14)


## Rechteck im Levelplan als kleinste und größte Ecke in der Welt
static func _area(x0: float, z0: float, x1: float, z1: float) -> Vector4:
	return Vector4(TO.origin.x - x1, TO.origin.z - z1, TO.origin.x - x0, TO.origin.z - z0)


const FAR := 240.0                   ## so weit laufen die fertigen Gleise hinter den Bahnsteigen weiter


# --- Empfangsgebäude ---

const HOUSE_X := Vector2(-14.0, 0.0)            ## Außenmaße des Empfangsgebäudes
const HOUSE_Z := Vector2(-2.0, 36.0)
const THICK := 0.60
const ROW := 0.90                    ## Höhe einer Steinreihe
const ROWS := 10
const EAVE := ROW * ROWS             ## Mauerkrone
const PITCH := 0.50                  ## Dachneigung
const RAFTERS := 17                  ## Sparrenpaare: die äußeren liegen auf den Giebeln, jedes andere genau über einem Deckenbalken
const BAY := 37.76 / (RAFTERS - 1)
const DECKS: Array[float] = [3.0, 6.1, 9.2]      ## Ebenen des Gerüsts
const LIFT := Vector3(1.96, 0, -2.85)            ## Aufzug an der vorderen Ecke, fährt zu allen drei Ebenen


## Hallenboden, Schwellen und der Querbahnsteig vor der Tür. deck() verlässt sich auf die Reihenfolge.
func _ground_floor(area: int) -> void:
	for k in 12:
		for i in 4:
			_put("Floor slab", area, &"tiles", Vector3(3.185, TOP, 3.05), Vector3(-11.8 + i * 3.2, TOP * 0.5, 0.133 + k * 3.067), &"stone", [[Plan.HAMMER, 24]])
	for x: float in [-0.3, -13.7]:
		_put("Threshold", area, &"stone", Vector3(0.58, TOP, 5.96), Vector3(x, TOP * 0.5, 17), &"stone", [[Plan.HAMMER, 20]])
	for k in 17:
		for i in 2:
			_put("Forecourt slab", area, &"paving", Vector3(3.985, TOP, COURT - 0.015), Vector3(2.0 + i * 4.0, TOP * 0.5, (k + 0.5) * COURT), &"stone", [[Plan.HAMMER, 20]])
	for q: Array in _stairs():
		var p := plan.parts[_court(plan, q[0])]
		var from := TO.basis * (Vector3(q[1].position.x, 0, q[1].position.y))
		var to := TO.basis * (Vector3(q[1].end.x, 0, q[1].end.y))
		var low := (p.xform.basis.inverse() * (TO.origin + from - p.xform.origin)) * Vector3(1, 0, 1)
		var high := (p.xform.basis.inverse() * (TO.origin + to - p.xform.origin)) * Vector3(1, 0, 1)
		p.steps_at.append(AABB(low.min(high) + Vector3(0, -TOP * 0.5, 0), (high - low).abs() + Vector3(0, TOP * 0.5, 0)))


const COURT := 36.0 / 17.0           ## Tiefe einer Platte im Vorplatz, er reicht bis zum hinteren Ende des Gebäudes
const TREAD := 0.45                  ## Tiefe der Stufen am Rand

## Stufen auf halber Höhe, wo Vorplatz und Hinterausgang an tieferen Boden grenzen: [Platte als Reihe und Spalte, Fläche in x und z].
## Die Platte -1 ist die hintere Schwelle. Zu den Bahnsteigen geht es eben weiter, vor Gleis 1 liegt der Schotter hoch genug.
static func _stairs() -> Array:
	var out := [[Vector2i(-1, 0), Rect2(HOUSE_X.x - TREAD, 14.02, TREAD + 0.02, 5.96)]]
	for i in 2:
		out.append([Vector2i(0, i), Rect2(i * 4.0, -TREAD, 4.0, TREAD)])
		out.append([Vector2i(16, i), Rect2(i * 4.0, 36.0, 4.0, TREAD)])
	for free: Vector2 in [Vector2(9.75, 13.95), Vector2(20.05, 36.0)]:
		for k in 17:
			var a := maxf(free.x, k * COURT)
			var b := minf(free.y, (k + 1) * COURT)
			if b - a > 0.05:
				out.append([Vector2i(k, 1), Rect2(8.0, a, TREAD, b - a)])
	return out


static func _court(plan: Plan, at: Vector2i) -> int:
	return plan.first("Threshold", 2) + 1 if at.x < 0 else plan.first("Forecourt slab", 2) + at.x * 2 + at.y


func _building() -> void:
	var tops := []                   # [Achse, Lage, a, b, Teil] der obersten Reihe
	for x: float in [HOUSE_X.y - THICK * 0.5, HOUSE_X.x + THICK * 0.5]:
		var out := Vector3.RIGHT if x > -7.0 else Vector3.LEFT
		tops.append_array(_masonry(Vector3(x, 0, HOUSE_Z.x), Vector3.BACK, out, 2.0, 19, [2, 5, 13, 16], true))
	for z: float in [HOUSE_Z.x + THICK * 0.5, HOUSE_Z.y - THICK * 0.5]:
		var out := Vector3.FORWARD if z < 17.0 else Vector3.BACK
		tops.append_array(_masonry(Vector3(HOUSE_X.x + THICK, 0, z), Vector3.RIGHT, out, 12.8 / 6.0, 6, [1, 4], false))
	_roof(tops)


## Eine Mauer im Verband, count Steine zu je unit lang. holes: Steine, an deren Stelle ein Fenster kommt.
func _masonry(from: Vector3, dir: Vector3, out: Vector3, unit: float, count: int, holes: Array, long: bool) -> Array:
	var below := []
	for r in ROWS:
		var here := []
		var runs := []               # zusammenhängende Stücke zwischen den Öffnungen, in Steinen
		var a := 0
		for k in count + 1:
			if k == count or k in holes and r in [1, 2, 3, 4, 5] or long and k in [8, 9, 10] and r < 6:
				if k > a:
					runs.append(Vector2i(a, k))
				a = k + 1
		if r == 6:
			below.append_array(_openings(from, dir, out, unit, holes, long, below))
		for q: Vector2i in runs:
			var joints := [float(q.x)]
			for k in range(q.x + 1, q.y):
				joints.append(k - 0.5 * (r % 2))
			if r % 2 == 1:
				joints.append(q.y - 0.5)
			joints.append(float(q.y))
			for i in joints.size() - 1:
				var ta: float = joints[i] * unit
				var tb: float = joints[i + 1] * unit
				# Steine unter und über den Fenstern bekommen außen eine Schräge, alle anderen werden nur gesetzt.
				var slant := r in [0, 6] and int(joints[i]) in holes
				var proud: float = {0: 0.08, ROWS - 1: 0.14}.get(r, 0.0)       # Sockel und Gesims stehen etwas vor, auch um die Ecken
				var ends := Vector2(proud if long and i == 0 and q.x == 0 else 0.0, proud if long and i == joints.size() - 2 and q.y == count else 0.0)
				var size := dir.abs() * (tb - ta + ends.x + ends.y - 0.004) + out.abs() * (THICK + proud) + Vector3(0, ROW - 0.004, 0)
				var at := from + dir * (ta + tb + ends.y - ends.x) * 0.5 + out * proud * 0.5 + Vector3(0, (r + 0.5) * ROW, 0)
				var under := below.filter(func(b: Array) -> bool: return b[0] < tb - 0.05 and b[1] > ta + 0.05).map(func(b: Array) -> Plan.Part: return b[2])
				var p := _put(("Window sill" if r == 0 else "Lintel") if slant else "Wall stone", 6, &"stone", size, at, &"stone", [[Plan.HAMMER, 16], [Plan.SAW, STONE_CUT]] if slant else [[Plan.HAMMER, 16]], under)
				if slant:
					plan._chamfer(p, out, Vector3.UP if r == 0 else Vector3.DOWN, Vector2(0.15, 0.23 if r == 0 else 0.16))
					p.held = 16.0 * _effort
				p.high = int(r >= 2)
				here.append([ta, tb, p])
		if r in [0, 1, 2, 3, 4, 5]:          # über einer Öffnung zählt noch die Reihe darunter
			below = below.filter(func(b: Array) -> bool: return not here.any(func(h: Array) -> bool: return h[0] < b[1] - 0.05 and h[1] > b[0] + 0.05)) + here
		else:
			below = here
	return below.map(func(b: Array) -> Array: return [dir, from, b[0], b[1], b[2]])


## Fenster und Tor, sobald die Steine daneben sitzen. Sie tragen die Steine darüber.
func _openings(from: Vector3, dir: Vector3, out: Vector3, unit: float, holes: Array, long: bool, below: Array) -> Array:
	var made := []
	var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out)
	var beside := func(a: float, b: float) -> Array:
		return below.filter(func(q: Array) -> bool: return absf(q[1] - a) < 0.05 or absf(q[0] - b) < 0.05 or q[0] < b - 0.05 and q[1] > a + 0.05).map(func(q: Array) -> Plan.Part: return q[2])
	for k: int in holes:
		var at := from + dir * (k + 0.5) * unit + Vector3(0, ROW * 3.5, 0)
		var f := _put("Window frame", 6, &"archframe", Vector3(unit - 0.02, ROW * 5.0 - 0.02, 0.26), at, &"oak", [[Plan.SAW, 24], [Plan.SCREW, 24]], beside.call(k * unit, (k + 1) * unit), turn)
		plan._cross_cut(f, Vector3.UP, 0.14)
		for s: float in [-1.0, 1.0]:
			plan._bracket(f, Vector3(s * (unit * 0.5 - 0.08), -1.35, 0.13), Vector3.BACK, Vector3.UP, 0.34, 2, 0.09)
		f.high = 1
		var g := _put("Window pane", 6, &"pane", Vector3(unit - 0.30, ROW * 5.0 - 0.30, 0.02), at, &"glass", [[Plan.PLACE, 1], [Plan.SCREW, 12]], [f], turn)
		for x: float in [-0.5, 0.5]:
			for y: float in [-1.7, -0.6]:
				g.screws.append(Plan._screw_at(Vector3(x * (unit - 0.31), y, Shapes.LIP_Z), Vector3.BACK))      # durch die Leiste im Rahmen, neben der Glaskante
		g.high = 0
		made.append([k * unit, (k + 1) * unit, f])
	if long:
		var posts: Array[Plan.Part] = []
		for z: float in [GATE.x + 0.15 + 2.0, GATE.y - 0.15 + 2.0]:
			var p := _put("Portal post", 6, &"beam", Vector3(0.30, GATE_HEAD - TOP, THICK), from + dir * z + Vector3(0, (GATE_HEAD + TOP) * 0.5, 0), &"walnut", [[Plan.SAW, 40], [Plan.SCREW, 24]], [plan.parts[plan.first("Threshold", 2) + int(out.x < 0.0)]], turn)
			plan._cross_cut(p, Vector3.UP, 0.16)
			for s: float in [-1.0, 1.0]:
				plan._bracket(p, Vector3(0, 0.21 - (GATE_HEAD - TOP) * 0.5, s * THICK * 0.5), Vector3(0, 0, s), Vector3.UP, 0.30, 2, 0.12)
			p.high = 1
			posts.append(p)
		for i in 2:                  # hier standen früher zwei Mittelpfosten, Nummern und Arbeit sind geblieben
			_door_leaf(posts[i], from + dir * [GATE.x + 2.3, GATE.y + 1.7][i], out, dir * [1.0, -1.0][i])
		var b := _put("Portal beam", 6, &"entablature", Vector3(5.98, 0.50, 0.50), from + dir * 19.0 + Vector3(0, 5.135, 0), &"walnut", [[Plan.SAW, 36], [Plan.SCREW, 24]], posts + beside.call(16.0, 22.0), turn)      # die Summe ist wie früher, als nur geschraubt wurde: So passen alte Spielstände
		plan._long_cut(b, Vector3(-2.75, 0.20, 0.251), Vector3(2.75, 0.20, 0.251), Vector3.UP, Vector3.BACK)       # längs, an den Enden stehen schon Steine
		for x: float in [-2.8, -2.2, 2.2, 2.8]:
			plan._bracket(b, Vector3(x, 0, 0.232), Vector3.BACK, Vector3.RIGHT, 0.34, 2, 0.12)
		b.high = 1
		made.append([16.0, 22.0, b])
		for i in 3:                  # geschwungene Hölzer über dem Tor: ein großer Bogen über der Tür, je ein kleiner über den Pfeilern
			var small := i != 1
			var h := _put("Portal arch", 6, &"arch", Vector3(1.24, 0.34, 0.08) if small else Vector3(3.56, 0.92, 0.12), from + dir * [16.6, 19.0, 21.4][i] + out * (THICK * 0.5 + (0.05 if small else 0.07)) + Vector3(0, 5.39 + (0.17 if small else 0.46), 0), &"walnut", [[Plan.SAW, 40]], [b], turn)
			plan._curve_cut(h)
			h.high = 1
	return made


const GATE := Vector2(15.2, 18.8)                ## Öffnung im Stein, in z. Mit den Pfosten bleiben drei Meter
const GATE_HEAD := 4.885                         ## Unterkante des Torbalkens
const LEAF := Vector3(1.495, 3.25, 0.07)         ## Türflügel. Beide zusammen füllen das Tor von Pfosten zu Pfosten
const SASH := Vector3(2.99, 1.075, 0.16)         ## Oberlicht über den Flügeln

## Ein Flügel der Doppeltür. Offen liegt er innen flach an der Wand, siehe doors.gd.
## at: Innenkante des Pfostens in der Achse der Mauer am Boden, free: von dort zur Mitte des Tors
func _door_leaf(post: Plan.Part, at: Vector3, out: Vector3, free: Vector3) -> void:
	var x := -free
	var turn := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var p := _put("Door leaf", 6, &"gateleaf", LEAF, at - out * (THICK + LEAF.z) * 0.5 + x * LEAF.x * 0.5 + Vector3(0, TOP + 0.015 + LEAF.y * 0.5, 0), &"walnut", [[Plan.SAW, 40], [Plan.SCREW, 24]], [post], turn)
	var side := Vector3(0, 0, signf(turn.z.dot(-out)))       # die Seite, die offen zum Saal zeigt
	plan._long_cut(p, Vector3(LEAF.x * 0.5 - 0.05, 1.20, side.z * 0.036), Vector3(LEAF.x * 0.5 - 0.05, -1.20, side.z * 0.036), Vector3.RIGHT, side)
	for y: float in [-1.30, -0.10, 1.30]:
		plan._bracket(p, Vector3(0.16 - LEAF.x * 0.5, y, side.z * LEAF.z * 0.5), side, Vector3.RIGHT, 0.24, 2, 0.07)


## Die Drehachse eines Flügels in der Welt
static func hinge(p: Plan.Part) -> Vector3:
	var out := TO.basis * (Vector3.RIGHT if (TO.affine_inverse() * p.xform.origin).x > -7.0 else Vector3.LEFT)
	return p.xform * Vector3(-LEAF.x * 0.5, 0, 0) + out * LEAF.z * 0.5


## Pfeiler links und rechts der Tore und das Oberlicht über den Flügeln. Seit Version 8, davor war das Tor sechs Meter breit.
func _piers() -> void:
	var first := plan.parts.size()
	for nr in 2:
		var out := Vector3.RIGHT if nr == 0 else Vector3.LEFT
		var x := HOUSE_X.y - THICK * 0.5 if nr == 0 else HOUSE_X.x + THICK * 0.5
		var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out)
		var tall := (GATE_HEAD - TOP) / 5.0
		var tops := []
		for z: float in [(14.0 + GATE.x) * 0.5, (GATE.y + 20.0) * 0.5]:
			var under: Plan.Part = plan.parts[plan.first("Threshold", 2) + nr]
			for r in 5:
				under = _put("Pier stone", 6, &"stone", Vector3(GATE.x - 14.004, tall - 0.004, THICK + 0.08), Vector3(x, TOP + (r + 0.5) * tall, z) + out * 0.04, &"limestone", [[Plan.HAMMER, 12]], [under], turn)
				under.high = int(r >= 2)
			tops.append(under.id)
		var beam := plan.parts[plan.first("Portal beam", 2)]
		var posts := [plan.first("Portal post", 2), plan.first("Portal post", 2) + 1]
		if nr == 1:
			beam = plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Portal beam")[1]
			posts = plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Portal post").slice(2).map(func(p: Plan.Part) -> int: return p.id)
		beam.need.append_array(tops)
		var at := Vector3(x, GATE_HEAD - SASH.y * 0.5 - 0.005, 17) - out * 0.21
		var f := _put("Fanlight", 6, &"fanlight", SASH, at, &"walnut", [[Plan.SAW, 16], [Plan.SCREW, 12]], posts.map(func(i: int) -> Plan.Part: return plan.parts[i]), turn)
		plan._long_cut(f, Vector3(-1.40, SASH.y * 0.5 - 0.04, 0.081), Vector3(1.40, SASH.y * 0.5 - 0.04, 0.081), Vector3.UP, Vector3.BACK)
		for e: float in [-1.0, 1.0]:
			plan._bracket(f, Vector3(e * (SASH.x * 0.5 - 0.045), 0, 0.08), Vector3.BACK, Vector3.UP, 0.34, 2, 0.06)
		f.high = 1
		var hole := Vector2(SASH.x - 0.18, SASH.y - 0.18)
		var g := _put("Fanlight pane", 6, &"pane", Vector3(hole.x - 0.04, hole.y - 0.04, 0.02), at, &"glass", [[Plan.PLACE, 1], [Plan.SCREW, 12]], [f], turn)
		for ex: float in [-1.0, 1.0]:
			for y: float in [-0.28, 0.28]:
				g.screws.append(Plan._screw_at(Vector3(ex * (hole.x * 0.5 - 0.025), y, Shapes.LIP_Z), Vector3.BACK))
		g.high = 1
	for i in range(first, plan.parts.size()):
		plan.parts[i].since = 8


func _roof(tops: Array) -> void:
	var on := func(z: float, reach: float) -> Array:
		return tops.filter(func(t: Array) -> bool: return t[0] == Vector3.BACK and HOUSE_Z.x + t[2] < z + reach and HOUSE_Z.x + t[3] > z - reach).map(func(t: Array) -> Plan.Part: return t[4])
	var beams := {}                  # Nummer des Sparrenpaars darüber -> Balken
	var gables := {}
	var beam := func(k: int, work: Array) -> void:
		var z := -1.88 + k * BAY
		var b := _put("Ceiling beam", 7, &"beam", Vector3(13.4, 0.40, 0.34), Vector3(-7, EAVE + 0.20, z), &"oak", work, on.call(z, 0.2))
		var s := 1.0 if k % 2 == 1 else -1.0
		plan._cross_cut(b, Vector3.RIGHT * s, 0.18)
		for f: float in [-1.0, 1.0]:
			plan._bracket(b, Vector3(s * 6.35, -0.06, f * 0.17), Vector3(0, 0, f), Vector3.RIGHT, 0.44, 3, 0.14)
		b.high = 2
		beams[k] = b
	for k in range(1, 14):
		beam.call(k, [[Plan.SAW, 50], [Plan.SCREW, 36]])
	for z: float in [HOUSE_Z.x + 0.25, HOUSE_Z.y - 0.25]:
		for s: float in [-1.0, 1.0]:
			var g := _put("Gable", 7, &"gablewall", Vector3(6.85, 4.26, 0.40), Vector3(-7, EAVE, z), &"stone", [[Plan.HAMMER, 60], [Plan.SAW, STONE_CUT * 2.0]], tops.filter(func(t: Array) -> bool: return t[0] == Vector3.RIGHT and absf(t[1].z - z) < 1.0).map(func(t: Array) -> Plan.Part: return t[4]), Basis() if s > 0.0 else Basis(Vector3.UP, PI))
			g.high = 2
			gables[Vector2(s, signf(z - 17.0))] = g
			g.held = 60.0 * _effort
			# Der Block ist rechteckig und wird in der Dachneigung durchgesägt.
			var low := g.size.y - g.size.x * tan(PITCH)
			var top := Vector3(g.size.x, g.size.y, 0)
			var front := Vector3(0, 0, g.size.z * 0.5 + 0.001)
			plan._wedge_cut(g, top, Vector3(0, low - g.size.y, 0), Vector3(-g.size.x, 0, 0), Vector3(0, 0, g.size.z), Vector3(g.size.x, low, 0).lerp(Vector3(0, g.size.y, 0), 0.03) + front, Vector3(g.size.x, low, 0).lerp(Vector3(0, g.size.y, 0), 0.97) + front, Vector3.BACK)
	var long := 7.15 / cos(PITCH)
	var last := {}
	var purlins := {}
	var pairs := {}
	var eaves := {}
	for s: float in [1.0, -1.0]:
		var turn := Basis(Vector3(s * cos(PITCH), -sin(PITCH), 0), Vector3(s * sin(PITCH), cos(PITCH), 0), Vector3(0, 0, s))
		var foot := Vector3(-7.0 + s * 7.2, EAVE + 0.33, 0)
		var rafters: Array[Plan.Part] = []
		for k in RAFTERS:
			var r := _put("Rafter", 7, &"beam", Vector3(long, 0.26, 0.18), foot - turn.x * long * 0.5 + Vector3(0, 0, -1.88 + k * BAY), &"oak", [[Plan.SAW, 20], [Plan.SCREW, 16]], [], turn)
			plan._cross_cut(r, Vector3.RIGHT, 0.15)
			for f: float in [-1.0, 1.0]:
				plan._bracket(r, Vector3(long * 0.5 - 0.62, -0.02, f * 0.09), Vector3(0, 0, f), Vector3.RIGHT, 0.36, 2, 0.12)
			r.high = 2
			rafters.append(r)
		# Je Seite gab es früher 20 Sparren. Die drei übrigen Nummern sind jetzt zwei Pfetten und ein Balken, mit derselben Arbeit.
		for e: float in [-1.0, 1.0]:
			var q := _put("Purlin", 7, &"beam", Vector3(0.20, 0.19, 18.38), Vector3(-7.0 + s * 6.35, EAVE + 0.495, 17.0 + e * 9.19), &"oak", [[Plan.SAW, 20], [Plan.SCREW, 16]])
			plan._cross_cut(q, Vector3(0, 0, e), 0.15)
			for at: float in [8.2, 5.9]:
				plan._bracket(q, Vector3(s * 0.10, 0, e * at), Vector3(s, 0, 0), Vector3.BACK, 0.30, 2, 0.10)
			q.high = 2
			purlins[Vector2(s, e)] = q
		beam.call(14 if s > 0.0 else 15, [[Plan.SAW, 20], [Plan.SCREW, 16]])
		pairs[s] = rafters
		# Früher 76 Schieferfelder je Seite, jetzt neun Reihen Bretter und vier Traufbohlen mit derselben Arbeit
		var under := []
		var flat := Basis(turn.z, turn.y, -turn.x)
		for q in PLANKS:             # von der Traufe zum First, jede Tafel reicht über drei Sparren
			var here := []
			for k in RAFTERS / 2:
				var z := -1.88 + (k * 2 + 1) * BAY
				var t := _put("Roof boarding", 7, &"planks", Vector3(BAY * 2.0 - 0.006, 0.05, long / PLANKS - 0.004), foot - turn.x * long * (q + 0.5) / PLANKS + turn.y * 0.16 + Vector3(0, 0, z), &"oak", [[Plan.SAW, 7], [Plan.SCREW, 11]], rafters.slice(k * 2, k * 2 + 3) if q == 0 else [under[k]], flat)
				plan._long_cut(t, Vector3(-1.45, 0.026, 0.37), Vector3(1.45, 0.026, 0.37), Vector3.BACK)
				for x: float in [-BAY + 0.045, 0.0, BAY - 0.045]:
					for e: float in [-0.28, 0.28]:
						t.screws.append(Plan._screw_at(Vector3(x, 0.025, e), Vector3.UP))
				t.high = 2
				here.append(t)
			if q == 0:
				eaves[s] = here
			under = here
		for k in 4:                  # so dick wie die Schienen darüber, damit die Platten auch an der Traufe aufliegen
			var t := _put("Eaves board", 7, &"plank", Vector3(BAY * 4.0 - 0.006, RAIL_HIGH, 0.14), foot - turn.x * 0.08 + turn.y * (BOARDED + RAIL_HIGH * 0.5) + Vector3(0, 0, -1.88 + (k * 4 + 2) * BAY), &"oak", [[Plan.SAW, 7], [Plan.SCREW, 11]], eaves[s].slice(k * 2, k * 2 + 2), flat)
			plan._cross_cut(t, Vector3(s, 0, 0), 0.15)          # zur nächsten Bohle hin, die noch fehlt
			for x: float in [-4.6, -2.36, 0.0, 2.36, 4.6]:
				t.screws.append(Plan._screw_at(Vector3(x, RAIL_HIGH * 0.5, 0), Vector3.UP))
			t.high = 2
		last[s] = under
	# Balken, darauf die Pfetten, darauf die Sparren. Manche davon haben eine höhere Nummer als das Teil, das sie trägt.
	for side: Vector2 in purlins:
		purlins[side].need = PackedInt32Array(beams.keys().filter(func(k: int) -> bool: return (k - 8) * side.y >= 0.0).map(func(k: int) -> int: return beams[k].id))
	for s: float in pairs:
		for k in RAFTERS:
			var ends := [-1.0, 1.0].filter(func(e: float) -> bool: return (k - 8) * e >= 0.0)
			var need: Array = ends.map(func(e: float) -> int: return purlins[Vector2(s, e)].id)
			if beams.has(k):
				need.append(beams[k].id)
			else:                    # auf den Giebeln erst, wenn beide Schrägen gesägt sind
				need.append_array([gables[Vector2(s, ends[0])].id, gables[Vector2(-s, ends[0])].id])
			pairs[s][k].need = PackedInt32Array(need)
	for k in 13:
		var z := 17.0 + (k - 6) * 2.92
		var near := []
		for s: float in last:
			near.append_array(last[s].filter(func(t: Plan.Part) -> bool: return absf((TO.affine_inverse() * t.xform.origin).z - z) < 2.4))
		var cap := _put("Ridge boards", 7, &"ridge", Vector3(0.60, 0.20, 2.90), Vector3(-7, EAVE + 0.33 + 7.2 * tan(PITCH) + 0.20, z), &"oak", [[Plan.SAW, 4], [Plan.SAW, 4], [Plan.SCREW, 4]], near)
		for i in 2:                  # je Seite ein Brett, das mit seinem Schnitt entsteht
			var way := Vector3(cos(PITCH) * (i * 2 - 1), -sin(PITCH), 0)
			var up := Vector3(sin(PITCH) * (i * 2 - 1), cos(PITCH), 0)
			var on_top := Vector3((i * 2 - 1) * 0.138, -0.055, 0) + way * 0.08 + up * 0.012
			plan._slat_cut(cap, i, on_top + Vector3(0, 0, 1.3), on_top - Vector3(0, 0, 1.3), way, up)
		for e: float in [-1.2, 0.0, 1.2]:
			for x: float in [-1.0, 1.0]:
				cap.screws.append(Plan._screw_at(Vector3(x * 0.185, -0.055 - 0.047 * tan(PITCH) + 0.011 / cos(PITCH), e), Vector3(x * sin(PITCH), cos(PITCH), 0)))
		cap.high = 2


const PLANKS := 9                    ## Reihen Bretter je Dachseite
const BOARDED := 0.185               ## Oberseite der Bretter über der Sparrenmitte
const RAIL_HIGH := 0.05              ## Hutschienen und Traufbohlen
const COVER := 0.024                 ## Stahlplatten auf dem Dach
const ROWS_OF_STEEL := 3

## Auf den Brettern verschraubt man über jedem Sparren Hutschienen. Darauf liegen die Stahlplatten: Geschweißt wird auf den
## Schienen, das Holz darunter bleibt durch den Luftspalt heil. Zuletzt kommen die Firstbleche.
func _steel_roof(area: int) -> void:
	var long := 7.15 / cos(PITCH)
	var boards := plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Roof boarding")
	var cols := RAFTERS - 1
	var top := {}
	for s: float in [1.0, -1.0]:
		var turn := Basis(Vector3(s * cos(PITCH), -sin(PITCH), 0), Vector3(s * sin(PITCH), cos(PITCH), 0), Vector3(0, 0, s))
		var foot := Vector3(-7.0 + s * 7.2, EAVE + 0.33, 0)
		var mine := boards.slice(0, PLANKS * cols / 2) if s > 0.0 else boards.slice(PLANKS * cols / 2)
		var rails := []
		var from := 0.16             # über der Traufbohle
		var each := (long - 0.24 - from) / 2.0
		for k in RAFTERS:
			var z := -1.88 + k * BAY
			var under: Plan.Part = null
			for h in 2:
				var on: Array = [mine[mini(k / 2, cols / 2 - 1)]] if h == 0 else [under]
				under = _put("Roof rail", area, &"roofrail", Vector3(each - 0.006, RAIL_HIGH, 0.15), foot - turn.x * (from + each * (h + 0.5)) + turn.y * (BOARDED + RAIL_HIGH * 0.5) + Vector3(0, 0, z), &"steel", [[Plan.PLACE, 1], [Plan.SCREW, 12]], on, turn)
				for x: float in [-1.75, -0.6, 0.6, 1.75]:
					for e: float in [-1.0, 1.0]:
						under.screws.append(Plan._screw_at(Vector3(x, 0.006 - RAIL_HIGH * 0.5, e * 0.057), Vector3.UP))
				under.high = 2
				rails.append(under)
		var flat := Basis(-turn.z, -turn.x, turn.y)          # y zum First, z vom Dach weg
		var tall := long / ROWS_OF_STEEL
		var below := []
		for q in ROWS_OF_STEEL:
			var here := []
			for k in cols:
				var need := [rails[k * 2], rails[k * 2 + 1], rails[k * 2 + 2], rails[k * 2 + 3]]
				if q > 0:
					need.append(below[k])
				var t := _put("Steel plate", area, &"sheet", Vector3(BAY - 0.006, tall - 0.006, COVER), foot - turn.x * tall * (q + 0.5) + turn.y * (BOARDED + RAIL_HIGH + COVER * 0.5) + Vector3(0, 0, -1.88 + (k + 0.5) * BAY), &"steel", [[Plan.PLACE, 1], [Plan.WELD, 1]], need, flat)
				# Jeder Stoß wird einmal geschweißt: an der linken Kante, an der letzten Platte auch rechts, und zur Reihe darunter.
				var half := Vector3(BAY, tall, COVER) * 0.5
				var sides := [-1.0, 1.0] if k == (0 if s > 0.0 else cols - 1) else [-1.0]          # -x zeigt für s > 0 zur höheren Nummer
				for x: float in sides:
					var edge := x * (half.x - (0.01 if x > 0.0 or k == (cols - 1 if s > 0.0 else 0) else 0.0))
					t.seams.append({"a": Vector3(edge, -half.y + 0.03, half.z), "b": Vector3(edge, half.y - 0.03, half.z), "n": Vector3.BACK})
				if q > 0:
					t.seams.append({"a": Vector3(-half.x + 0.03, -half.y, half.z), "b": Vector3(half.x - 0.03, -half.y, half.z), "n": Vector3.BACK})
				_by_length(t)
				t.high = 2
				here.append(t)
			below = here
		top[s] = below
	for k in cols / 2:
		var cap := _put("Ridge plate", area, &"ridgesheet", Vector3(0.62, 0.20, BAY * 2.0 - 0.006), Vector3(-7, EAVE + 0.33 + 7.2 * tan(PITCH) + 0.288, -1.88 + (k * 2 + 1) * BAY), &"steel", [[Plan.PLACE, 1], [Plan.WELD, 1]], top[1.0].slice(k * 2, k * 2 + 2) + top[-1.0].slice(k * 2, k * 2 + 2))
		for x: float in [-1.0, 1.0]:
			var edge := Vector3(x * 0.1426, -0.055, 0) + Vector3(x * cos(PITCH), -sin(PITCH), 0) * 0.170
			cap.seams.append({"a": edge + Vector3(0, 0, -BAY + 0.04), "b": edge + Vector3(0, 0, BAY - 0.04), "n": Vector3(x * sin(PITCH), cos(PITCH), 0)})
		_by_length(cap)
		cap.high = 2


## Die Bahnsteigdächer ebenso: auf jedem Balken eine hohe Schiene in der Fuge zwischen den Brettern, je Feld zwei Platten.
func _steel_canopies(area: int) -> void:
	for c in _canopies:
		var lean := Basis(Vector3.UP, 0.0 if c.up > 0.0 else PI) * Basis(Vector3.RIGHT, -TILT)
		var mid := Vector3(c.from, TOP + 3.01, c.z)
		var rails := []
		for i in c.bays + 1:
			var t := _put("Canopy rail", area, &"roofrail", Vector3(4.40, CANOPY_RAIL, 0.13), mid + Vector3(i * 4.0, 0, 0) + lean.y * (0.11 + CANOPY_RAIL * 0.5), &"steel", [[Plan.PLACE, 1], [Plan.SCREW, 12]], [c.beams[i]], Basis(lean.z, lean.y, -lean.x))
			for x: float in [-2.0, -0.7, 0.7, 2.0]:
				for e: float in [-1.0, 1.0]:
					t.screws.append(Plan._screw_at(Vector3(x, 0.006 - CANOPY_RAIL * 0.5, e * 0.050), Vector3.UP))
			t.high = 2
			rails.append(t)
		for k in c.bays:
			var below: Plan.Part = null
			for q in 2:
				var need := [rails[k], rails[k + 1]]
				if q > 0:
					need.append(below)
				var size := Vector3(4.0, 2.22, COVER)
				var t := _put("Canopy plate", area, &"sheet", size - Vector3(0.006, 0.006, 0), mid + Vector3(2.0 + k * 4.0, 0, 0) + lean * Vector3(0, 0.11 + CANOPY_RAIL + COVER * 0.5, (q - 0.5) * size.y), &"steel", [[Plan.PLACE, 1], [Plan.WELD, 1]], need, Basis(-lean.x, lean.z, lean.y))
				var half := size * 0.5
				var west: float = c.up               # diese Seite der Platte zeigt zum Anfang des Bahnsteigs
				var last: bool = k == c.bays - 1
				for x: float in ([west, -west] if last else [west]):
					var edge := x * (half.x - (0.02 if last and x != west or k == 0 and x == west else 0.0))
					t.seams.append({"a": Vector3(edge, -half.y + 0.03, half.z), "b": Vector3(edge, half.y - 0.03, half.z), "n": Vector3.BACK})
				if q > 0:
					t.seams.append({"a": Vector3(-half.x + 0.03, -half.y, half.z), "b": Vector3(half.x - 0.03, -half.y, half.z), "n": Vector3.BACK})
				_by_length(t)
				t.high = 2
				below = t


const CANOPY_RAIL := 0.11            ## vom Balken bis knapp über die Bretter

## Treppentürme zu den Bahnsteigdächern, solange dort Stahl draufkommt: [Dachkante in x, Richtung der Treppe in x, Mitte in z].
## Sie stehen zwischen den beiden Dächern eines Bahnsteigs, neben den Bänken und den Wegen der Besucher.
const TOWERS: Array[Vector3] = [Vector3(26, 1, 3.1), Vector3(44, -1, 3.1), Vector3(30, 1, 17.9), Vector3(42, -1, 17.9), Vector3(30, 1, 31.9), Vector3(42, -1, 31.9)]
const TOWER_LONG := Vector2(1.0, 3.7)            ## Podest und Treppe

## Höhe des Podests: gleichauf mit den Brettern an dieser Stelle
static func tower_top(z: float) -> float:
	return TOP + 3.01 + 0.17 / cos(TILT) + 0.9 * tan(TILT) * (1.0 if z < WIDE else -1.0)          # an Bahnsteig 1 auf der hohen Seite


## Arbeit beim Schweißen: so viel, wie die Nähte lang sind
static func _by_length(p: Plan.Part) -> void:
	p.steps[1].pts = 0.0
	for s in p.seams:
		p.steps[1].pts += s.a.distance_to(s.b) / Plan.WELD_SPEED


## Auf dem Gerüst am Empfangsgebäude, seiner Treppe oder auf dem Bau
static func on_scaffold(at: Vector3) -> bool:
	var q := TO.affine_inverse() * at
	if q.x > FROM:
		return at.y > 0.7 and at.y < tower_top(q.z) + 0.3 and TOWERS.any(func(t: Vector3) -> bool: return (q.x - t.x) * t.y > 0.05 and (q.x - t.x) * t.y < TOWER_LONG.x + TOWER_LONG.y + 0.1 and absf(q.z - t.z) < 0.6)
	return at.y > 0.7 and q.x > HOUSE_X.x - 1.6 and q.x < HOUSE_X.y + 2.8 and q.z > HOUSE_Z.x - 2.9 and q.z < HOUSE_Z.y + 1.6 and (q.x > HOUSE_X.y + 0.1 or q.x < HOUSE_X.x - 0.1 or q.z < HOUSE_Z.x - 0.1 or q.z > HOUSE_Z.y + 0.1)


## Die Ebene des Gerüsts, auf der es weitergeht: 0 bis 2
static func work_level(site: Site) -> int:
	var low := INF
	for p in site.plan.parts:
		if p.stage == site.stage and p.high > 0 and p.xform.origin.y > 2.0 and p.label not in ["Canopy rail", "Canopy plate"] and site.is_open(p.id):
			low = minf(low, p.xform.origin.y)
	return 0 if low < 4.6 else (1 if low < 7.4 else 2)


## Das fertige Empfangsgebäude: Mauern und Dach verdecken, was dahinter liegt, und statt hunderter
## Steine und Bretter werfen wenige schlichte Quader den Schatten. Fenster und Tor bleiben offen.
static func close_shell(house: Node3D, views: Array) -> void:
	for v: PartView in views:
		if v.part.stage == 2 and v.part.label in ["Wall stone", "Window sill", "Lintel", "Roof boarding", "Eaves board", "Ridge boards", "Rafter", "Purlin", "Gable"]:
			v.hide_shadow()
	var root := Node3D.new()
	root.transform = TO
	house.add_child(root)
	var kit := MeshKit.new()
	var sill := ROW
	var head := ROW * 6.0
	for x: float in [HOUSE_X.y - THICK * 0.5, HOUSE_X.x + THICK * 0.5]:
		var z0 := HOUSE_Z.x
		_slab(root, kit, Vector3(x, (head + EAVE) * 0.5, 17), Vector3(THICK, EAVE - head, 38))
		for q: Array in [[0, 2], [3, 5], [6, 8.6], [10.4, 13], [14, 16], [17, 19]]:
			_slab(root, kit, Vector3(x, head * 0.5, z0 + q[0] + q[1]), Vector3(THICK, head, (q[1] - q[0]) * 2.0))
		for k: int in [2, 5, 13, 16]:
			_slab(root, kit, Vector3(x, sill * 0.5, z0 + k * 2.0 + 1.0), Vector3(THICK, sill, 2.0))
	var unit := 12.8 / 6.0
	for z: float in [HOUSE_Z.x + THICK * 0.5, HOUSE_Z.y - THICK * 0.5]:
		_slab(root, kit, Vector3(-7, (head + EAVE) * 0.5, z), Vector3(12.8, EAVE - head, THICK))
		for q: Array in [[0, 1], [2, 4], [5, 6]]:
			_slab(root, kit, Vector3(-13.4 + (q[0] + q[1]) * 0.5 * unit, head * 0.5, z), Vector3((q[1] - q[0]) * unit, head, THICK))
		for k: int in [1, 4]:
			_slab(root, kit, Vector3(-13.4 + (k + 0.5) * unit, sill * 0.5, z), Vector3(unit, sill, THICK))
	var long := 7.15 / cos(PITCH)
	for s: float in [1.0, -1.0]:
		var turn := Basis(Vector3(s * cos(PITCH), -sin(PITCH), 0), Vector3(s * sin(PITCH), cos(PITCH), 0), Vector3(0, 0, s))
		_slab(root, kit, Vector3(-7.0 + s * 7.2, EAVE + 0.33, 17) - turn.x * long * 0.5 + turn.y * 0.17, Vector3(long, 0.05, 37.7), turn)
	kit.box(Vector3(-7, EAVE + 0.33 + 7.2 * tan(PITCH) + 0.16, 17), Vector3(0.56, 0.3, 37.7), Basis(), 0.0)          # First, sonst scheint die Sonne durch den Spalt
	var under := func(x: float) -> float: return 0.33 + (7.2 - x) * tan(PITCH) + 0.17 / cos(PITCH)          # bis ins Dach hinein
	for z: float in [HOUSE_Z.x + 0.25, HOUSE_Z.y - 0.25]:          # Giebel, nur als Schatten
		kit.xf = Transform3D(Basis(), Vector3(-7, EAVE, z))
		var low: float = under.call(6.8)
		kit.box(Vector3(0, low * 0.5, 0), Vector3(13.6, low, 0.36), Basis(), 0.0)
		kit.prism(PackedVector2Array([Vector2(-6.8, low), Vector2(6.8, low), Vector2(0, under.call(0.0))]), 0.36)
		kit.xf = Transform3D()
	for s: float in [1.0, -1.0]:          # Traufe zwischen Mauerkrone und Dach
		var tall: float = under.call(6.7)
		kit.box(Vector3(-7 + s * 6.6, EAVE + tall * 0.5, 17), Vector3(0.2, tall, 37.7), Basis(), 0.0)
	var shade := MeshInstance3D.new()
	shade.mesh = kit.mesh()
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(shade)


## Ein Stück Mauer: etwas dünner als das echte, damit es nirgends herausschaut
static func _slab(root: Node3D, kit: MeshKit, at: Vector3, size: Vector3, turn := Basis()) -> void:
	kit.box(at, Vector3(size.x - 0.04 if size.x == THICK else size.x, size.y, size.z - 0.04 if size.z == THICK else size.z), turn, 0.0)
	var o := OccluderInstance3D.new()
	var b := BoxOccluder3D.new()
	b.size = (size - Vector3.ONE * 0.1).max(Vector3.ONE * 0.04)
	o.occluder = b
	o.transform = Transform3D(turn, at)
	root.add_child(o)


# --- Für Robos, Draisine und Anzeige ---

static var _treads := _stairs()

## Steht man im Empfangsgebäude, dessen Mauern und Dach fertig sind?
static func in_hall(site: Site, at: Vector3) -> bool:
	var q := TO.affine_inverse() * at
	# Erst drei Meter hinter der Mauer: An Tür und Fenster sähe man, wie das Gras draußen dünner wird.
	return site.stage >= ROOFED and q.x > HOUSE_X.x + 3.0 and q.x < HOUSE_X.y - 3.0 and q.z > HOUSE_Z.x + 3.0 and q.z < HOUSE_Z.y - 3.0


## Höhe des Bodens an dieser Stelle der Welt, nur aus Teilen, die schon liegen
static func deck(site: Site, at: Vector3) -> float:
	var q := TO.affine_inverse() * at
	if q.z > -0.57 and q.z <= 0.0 and q.x > GAP.x and q.x < GAP.y:
		return 0.28 if site.is_done(EDGES + 90 + int((q.x - GAP.x) / 1.5)) else 0.0
	if site.stage >= 2 and (q.x < HOUSE_X.x or q.x >= FROM and q.x < FROM + TREAD or q.x > 0.0 and (q.z < 0.0 or q.z > 36.0)):
		for s: Array in _treads:
			if s[1].has_point(Vector2(q.x, q.z)) and site.is_done(_court(site.plan, s[0])):
				return TOP * 0.5
	if q.x < FROM and site.stage >= 2:
		if q.z > 14.02 and q.z < 19.98 and (q.x > -0.6 and q.x <= 0.0 or q.x > HOUSE_X.x and q.x < -13.4):
			return TOP if site.is_done(site.plan.first("Threshold", 2) + int(q.x < -7.0)) else 0.0
		var row := int(floorf(q.z / COURT))
		if q.x > 0.0 and q.z > 0.0 and row < 17:
			return TOP if site.is_done(site.plan.first("Forecourt slab", 2) + row * 2 + int(q.x > 4.0)) else 0.0
		var k := floori((q.z + 1.4) / 3.067)
		if q.x > -13.4 and q.x < -0.6 and k >= 0 and k < 12:
			return TOP if site.is_done(site.plan.first("Floor slab", 2) + k * 4 + int((q.x + 13.4) / 3.2)) else 0.0
	if q.x < FROM or q.x >= FROM + LONG:
		return 0.0
	for nr in PLATFORMS.size():
		var z: float = q.z - PLATFORMS[nr]
		if z < 0.0 or z > WIDE:
			continue
		var id: int = [0, SECOND, site.plan.first("Edge stone", 4)][nr]
		if z < 0.6 or z > WIDE - 0.6:
			id += int((q.x - FROM) / 1.5) * 2 + int(z > 3.0)
			return HIGH if site.is_done(id) else 0.0
		id += EDGES + int((q.x - FROM) / 2.0) * 3 + [0, 2, 1][clampi(int((z - 0.6) / 1.6), 0, 2)]
		return TOP if site.is_done(id) else 0.0
	for nr in TRACKS.size():
		if absf(q.z - TRACKS[nr]) < 1.6:
			return 0.20 if site.is_done(_first_of("Ballast bed", site.plan, nr) + int((q.x - FROM) / 3.0)) else 0.0
	return 0.0


## Nummer des ersten Schotterbetts oder Gleisstücks dieses Gleises
static func _first_of(label: String, plan: Plan, nr: int) -> int:
	return plan.first(label, 0) if nr == 0 else plan.first(label, 3) + (nr - 1) * TRACK_PARTS


## Wo ein Robo steht, wenn er an diesem Teil arbeitet
static func spot(site: Site, p: Plan.Part, high := p.high) -> Vector3:
	var o := p.xform.origin
	if p.stage == Interior.STAGE:
		return Interior.spot(site, p, high)
	if p.stage in [2, STEEL]:
		return _house_spot(site, p, high)
	if p.high == 2:              # schwebt unter dem Dach
		return o + Vector3(0.5, -1.35, 0)
	if p.high == 1:              # hält sich oben am Pfosten fest
		return o + Vector3(0.42, -1.0, 0)
	var side := 1.0 if p.label in ["Step", "Railing"] else -1.0
	if p.label == "Railing":
		side = -1.0
	var away := 0.62 if p.label in ["Roof post", "Bench seat", "Railing"] else 0.5 + p.size.z * 0.5
	if p.shape == &"beam" or p.shape == &"rails" or p.shape == &"gravel":
		away = 0.0
	var at := Vector3(o.x + (0.0 if away else 0.7), 0, o.z + side * away)
	at.y = deck(site, at)
	return at


## Am Empfangsgebäude: an der Mauer außen, auf dem Dach schwebend, am Boden daneben
static func _house_spot(site: Site, p: Plan.Part, high: int) -> Vector3:
	var o := TO.affine_inverse() * p.xform.origin
	if p.high == 2:
		if p.label == "Ceiling beam":
			var end: Transform3D = p.plates[0][0]
			return p.xform * Vector3(end.origin.x, 0.75, 0.45)
		if p.label == "Purlin":
			return p.xform * (p.plates[0][0].origin + Vector3(signf(o.x + 7.0) * 0.6, 0.35, 0))
		if p.label == "Rafter":
			return p.xform * Vector3(p.size.x * 0.5 - 0.7, 0.3, 0.55)
		if p.label == "Gable":
			return p.xform * Vector3(1.6, 0.4, -1.0 if p.xform.basis.z.dot(TO.basis * Vector3(0, 0, o.z - 17.0)) < 0.0 else 1.0)
		if p.stage == STEEL:         # neben der Naht, über der Platte
			return p.xform * (Vector3(0.3, 0.3, 0.35) if p.shape == &"sheet" else Vector3(0.3, 0.35, 0.3))
		return p.xform * Vector3(0.3, 0.35, 0.3)
	var out := _outward(o)
	var at := o + out * 0.95
	if p.label == "Door leaf":       # die Flügel liegen beim Bauen innen an der Wand
		at = o - out * 0.85
	if high == 1:
		return TO * (o + out * 0.62 + Vector3(0, -0.45, 0))
	if p.label in ["Floor slab", "Forecourt slab"]:
		at = o + Vector3(0, 0, 0.55 - p.size.z * 0.5)
	at.y = 0.0
	at = TO * at
	at.y = deck(site, at)
	return at


static func _outward(o: Vector3) -> Vector3:
	var gaps := [HOUSE_X.y - o.x, o.x - HOUSE_X.x, o.z - HOUSE_Z.x, HOUSE_Z.y - o.z]
	return [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK][gaps.find(gaps.min())]


const RING := Rect2(-16.8, -5.4, 20.0, 43.6)     ## so weit außen gehen Robos um Gebäude und Gerüst


## Vom Bau bis auf den Ring darum. Aus der Halle geht es durch das Tor.
static func _exit(site: Site, q: Vector3) -> Array:
	if site.stage >= ROOFED and Interior.contains(q):
		return Interior.way(site, q, Vector3(-1.4, 0, 17)).slice(1) + [Vector3(RING.end.x, 0, 17)]
	if q.y < 2.0 and q.x > HOUSE_X.x + 0.4 and q.x < HOUSE_X.y - 0.4 and q.z > HOUSE_Z.x + 0.4 and q.z < HOUSE_Z.y - 0.4:
		return [Vector3(-1.4, 0, 17), Vector3(RING.end.x, 0, 17)]
	return [Field._gate(q * Vector3(1, 0, 1), RING)]


static func _at_house(q: Vector3) -> bool:
	return q.x < 0.2 and q.x > RING.position.x and q.z > RING.position.y and q.z < RING.end.y or q.y > 2.5 and q.x < 3.0


## Beide Stellen in den Sälen, wo Wände und Möbel im Weg stehen können?
static func indoors(site: Site, from: Vector3, to: Vector3) -> bool:
	var inv := TO.affine_inverse()
	return site.plan.kind == Plan.STATION and site.stage >= ROOFED and Interior.contains(inv * from) and Interior.contains(inv * to)


## Weg zu Fuß: über die Stufen durch die Lücke im Geländer, sonst geradeaus und über die Kanten
static func route(site: Site, from: Vector3, to: Vector3) -> PackedVector3Array:
	var inv := TO.affine_inverse()
	var a := inv * from
	var b := inv * to
	var pass_by := [from]
	var along := func(q: Vector3) -> bool: return q.x > FROM and q.x < FROM + LONG
	if indoors(site, from, to):
		pass_by.append_array(Interior.way(site, a, b).slice(1, -1).map(func(q: Vector3) -> Vector3: return TO * q))
	elif (_at_house(a) or _at_house(b)) and a.distance_to(b) > 1.6:
		var leave := _exit(site, a)
		var enter := _exit(site, b)
		enter.reverse()
		var way := leave + Array(Field._around(leave[-1], enter[0], RING)).slice(1) + enter.slice(1)
		pass_by.append_array(way.map(func(q: Vector3) -> Vector3: return TO * q))
	elif (a.z < 0.1) != (b.z < 0.1) and (along.call(a) or along.call(b)):
		var gate := [TO * Vector3(14, 0, -0.95), TO * Vector3(14, 0, 0.9)]
		if a.z > b.z:
			gate.reverse()
		pass_by.append_array(gate)
	pass_by.append(to)
	var out := PackedVector3Array([from])
	for i in range(1, pass_by.size()):
		var u: Vector3 = pass_by[i - 1]
		var v: Vector3 = pass_by[i]
		var n := maxi(1, ceili(Vector2(v.x - u.x, v.z - u.z).length() / 0.25))
		var high := out[-1].y
		var before := out[-1]
		for k in range(1, n + 1):
			var at := u.lerp(v, float(k) / n)
			at.y = deck(site, at)
			if absf(at.y - high) > 0.04:
				if before.distance_to(out[-1]) > 0.01:
					out.append(before)
				out.append(at)
				high = at.y
			before = at
		if v == to:
			out.append(to)
		elif before.distance_to(out[-1]) > 0.01:
			out.append(before)
	return out


## So viele Gleisstücke liegen lückenlos ab dem Anfang dieses Gleises.
static func rails(site: Site, nr := 0) -> int:
	var first := _first_of("Track section", site.plan, nr)
	var n := 0
	while n < SLEEPERS / 3 and site.is_done(first + n):
		n += 1
	return n


static func track_done(site: Site, nr: int) -> bool:
	return rails(site, nr) == SLEEPERS / 3


## Das Gleis, auf dem gerade die Draisine steht, sonst -1. Sie kommt, sobald ein Gleis ganz liegt, und bringt Material für den
## Bahnsteig daran. Ist der fertig, macht sie das Gleis für die Züge frei. Bahnsteig 2 steht schon vor seinen Gleisen.
static func car_track(site: Site) -> int:
	if site.plan.kind == Plan.STATION:
		for nr in TRACKS.size():
			if track_done(site, nr) and not platform_done(site, SERVED[nr]):
				return nr
	return -1


## Bahnsteig samt Dächern und Bänken, der erste auch mit Geländer
static func platform_done(site: Site, nr := 0) -> bool:
	if not site.plan.groups.has(nr):
		var ids := PackedInt32Array()
		var areas: Array = [[1, 2], [3, 4], [9]][nr]
		for p in site.plan.parts:
			if p.stage == (4 if nr == 2 else 1) and p.area in areas and p.label not in ["Lamp post", "Lantern"]:
				ids.append(p.id)
		site.plan.groups[nr] = ids
	for id: int in site.plan.groups[nr]:
		if not site.is_done(id):
			return false
	return true


## Mitte der Draisine auf Schienenhöhe: am Anfang oder am Ende des Gleises
static func car_at(far: bool, nr := 0) -> Vector3:
	return TO * Vector3(FROM + SLEEPERS / 3 * RAIL - CAR_END if far else CAR_FROM, 0, TRACKS[maxi(nr, 0)])


# --- Besucher ---

## Wege für Besucher im Levelplan (x, z): um das Gebäude, über den Vorplatz und die Bahnsteige entlang, nie über ein Gleis
const WALKS: Array[Vector2] = [
	Vector2(-16.3, -4.75), Vector2(4.0, -4.75), Vector2(-16.3, 37.75), Vector2(4.0, 37.75), Vector2(-16.3, 17.0),
	Vector2(4.0, 1.5), Vector2(4.0, 9.0), Vector2(4.0, 17.0), Vector2(4.0, 27.0), Vector2(4.0, 34.4),
	Vector2(6.5, 4.3), Vector2(16.0, 4.3), Vector2(30.0, 4.3), Vector2(46.0, 4.3), Vector2(66.0, 4.3),
	Vector2(6.5, 15.2), Vector2(30.0, 15.2), Vector2(66.0, 15.2), Vector2(66.0, 18.8), Vector2(30.0, 18.8), Vector2(6.5, 18.8),
	Vector2(6.5, 29.2), Vector2(30.0, 29.2), Vector2(66.0, 29.2), Vector2(66.0, 32.8), Vector2(30.0, 32.8), Vector2(6.5, 32.8),
]
const LINKS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 4), Vector2i(4, 2), Vector2i(2, 3), Vector2i(1, 5), Vector2i(5, 6), Vector2i(6, 7), Vector2i(7, 8), Vector2i(8, 9), Vector2i(9, 3),
	Vector2i(5, 10), Vector2i(6, 10), Vector2i(10, 11), Vector2i(11, 12), Vector2i(12, 13), Vector2i(13, 14),
	Vector2i(7, 15), Vector2i(15, 16), Vector2i(16, 17), Vector2i(17, 18), Vector2i(18, 19), Vector2i(19, 20), Vector2i(20, 7),
	Vector2i(8, 21), Vector2i(21, 22), Vector2i(22, 23), Vector2i(23, 24), Vector2i(24, 25), Vector2i(25, 26), Vector2i(26, 9),
]

## Fester Boden unter dieser Stelle: Beton oder schon Gelegtes, kein Gleis. INF, wo keiner ist
static func footing(site: Site, q: Vector2) -> float:
	if q.x > FROM - 0.1 and TRACKS.any(func(z: float) -> bool: return absf(q.y - z) < 1.8):
		return INF
	var at := TO * Vector3(q.x, 0, q.y)
	var y := deck(site, at)
	return y if y > 0.0 or site.plan.pads.any(func(a: Vector4) -> bool: return at.x > a.x and at.x < a.z and at.z > a.y and at.z < a.w) else INF


## Kommt man hier ohne hohe Stufe hinüber?
static func walkable(site: Site, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.2)
	var was := footing(site, a)
	for i in range(1, n + 1):
		var y := footing(site, a.lerp(b, float(i) / n))
		if was == INF or y == INF or absf(y - was) > 0.32:
			return false
		was = y
	return true


## Von diesem Punkt zu einem zufälligen Nachbarn, den man jetzt erreicht. from selbst, wenn keiner offen ist
static func stroll(site: Site, from: int, last: int) -> int:
	var next := []
	for l in LINKS:
		if l.x == from or l.y == from:
			next.append(l.y if l.x == from else l.x)
	next.shuffle()
	next.erase(last)
	if last >= 0 and last != from:
		next.append(last)                # umkehren nur, wenn es sonst nicht weitergeht
	for k: int in next:
		if walkable(site, WALKS[from], WALKS[k]):
			return k
	return from
