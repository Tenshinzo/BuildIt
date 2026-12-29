class_name Station
extends RefCounted
## Der Hauptbahnhof als Bauplan. Bisher gibt es die ersten zwei Abschnitte: Bahnsteig 1, dann Gleis 1 und Bahnsteig 2.
## Maße wie im Levelplan: x läuft an den Gleisen entlang, z quer dazu vom Lager weg, y nach oben.
## put() dreht das in die Welt, dort liegt das Lager am Kopf von Bahnsteig 1.

const TO := Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), Vector3(14, 0, 10))
const FROM := 8.0                    ## Anfang und Länge der Bahnsteige
const LONG := 60.0
const HIGH := 0.55                   ## Oberkante der Kantensteine
const TOP := 0.53                    ## und der Bodenplatten
const PLATFORMS: Array[float] = [0.0, 14.0]      ## vordere Kante, jeder ist WIDE breit
const WIDE := 6.0
const EDGES := 80                    ## so viele Kantensteine kommen je Bahnsteig vor den Bodenplatten
const TRACK := 8.0                   ## Mitte von Gleis 1
const GAP := Vector2(11.0, 17.0)     ## hier fehlt das Geländer, davor liegen die Stufen
const RAIL := 2.6                    ## Länge eines Gleisstücks, so lang wie ein Stahlträger aus dem Regal
const SLEEPERS := 69
const EFFORT: Array[float] = [0.55, 0.80]        ## Arbeit je Abschnitt, mit WAGES zusammen aus der Zeitrechnung im Levelplan
const WAGES: Array[float] = [0.20, 0.26]

const CAR_FROM := 10.2               ## Mitte der Draisine an den beiden Enden von Gleis 1
const CAR_TO := 65.8
const CAR_DECK := 0.94
const CAR_SPEED := 8.0

var plan: Plan
var _stage := 0
var _bays := 0                       ## erste Nummer der Bereiche dieses Abschnitts
var _tops: Array = []


static func fill(p: Plan) -> void:
	var s := Station.new()
	s.plan = p
	p.title = "station"
	p.stages = ["Platform 1", "Track 1 & platform 2"]
	p.areas = ["Platform 1", "Railing, roofs & benches", "Track 1", "Platform 2", "Roofs & benches"]
	p.levels = [{"name": "Station", "from": -1.0, "to": 30.0}]
	p.wages = WAGES
	p.hidden = ["ma", "vh"]            # Aufzüge hängen am Gerüst, das gibt es hier nicht
	p.center = TO * Vector3(38, 0, 10)
	p.middle = Vector2(-14, 1)
	p.radius = 64.0
	p.spot = Vector4(-24, -7, 30, 17)
	s._platform(0, 0)
	s._railing()
	for x: float in [14.0, 44.0]:
		s._canopy(x, 2.2, 3, 1)
	s._benches(1.3, [20.0, 32.0, 38.0, 58.0], 1)
	s._stage = 1
	s._track(2)
	s._platform(1, 3)
	for x: float in [14.0, 42.0]:
		s._canopy(x, 17.0, 4, 4)
	s._benches(17.0, [34.0, 38.0, 63.0], 4)


func _put(label: String, area: int, shape: StringName, size: Vector3, at: Vector3, material: StringName, steps: Array, need: Array = []) -> Plan.Part:
	var work := steps.map(func(s: Array) -> Array: return [s[0], s[1] * EFFORT[_stage] if s[0] != Plan.PLACE else s[1]])
	var p := plan._add(label, _stage, shape, size, TO * at, material, work, need, TO.basis)
	p.area = area
	p.high = 0
	p.late = _stage > 0
	p.shy = shape != &"stone" and shape != &"paving"
	return p


