class_name Freight
extends RefCounted
## Deko mit dem Zug: Bestellt wird an einem Platzhalter im Bahnhof. Je Stück kommt ein Zug an ein freies Gleis und bleibt stehen,
## bis jemand das Stück vom Wagen nimmt. Danach trägt man es zu einem Platzhalter.
## Sie kostet nichts, damit niemand ohne Muttern festsitzt.
## Reiner Stand ohne Bild wie Field, zu dem er gehört. Gerechnet wird beim Host, gezeigt von railway.gd.

enum { WAITING, RIDING, LOOSE, PLACED }      ## wartet auf einen Zug, steht auf dem Wagen, steht oder wird getragen, steht am Ziel

## Platzhalter: Stelle im Levelplan, Blickrichtung, was hinpasst, und das Bauteil darunter (Bezeichnung und das wievielte)
const SPOTS: Array[Dictionary] = [
	{"kind": Decor.STATUE, "on": ["Pedestal", 0]}, {"kind": Decor.STATUE, "on": ["Pedestal", 1]}, {"kind": Decor.STATUE, "on": ["Pedestal", 2]}, {"kind": Decor.STATUE, "on": ["Pedestal", 3]},
	{"kind": Decor.FLOOR_, "at": Vector3(-12.75, 0, 12.05)}, {"kind": Decor.FLOOR_, "at": Vector3(-1.25, 0, 12.05)}, {"kind": Decor.FLOOR_, "at": Vector3(-12.75, 0, 21.95)}, {"kind": Decor.FLOOR_, "at": Vector3(-1.25, 0, 21.95)},
	{"kind": Decor.FLOOR_, "at": Vector3(-1.25, 0, 10.45)}, {"kind": Decor.FLOOR_, "at": Vector3(-12.75, 0, 23.6)},
	{"kind": Decor.SMALL, "on": ["Table top", 0]}, {"kind": Decor.SMALL, "on": ["Table top", 1]}, {"kind": Decor.SMALL, "on": ["Counter top", 0], "aside": -0.25},
	{"kind": Decor.HANGING, "at": Vector3(-10.0, 0, 17.0)},
]

# Fahrplan in Sekunden, seit der Zug losfährt
const ARRIVE := 15.0
const LEAVE := ARRIVE + 2.0
const END := LEAVE + 14.0
const AWAY := 170.0                  ## von so weit kommt er
const STOP := 15.6                   ## Mitte der Lok am Bahnsteig, x im Levelplan
const WAGON := 6.4                   ## so weit dahinter ist die Mitte des Wagens
const RAILS := 0.53                  ## Oberkante der Schienen
## Gleise, an denen Züge halten: Mitte z und z der Stelle auf dem Bahnsteig daneben.
const TRACKS: Array[Vector2] = [Vector2(Station.TRACKS[0], 4.9), Vector2(Station.TRACKS[1], 15.1), Vector2(Station.TRACKS[2], 18.9), Vector2(Station.TRACKS[3], 29.1)]

var field: Field:
	get: return _field.get_ref()
var _field: WeakRef
var pieces := {}                     ## Nummer -> {item, state, spot: wofür bestellt oder wo es steht, by, at}
var trains := {}                     ## Gleis -> {piece, t}
var _next := 1


func _init(f: Field) -> void:
	_field = weakref(f)


# --- Abfragen ---

## Erst wenn das Empfangsgebäude steht
func open() -> bool:
	return field.site.plan.kind == Plan.STATION and field.site.stage >= Station.ROOFED


static func _support(plan: Plan, spot: int) -> int:
	if not SPOTS[spot].has("on"):
		return -1
	var on: Array = SPOTS[spot].on
	var n := 0
	for p in plan.parts:
		if p.label == on[0]:
			if n == on[1]:
				return p.id
			n += 1
	return -1


## Wo ein Stück an diesem Platzhalter steht, in der Welt
static func spot_at(plan: Plan, spot: int) -> Transform3D:
	var id := _support(plan, spot)
	if id >= 0:
		var p := plan.parts[id]
		return Transform3D(p.xform.basis, p.xform * Vector3(p.size.x * SPOTS[spot].get("aside", 0.0), p.size.y * 0.5, 0))
	var at: Vector3 = SPOTS[spot].at
	var to := Vector3(-7.0 - at.x, 0, 17.0 - at.z).normalized()          # schaut in den Saal
	if absf(at.z - 17.0) < 0.1:
		to = Vector3.RIGHT
	elif absf(at.z - 17.0) > 6.0:
		to = Vector3(signf(-7.0 - at.x), 0, signf(at.z - 17.0)).normalized()
	return Station.TO * Transform3D(Basis.looking_at(-to), Vector3(at.x, Station.TOP, at.z))


## Gibt es den Platzhalter schon? Der Sockel oder Tisch darunter muss stehen.
func ready(spot: int) -> bool:
	if not open() or spot < 0 or spot >= SPOTS.size():
		return false
	var id := _support(field.site.plan, spot)
	return id < 0 or field.site.is_done(id)