## Kantensteine an beiden Seiten, dazwischen drei Reihen Bodenplatten. deck() verlässt sich auf diese Reihenfolge.
func _platform(nr: int, area: int) -> void:
	var z: float = PLATFORMS[nr]
	var edges: Array[Plan.Part] = []
	_tops = []
	for k in EDGES / 2:
		for side: float in [0.3, WIDE - 0.3]:
			edges.append(_put("Edge stone", area, &"stone", Vector3(1.48, HIGH, 0.60), Vector3(FROM + 0.75 + k * 1.5, HIGH * 0.5, z + side), &"stone", [[Plan.HAMMER, 14]]))
	for k in 30:
		var row: Array[Plan.Part] = []
		for r: int in [0, 2, 1]:       # die mittlere zuletzt, wenn beide Nachbarn liegen
			var x := FROM + 1.0 + k * 2.0
			var need := []
			if r != 1:
				need = edges.filter(func(e: Plan.Part) -> bool: return e.id % 2 == (edges[0].id + r / 2) % 2 and absf((TO.affine_inverse() * e.xform.origin).x - x) < 1.6)
			var cut := k % 3 == 0
			var p := _put("Paving slab", area, &"paving", Vector3(1.985, TOP, 1.585), Vector3(x, TOP * 0.5, z + 1.4 + r * 1.6), &"stone", [[Plan.HAMMER, 16], [Plan.SAW, 8]] if cut else [[Plan.HAMMER, 16]], need)
			if cut:
				plan._long_cut(p, Vector3(-0.92, TOP * 0.5 + 0.001, 0.26), Vector3(0.92, TOP * 0.5 + 0.001, 0.26), Vector3.BACK)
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
		_put("Step", 0, &"stone", Vector3(1.48, 0.28, 0.55), Vector3(GAP.x + 0.75 + k * 1.5, 0.14, -0.29), &"stone", [[Plan.HAMMER, 12]])
	for k in 20:
		var x := FROM + 1.5 + k * 3.0
		if x > GAP.x and x < GAP.y:
			continue
		var on := plan.parts.filter(func(e: Plan.Part) -> bool:
			var q := TO.affine_inverse() * e.xform.origin
			return e.label == "Edge stone" and q.z < 1.0 and absf(q.x - x) < 2.0)
		var p := _put("Railing", 1, &"railing", Vector3(2.96, 1.0, 0.10), Vector3(x, HIGH + 0.5, 0.14), &"oak", [[Plan.SAW, 14], [Plan.SCREW, 16]], on)
		plan._long_cut(p, Vector3(-1.38, 0.501, 0.02), Vector3(1.38, 0.501, 0.02), Vector3.BACK)
		for e: float in [-1.40, 0.0, 1.40]:
			plan._bracket(p, Vector3(e, -0.38, 0.05), Vector3.BACK, Vector3.UP, 0.18, 2, 0.07)


## Holzdach auf einer Reihe Pfosten. bays: Felder von 4 m
func _canopy(from: float, z: float, bays: int, area: int) -> void:
	var beams: Array[Plan.Part] = []
	for i in bays + 1:
		var at := Vector3(from + i * 4.0, 0, z)
		var post := _put("Roof post", area, &"prop", Vector3(0.22, 2.90, 0.22), at + Vector3(0, TOP + 1.45, 0), &"oak", [[Plan.SAW, 12], [Plan.SCREW, 12]], _under(at, 0.2))
		plan._cross_cut(post, Vector3.UP, 0.16)
		for s: float in [-1.0, 1.0]:
			plan._bracket(post, Vector3(s * 0.11, -1.30, 0), Vector3(s, 0, 0), Vector3.UP, 0.24, 2, 0.12)
		var beam := _put("Roof beam", area, &"beam", Vector3(0.18, 0.22, 4.40), at + Vector3(0, TOP + 3.01, 0), &"oak", [[Plan.SAW, 20], [Plan.SCREW, 12]], [post])
		plan._cross_cut(beam, Vector3.BACK if i % 2 else Vector3.FORWARD, 0.20)
		for s: float in [-1.0, 1.0]:
			plan._bracket(beam, Vector3(s * 0.09, -0.04, 0), Vector3(s, 0, 0), Vector3.BACK, 0.34, 2, 0.10)
		beam.high = 1
		beams.append(beam)
	for i in bays:
		for k in 4:
			var b := _put("Roof board", area, &"planks", Vector3(3.86, 0.06, 1.10), Vector3(from + 2.0 + i * 4.0, TOP + 3.15, z - 1.665 + k * 1.11), &"oak", [[Plan.SAW, 12], [Plan.SCREW, 12]], [beams[i], beams[i + 1]])
			plan._long_cut(b, Vector3(-1.45, -0.031, 0.46), Vector3(1.45, -0.031, 0.46), Vector3.BACK, Vector3.DOWN)      # von unten, die Enden liegen auf den Balken
			for e: float in [-1.0, 1.0]:
				plan._bracket(b, Vector3(e * 1.76, -0.03, 0), Vector3.DOWN, Vector3.BACK, 0.60, 2, 0.08)
			b.high = 2


func _benches(z: float, xs: Array, area: int) -> void:
	for x: float in xs:
		var at := Vector3(x, TOP, z)
		var frame := _put("Bench frame", area, &"benchframe", Vector3(1.80, 0.42, 0.45), at + Vector3(0, 0.21, 0), &"oak", [[Plan.SAW, 10], [Plan.SCREW, 12]], _under(at, 0.9))
		plan._long_cut(frame, Vector3(-0.80, 0.211, 0.18), Vector3(0.80, 0.211, 0.18), Vector3.BACK)
		for e: float in [-0.70, 0.70]:
			plan._bracket(frame, Vector3(e, -0.10, 0.225), Vector3.BACK, Vector3.UP, 0.16, 2, 0.06)
		var seat := _put("Bench seat", area, &"benchseat", Vector3(2.0, 0.55, 0.52), at + Vector3(0, 0.42 + 0.275, 0), &"oak", [[Plan.SAW, 10], [Plan.SCREW, 12]], [frame])
		plan._long_cut(seat, Vector3(-0.90, -0.224, 0.20), Vector3(0.90, -0.224, 0.20), Vector3.BACK)
		for e: float in [-0.70, 0.0, 0.70]:
			for w: float in [-0.05, 0.13]:
				seat.screws.append(Plan._screw_at(Vector3(e, -0.225, w), Vector3.UP))


## Schotter, Schwellen und Gleisstücke. Ein Stück trägt man als Stahlträger heran, es liegt dann auf drei Schwellen.
func _track(area: int) -> void:
	var beds: Array[Plan.Part] = []
	for k in 20:
		beds.append(_put("Ballast bed", area, &"gravel", Vector3(2.98, 0.20, 3.20), Vector3(FROM + 1.5 + k * 3.0, 0.10, TRACK), &"gravel", [[Plan.HAMMER, 18]]))
		beds[-1].shy = false
	var sleepers: Array[Plan.Part] = []
	for k in SLEEPERS:
		var x := FROM + (k + 0.5) * RAIL / 3.0
		var s := _put("Sleeper", area, &"beam", Vector3(0.28, 0.18, 2.50), Vector3(x, 0.27, TRACK), &"oak", [[Plan.SAW, 8], [Plan.SCREW, 8]], beds.filter(func(b: Plan.Part) -> bool: return absf((TO.affine_inverse() * b.xform.origin).x - x) < 1.64))
		plan._cross_cut(s, Vector3.BACK if k % 2 else Vector3.FORWARD, 0.20)
		for e: float in [-0.72, 0.72]:
			plan._bracket(s, Vector3(0, 0.09, e), Vector3.UP, Vector3.BACK, 0.36, 2, 0.16)
		sleepers.append(s)
	for k in SLEEPERS / 3:
		var r := _put("Track section", area, &"rails", Vector3(RAIL - 0.006, 0.16, 1.54), Vector3(FROM + (k + 0.5) * RAIL, 0.45, TRACK), &"steel", [[Plan.PLACE, 1], [Plan.SCREW, 16]], sleepers.slice(k * 3, k * 3 + 3))
		for x: float in [-RAIL / 3.0, RAIL / 3.0]:
			for e: float in [-1.0, 1.0]:
				plan._bracket(r, Vector3(x, -0.07, e * 0.60), Vector3.UP, Vector3.BACK, 0.12, 2, 0.14)


# --- Für Robos, Draisine und Anzeige ---

## Höhe des Bodens an dieser Stelle der Welt, nur aus Teilen, die schon liegen
static func deck(site: Site, at: Vector3) -> float:
	var q := TO.affine_inverse() * at
	if q.z > -0.57 and q.z <= 0.0 and q.x > GAP.x and q.x < GAP.y:
		return 0.28 if site.is_done(EDGES + 90 + int((q.x - GAP.x) / 1.5)) else 0.0
	if q.x <= FROM or q.x >= FROM + LONG:
		return 0.0
	for nr in PLATFORMS.size():
		var z: float = q.z - PLATFORMS[nr]
		if z < 0.0 or z > WIDE:
			continue
		var id: int = [0, site.plan.first("Edge stone", 1)][nr]
		if z < 0.6 or z > WIDE - 0.6:
			id += int((q.x - FROM) / 1.5) * 2 + int(z > 3.0)
			return HIGH if site.is_done(id) else 0.0
		id += EDGES + int((q.x - FROM) / 2.0) * 3 + [0, 2, 1][clampi(int((z - 0.6) / 1.6), 0, 2)]
		return TOP if site.is_done(id) else 0.0
	return 0.20 if absf(q.z - TRACK) < 1.6 and site.is_done(site.plan.first("Ballast bed", 1) + int((q.x - FROM) / 3.0)) else 0.0


## Wo ein Robo steht, wenn er an diesem Teil arbeitet
static func spot(site: Site, p: Plan.Part) -> Vector3:
	var o := p.xform.origin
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


## Weg zu Fuß: über die Stufen durch die Lücke im Geländer, sonst geradeaus und über die Kanten
static func route(site: Site, from: Vector3, to: Vector3) -> PackedVector3Array:
	var inv := TO.affine_inverse()
	var a := inv * from
	var b := inv * to
	var pass_by := [from]
	var along := func(q: Vector3) -> bool: return q.x > FROM and q.x < FROM + LONG
	if (a.z < 0.1) != (b.z < 0.1) and (along.call(a) or along.call(b)):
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


## Ist Gleis 1 fertig, fährt die Draisine.
static func car_ready(site: Site) -> bool:
	if site.plan.kind != Plan.STATION:
		return false
	if site.stage > 1:
		return true
	var first := site.plan.first("Track section", 1)
	for i in SLEEPERS / 3:
		if not site.is_done(first + i):
			return false
	return true


## Mitte der Draisine auf Schienenhöhe
static func car_at(far: bool) -> Vector3:
	return TO * Vector3(CAR_TO if far else CAR_FROM, 0, TRACK)


## Wo Besucher gern stehen
static func views() -> Array:
	return [TO * Vector3(5, 0, 3), TO * Vector3(5.5, 0, 10), TO * Vector3(20, 0, -2.2), TO * Vector3(11.5, 0, -4.5), TO * Vector3(30, 0, -3.0), TO * Vector3(4.6, 0, 17)]