## Das Stück, das hier steht oder für hier bestellt ist, sonst -1
func at_spot(spot: int) -> int:
	for id: int in pieces:
		if pieces[id].spot == spot:
			return id
	return -1


static func choices(spot: int) -> Array:
	return range(Decor.LIST.size()).filter(func(i: int) -> bool: return SPOTS[spot].kind in Decor.LIST[i].fits)


## Was dieser Spieler trägt, sonst -1
func carried(pid: int) -> int:
	for id: int in pieces:
		if pieces[id].state == LOOSE and pieces[id].by == pid:
			return id
	return -1


## Trägt er etwas Großes über dem Kopf?
func aloft(pid: int) -> bool:
	var id := carried(pid)
	return id >= 0 and Decor.overhead(pieces[id].item)


## Hängt das Stück schon unter der Decke? Dort bleibt es.
func hangs(id: int) -> bool:
	return pieces[id].state == PLACED and SPOTS[pieces[id].spot].kind == Decor.HANGING


## Kann das Stück hier abgestellt werden? Ist hier ein anderes bestellt, aber noch nicht da, tauschen beide den Platz.
func takes(spot: int, id: int) -> bool:
	if not ready(spot) or not pieces.has(id) or SPOTS[spot].kind not in Decor.LIST[pieces[id].item].fits:
		return false
	var other := at_spot(spot)
	return other < 0 or other == id or pieces[other].state != PLACED and SPOTS[pieces[id].spot].kind in Decor.LIST[pieces[other].item].fits


## Züge halten nur, wo Gleis und Bahnsteig fertig sind und die Draisine weg ist.
func usable(track: int) -> bool:
	return open() and Station.track_done(field.site, track) and Station.platform_done(field.site, Station.SERVED[track]) and field.car_track() != track


## Wo die Lok zu dieser Zeit steht, x im Levelplan
static func engine_at(t: float) -> float:
	var u := 0.0
	if t < ARRIVE:
		u = 1.0 - clampf(t / ARRIVE, 0.0, 1.0)
	elif t > LEAVE:
		u = clampf((t - LEAVE) / (END - LEAVE), 0.0, 1.0)
	return STOP + AWAY * u * u


static func rolling(t: float) -> bool:
	return t < ARRIVE or t > LEAVE


## Der Zug in der Welt, vorn ist die Lok. Er fährt nach -z.
static func train_at(track: int, t: float) -> Transform3D:
	return Station.TO * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(engine_at(t), RAILS, TRACKS[track].x))


## Stelle auf dem Bahnsteig neben dem Wagen
static func beside(track: int) -> Transform3D:
	return Transform3D(Basis(), Station.TO * Vector3(STOP + WAGON, Station.TOP, TRACKS[track].y))


# --- Bestellen, nehmen, hinstellen ---

func order_deco(pid: int, spot: int, item: int) -> bool:
	var site := field.site
	if not ready(spot) or at_spot(spot) >= 0 or item not in choices(spot):
		return false
	if site.remote.is_valid():
		site.remote.call(&"order_deco", [spot, item])
		return true
	pieces[_next] = {"item": item, "state": WAITING, "spot": spot, "by": 0, "at": beside(0)}
	_next += 1
	field.changed.emit()
	return true


## Vom Wagen, vom Boden oder von seinem Platz nehmen
func take_deco(pid: int, id: int) -> bool:
	var site := field.site
	if site.busy(pid) or not pieces.has(id) or pieces[id].by != 0 or pieces[id].state == WAITING or hangs(id):
		return false
	var q: Dictionary = pieces[id]
	var track := _track_of(id)
	if q.state == RIDING and (track < 0 or trains[track].t < ARRIVE):
		return false
	if site.remote.is_valid():
		site.remote.call(&"take_deco", [id])
		return true
	if q.state == RIDING:
		q.at = beside(track)         # dort steht es, falls der Träger verschwindet
	q.state = LOOSE
	q.by = pid
	field.changed.emit()
	return true


func put_deco(pid: int, spot: int) -> bool:
	var id := carried(pid)
	if id < 0 or not takes(spot, id):
		return false
	if field.site.remote.is_valid():
		field.site.remote.call(&"put_deco", [spot])
		return true
	var other := at_spot(spot)
	if other >= 0 and other != id:
		pieces[other].spot = pieces[id].spot
	pieces[id].merge({"spot": spot, "state": PLACED, "by": 0, "at": spot_at(field.site.plan, spot)}, true)
	field.changed.emit()
	return true


func drop_deco(pid: int, at: Transform3D) -> bool:
	var id := carried(pid)
	if id < 0 or not at.is_finite() or not Field._sane(at.origin):
		return false
	if field.site.remote.is_valid():
		field.site.remote.call(&"drop_deco", [at])
		return true
	pieces[id].by = 0
	pieces[id].at = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), off_track(at.origin))
	field.changed.emit()
	return true


func _track_of(id: int) -> int:
	for k: int in trains:
		if trains[k].piece == id:
			return k
	return -1


## Nichts bleibt auf einem Gleis liegen: Es kommt daneben auf den Bahnsteig.
static func off_track(at: Vector3) -> Vector3:
	var q := Station.TO.affine_inverse() * at
	for k in TRACKS:
		if absf(q.z - k.x) < 2.0 and q.x > Station.FROM - 2.0:
			q = Vector3(clampf(q.x, Station.FROM + 1.0, Station.FROM + Station.LONG - 1.0), Station.TOP, k.y)
	return Station.TO * q


# --- Zeit ---

func tick(delta: float) -> void:
	var host := not field.site.remote.is_valid()
	for k: int in trains.keys():
		var t: Dictionary = trains[k]
		var stays: bool = pieces.has(t.piece) and pieces[t.piece].state == RIDING
		t.t = minf(t.t + delta, ARRIVE) if stays else maxf(t.t, ARRIVE) + delta
		if t.t >= END and host:
			trains.erase(k)
			field.changed.emit()
	if not host:
		return
	for k in TRACKS.size():
		if trains.has(k) or not usable(k):
			continue
		for id: int in pieces:
			if pieces[id].state == WAITING:
				pieces[id].state = RIDING
				trains[k] = {"piece": id, "t": 0.0}
				_sweep()
				field.changed.emit()
				break


## Kisten, Lampen und Wagen, die noch auf dem Gleis stehen, macht der Zug nicht platt.
func _sweep() -> void:
	for id: int in field.things:
		var q: Dictionary = field.things[id]
		if q.by == 0 and q.kind != Field.CAR:
			q.at.origin = off_track(q.at.origin)
	for id: int in pieces:
		if pieces[id].state == LOOSE and pieces[id].by == 0:
			pieces[id].at.origin = off_track(pieces[id].at.origin)
	for id: int in field.site.panes:
		var q: Dictionary = field.site.panes[id]
		if q.by == 0:
			var to := off_track(q.at.origin)
			if to != q.at.origin:
				q.at.origin = to
				field.site.pane_changed.emit(id)


# --- Spielstand und Netz ---

func pack() -> Array:
	var a := []
	for id: int in pieces:
		var q: Dictionary = pieces[id]
		var o: Vector3 = q.at.origin
		a.append([id, q.item, q.state, q.spot, q.by, o.x, o.y, o.z, q.at.basis.get_euler().y])
	var b := []
	for k: int in trains:
		b.append([k, trains[k].piece, trains[k].t])
	return [a, b]


## live: vom Host. Aus einem Spielstand trägt niemand mehr etwas, und jeder Zug hat seine Ladung oder fährt ab.
func unpack(a: Variant, live: bool) -> void:
	var before := trains
	pieces = {}
	trains = {}
	if not (a is Array and a.size() == 2 and a[0] is Array and a[1] is Array):
		return
	for q: Variant in a[0]:
		if not (q is Array and q.size() == 9 and q.all(func(v: Variant) -> bool: return (v is float or v is int) and is_finite(v))):
			continue
		var id := int(q[0])
		var spot := int(q[3])
		if id < 1 or pieces.has(id) or int(q[1]) < 0 or int(q[1]) >= Decor.LIST.size() or int(q[2]) < 0 or int(q[2]) > PLACED or spot < 0 or spot >= SPOTS.size() or at_spot(spot) >= 0:
			continue
		var at := Vector3(q[5], q[6], q[7])
		pieces[id] = {"item": int(q[1]), "state": int(q[2]), "spot": spot, "by": int(q[4]) if live else 0, "at": Transform3D(Basis(Vector3.UP, float(q[8])), at if Field._sane(at) else beside(0).origin)}
		if pieces[id].state == PLACED:
			pieces[id].at = spot_at(field.site.plan, spot)
		_next = maxi(_next, id + 1)
	for q: Variant in a[1]:
		if q is Array and q.size() == 3 and q.all(func(v: Variant) -> bool: return (v is float or v is int) and is_finite(v)) and int(q[0]) >= 0 and int(q[0]) < TRACKS.size():
			var k := int(q[0])
			var t := clampf(float(q[2]), 0.0, END)
			if live and before.has(k) and before[k].piece == int(q[1]) and absf(before[k].t - t) < 1.0:
				t = before[k].t                  # die eigene Uhr läuft glatt weiter
			trains[k] = {"piece": int(q[1]), "t": t}
	for id: int in pieces:
		if pieces[id].state == RIDING and _track_of(id) < 0:
			pieces[id].state = WAITING
	for k: int in trains:
		if t_leaving(k):
			trains[k].t = maxf(trains[k].t, ARRIVE)


func t_leaving(k: int) -> bool:
	return not pieces.has(trains[k].piece) or pieces[trains[k].piece].state != RIDING
