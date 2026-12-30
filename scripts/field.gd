class_name Field
extends RefCounted
## Alles, was auf der Baustelle steht oder sich selbst bewegt: Kisten, Lampen, Seilrutsche, Aufzüge, Robos und Drohnen.
## Wie Site ohne Szene und ohne Bild. Beim Host rechnet tick(), Gäste bekommen den Stand über unpack() und
## lassen nur die Zeit weiterlaufen, damit sich alles glatt bewegt. Gezeigt wird es von gear.gd.

signal changed                                 ## etwas steht anders als vorher

const CRATE := 0
const _BARROW := 1             ## Schubkarre aus Spielständen bis Version 0.3.1
const LAMP := 2
const MAST := 3
const CART := 4                ## Stahlwagen, bag ist hier [Träger, Platten, Scheiben]
const CART_ROOM := 6
const CAR := 5                 ## Kiste auf der Draisine am Bahnhof, fährt auf Gleis 1 hin und her, solange dessen Bahnsteig noch nicht fertig ist
const CRANE := Vector3(-9.0, 0, 25.0)          ## Fuß des Krans, neben dem Lager
const CRANE_FAR := 38.0        ## so weit reicht er mindestens, siehe crane_far()
const CRANE_PILE := 4          ## so viele Stücke dürfen an der Stelle warten
const CRANE_NEED := 12.0       ## nur Bauteile in diesem Umkreis der Stelle beliefert er. Von der Mitte eines Bahnsteigdachs reicht das bis an beide Enden
const CRANE_SAME := 2.0        ## eine neue Markierung so nah an der alten entfernt sie
const BOT_SPEED := 2.6
const BOT_LOAD := 10                           ## Stücke Material je Gang zum Lager
const BOT_LOADING := 1.5
const BESIDE := 0.75                           ## so weit steht ein Robo von der Kiste weg
const BOT_HOME := Vector3(-1.2, 0, 20.6)
const DRONE_OUT := 5.0                         ## Sekunden vom Lager zum Ziel
const DRONE_LOAD := 20
const DRONE_PAUSE := 45.0
const MIXED := -1                              ## Ladung für eine Kiste: Was fehlt, zeigt sich erst beim Abladen
const ZIP_LONG := 45.0
const LIFT_X := 3.67                           ## Aufzüge an den hinteren Enden der beiden Gerüste
const LIFT_Z := -3.78
const DECK := 1.925                            ## Höhe des Gerüsts
const RING := Rect2(-5.1, -5.4, 10.2, 11.8)    ## auf diesem Weg laufen Robos ums Haus (x, z)

enum { IDLE, FETCH, GO, WORK }

var site: Site:                  ## schwach gehalten, sonst hielten sich beide gegenseitig am Leben
	get: return _site.get_ref()
var _site: WeakRef
var things := {}                 ## Nummer -> {kind, by: wer sie trägt, sonst 0, at: Transform3D, bag: [3], auto: Drohnen füllen nach}
var zip: Array[Vector3] = []     ## beide Enden der Seilrutsche, oder leer
var lifts := [false, false]      ## links und rechts: soll oben sein?
var doors := [false, false]      ## Tore des Bahnhofs, vorn und hinten: zu?
var bots := {}                   ## Kennung -> {own, act, nr, state, path, t, part, load, step, from: Kiste, aus der er holt, oder -1}
var orders := {}                 ## Spieler -> Stelle, an der seine Robos zuerst arbeiten
var crane := {}                  ## leer oder {at: markierte Stelle, t: seit der letzten Lieferung, kind: was gerade am Haken hängt, sonst -1}
var maps := {}                   ## Spieler -> wo seine Karte ausgerollt liegt
var drones := {}                 ## Nummer -> {to: Spieler, thing: Nummer oder -1, material oder MIXED, count, t}
var riding := Callable()         ## beim Host: steht gerade jemand auf der Draisine?
var _next := 1
var _roster := 0.0
var _refill := 0.0
var freight := Freight.new(self) ## Deko und die Züge, die sie bringen
var _waits := PackedInt32Array()  ## je Bauteil: wie viele andere darauf warten


func _init(s: Site) -> void:
	_site = weakref(s)


# --- Abfragen ---

func count(kind: int) -> int:
	var n := 0
	for id: int in things:
		n += int(things[id].kind == kind)
	return n


## Der Bauplan wurde ausgetauscht.
func forget_plan() -> void:
	_waits.clear()


func most(kind: int) -> int:
	match kind:
		CRATE: return 0 if not site.shared.has("vk") else (3 if site.shared.has("vb") else 1)
		LAMP: return 3 if site.shared.has("ia") else 0
		CART: return int(site.shared.has("wl"))
	return int(site.shared.has("im"))


func room(id: int) -> int:
	if things[id].kind == CAR:
		return 180
	return 100 if site.shared.has("vb") else 60


func load_of(id: int) -> int:
	var b: Array = things[id].bag
	return b[0] + b[1] + b[2]


## Den Stahlwagen, den dieser Spieler gerade schiebt, sonst -1
func pushing(pid: int) -> int:
	return _held(pid, CART)


## Getragene Kiste oder geschobener Wagen, sonst -1
func hands(pid: int) -> int:
	return maxi(hauling(pid), pushing(pid))


## Die Kiste, die dieser Spieler gerade trägt, sonst -1
func hauling(pid: int) -> int:
	return _held(pid, CRATE)


func _held(pid: int, kind: int) -> int:
	for id: int in things:
		if things[id].by == pid and things[id].kind == kind:
			return id
	return -1


func lift_ready() -> bool:
	return site.shared.has("ma") and site.scaffold()


# --- Hinstellen und beladen ---

## Kiste, Lampe oder Mast abstellen. Ist keine übrig, wandert die älteste Lampe oder eine leere Kiste.
func place(pid: int, kind: int, at: Transform3D) -> bool:
	if kind not in [CRATE, LAMP, MAST, CART] or most(kind) == 0 or not _sane(at.origin) or not at.is_finite():
		return false
	var old := -1
	if count(kind) >= most(kind):
		for id: int in things:
			if things[id].kind == kind and (kind not in [CRATE, CART] or load_of(id) == 0 and things[id].by == 0):
				old = id
				break
		if old < 0:
			return false
	if site.remote.is_valid():
		site.remote.call(&"place", [kind, at])
		return true
	things.erase(old)
	_put(kind, at)
	_ride_up(_next - 1)
	changed.emit()
	return true


func _put(kind: int, at: Transform3D) -> void:
	things[_next] = {"kind": kind, "by": 0, "at": at.orthonormalized(), "bag": [0, 0, 0], "auto": true}
	_next += 1


static func _sane(at: Vector3) -> bool:
	return at.is_finite() and at.length() < 200.0


## Kiste samt Inhalt tragen
func grab(pid: int, id: int) -> bool:
	if site.busy(pid) or not things.has(id) or things[id].kind not in [CRATE, CART] or things[id].by != 0:
		return false
	if site.remote.is_valid():
		site.remote.call(&"grab", [id])
		return true
	things[id].by = pid
	changed.emit()
	return true


func let_go(pid: int, at: Transform3D) -> bool:
	var id := hands(pid)
	if id < 0 or not at.is_finite() or not _sane(at.origin):
		return false
	if site.remote.is_valid():
		site.remote.call(&"let_go", [at])
		return true
	things[id].by = 0
	things[id].at = at.orthonormalized()
	_ride_up(id)
	changed.emit()
	return true


# --- Stahlwagen ---

## Was man vom Wagen bekommt, wenn man auf diese Art zeigt: dieselbe, sonst irgendetwas anderes, das daraufliegt. -1 ist leer.
func on_cart(id: int, kind: int) -> int:
	if not things.has(id) or things[id].kind != CART:
		return -1
	var bag: Array = things[id].bag
	for k: int in [kind, Site.BEAM, Site.PLATE]:
		if bag[k - 1] > 0:
			return k
	return -1


## Was man trägt auf den Wagen legen
func stow(pid: int, id: int) -> bool:
	var kind := site.holds(pid)
	if kind < Site.BEAM or not things.has(id) or things[id].kind != CART or load_of(id) >= CART_ROOM:
		return false
	if site.remote.is_valid():
		site.remote.call(&"stow", [id])
		return true
	things[id].bag[kind - 1] += 1
	site._use_up(site.carrying(pid))
	changed.emit()
	return true


func unstow(pid: int, id: int, kind: int) -> bool:
	if kind not in [Site.BEAM, Site.PLATE] or not things.has(id) or things[id].kind != CART or things[id].bag[kind - 1] <= 0 or not site.can_hold(pid, kind):
		return false
	if site.remote.is_valid():
		site.remote.call(&"unstow", [id, kind])
		return true
	things[id].bag[kind - 1] -= 1
	site.hand(pid, kind)
	changed.emit()
	return true


## Wer den Wagen schiebt, lädt am Gestell gleich auf (count 1) oder legt zurück (count -1).
func rack_cart(pid: int, kind: int, count: int) -> bool:
	var id := pushing(pid)
	if id < 0 or kind not in [Site.BEAM, Site.PLATE] or absi(count) != 1:
		return false
	if load_of(id) >= CART_ROOM if count > 0 else things[id].bag[kind - 1] <= 0:
		return false
	if site.remote.is_valid():
		site.remote.call(&"rack_cart", [kind, count])
		return true
	things[id].bag[kind - 1] += count
	changed.emit()
	return true


# --- Kran ---

## So weit reicht der Kran auf dieser Baustelle: bis zum letzten Glas- oder Stahlteil und noch etwas dahinter, wo man die Stelle markiert.
## Kommen Bauteile dazu, wächst er mit.
func crane_far() -> float:
	if _reach_plan != site.plan:
		_reach_plan = site.plan
		_reach = CRANE_FAR
		for p in site.plan.parts:
			if p.steps.any(func(q: Dictionary) -> bool: return q.act == Plan.PLACE):
				_reach = maxf(_reach, ceilf(Vector2(p.xform.origin.x - CRANE.x, p.xform.origin.z - CRANE.z).length() + CRANE_NEED + 2.0))
	return _reach

var _reach := CRANE_FAR
var _reach_plan: Plan


## Meint diese Stelle die schon markierte?
func near_crane(at: Vector3) -> bool:
	return not crane.is_empty() and at.distance_to(crane.at.origin) < CRANE_SAME


func set_crane(_pid: int, at: Transform3D) -> bool:
	if not site.shared.has("wk") or not at.is_finite() or not _sane(at.origin) or Vector2(at.origin.x - CRANE.x, at.origin.z - CRANE.z).length() > crane_far():
		return false
	if site.remote.is_valid():
		site.remote.call(&"set_crane", [at])
		return true
	if near_crane(at.origin):
		crane = {}
		_crane_rest = true
	elif crane.is_empty():
		crane = {"at": at.orthonormalized(), "t": 0.0 if _crane_rest else crane_every() - crane_work(), "kind": -1}
	else:
		crane.at = at.orthonormalized()
	_crane_look = 0.0
	changed.emit()
	return true


var _crane_rest := false        ## nur die allererste Lieferung kommt sofort

func crane_every() -> float:
	return 12.0 if site.shared.has("wc") else 20.0


## So lange ist er davon mit der Last unterwegs
func crane_work() -> float:
	return crane_every() * 0.55


## Der Kran bringt nur, was sich rund um die Stelle gleich einsetzen lässt. Sonst wartet er, siehe crane_waits().
func _lift(delta: float) -> void:
	if crane.is_empty() or not site.shared.has("wk"):
		return
	var start := crane_every() - crane_work()
	if crane.kind < 0 and crane.t + delta >= start:
		crane.t = start
		_crane_look -= delta
		if site.remote.is_valid() or _crane_look > 0.0:
			return
		_crane_look = CRANE_LOOK
		var kind := missing(crane.at.origin)
		if kind < 0 or waiting() >= CRANE_PILE:
			return
		crane.kind = kind
		_crane_look = 0.0
		changed.emit()
	crane.t = minf(crane.t + delta, crane_every())
	if crane.kind >= 0 and crane.t >= crane_every() and not site.remote.is_valid():
		_crane_look -= delta
		if _crane_look > 0.0:
			return
		if gaps(crane.at.origin)[crane.kind] <= 0:          # Unterwegs hat jemand die Lücke gefüllt: Last tauschen oder am Haken behalten
			_crane_look = CRANE_LOOK
			var other := missing(crane.at.origin)
			if other >= 0:
				crane.kind = other
				crane.t = start
				_crane_look = 0.0
				changed.emit()
			return
		site.pane_changed.emit(site._add_piece(0, crane.kind, drop_spot()))
		crane.kind = -1
		crane.t = 0.0
		_crane_look = 0.0
		changed.emit()


const CRANE_LOOK := 0.5        ## so oft sieht er beim Warten nach
var _crane_look := 0.0


## Warum der Kran hier gerade nichts bringt, leer wenn er liefert
func crane_waits(at: Vector3) -> String:
	if missing(at) >= 0:
		return "Enough steel and glass is waiting here" if waiting(at) >= CRANE_PILE else ""
	var fits := false
	var next: Plan.Part = null
	for p in site.plan.parts:
		if p.stage != site.stage or site.is_done(p.id) or site.act(p.id) != Plan.PLACE or not _near(p.xform.origin, at):
			continue
		if site.is_open(p.id):
			if p.piece() != Site.BEAM and not site.shared.has("wg"):
				return "Plates and glass need the Vacuum lifter"
			fits = true
		elif next == null or p.xform.origin.distance_squared_to(at) < next.xform.origin.distance_squared_to(at):
			next = p
	if fits:
		return "Enough steel and glass is already here or being carried"
	if next == null:
		return "Nothing to fit within %d m. Mark another spot" % int(CRANE_NEED)
	var first := next
	while not site.is_open(first.id):          # was davon als Erstes zu tun ist
		var before := first
		for n in first.need:
			if not site.is_done(n):
				first = site.plan.parts[n]
				break
		if first == before:
			break
	return "%s comes once this is done: %s" % [next.label, first.label]


## Meldung an der Markierung: nur solange er wirklich wartet, nicht auf dem Weg hin oder zurück
func crane_note() -> String:
	if crane.is_empty() or not site.shared.has("wk") or crane.t < (crane_every() if crane.kind >= 0 else crane_every() - crane_work()) - 0.001:
		return ""
	return crane_waits(crane.at.origin)


## Freier Platz an der markierten Stelle: Träger und Scheiben nebeneinander, Platten aufeinander
func drop_spot() -> Transform3D:
	var x: Transform3D = crane.at
	for i in CRANE_PILE + 1:
		var at := x.origin + (Vector3(0, 0.036 * i, 0) if crane.kind == Site.PLATE else x.basis.z * 0.22 * i)
		var free := true
		for id: int in site.panes:
			free = free and (site.panes[id].by != 0 or site.panes[id].at.origin.distance_to(at) > 0.03)
		if free:
			return Transform3D(x.basis, at)
	return x


## Stücke, die schon an der markierten Stelle liegen
func waiting(at: Vector3 = crane.at.origin) -> int:
	var n := 0
	for id: int in site.panes:
		var q: Dictionary = site.panes[id]
		n += q.n if q.by == 0 and q.at.origin.distance_to(at) < 1.2 else 0
	return n


## Art, von der rund um diese Stelle am meisten fehlt, sonst -1
func missing(at: Vector3) -> int:
	var need := gaps(at)
	if not site.shared.has("wg"):
		need[Site.GLASS] = 0
		need[Site.PLATE] = 0
	var most_: int = need.max()
	return need.rfind(most_) if most_ > 0 else -1


## Je Art die Lücken, in die jetzt schon ein Stück passt. Teile, unter denen noch etwas fehlt, zählen nicht.
## Lose Stücke zählen im selben Umkreis mit, und immer, wenn sie gerade jemand trägt oder schiebt.
func gaps(at: Vector3) -> Array:
	var need := [0, 0, 0]
	for p in site.plan.parts:
		if p.stage == site.stage and site.is_open(p.id) and site.act(p.id) == Plan.PLACE and _near(p.xform.origin, at):
			need[p.piece()] += 1
	for id: int in site.panes:
		var q: Dictionary = site.panes[id]
		if q.by != 0 or _near(q.at.origin, at):
			need[q.kind] -= q.n
	for id: int in things:
		var c: Dictionary = things[id]
		if c.kind == CART and (c.by != 0 or _near(c.at.origin, at)):
			need[Site.BEAM] -= c.bag[0]
			need[Site.PLATE] -= c.bag[1]
	return need


static func _near(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < CRANE_NEED


## Ob Drohnen diese Kiste nachfüllen
func set_auto(_pid: int, id: int, on: bool) -> bool:
	if not things.has(id) or things[id].kind != CRATE:
		return false
	if site.remote.is_valid():
		site.remote.call(&"set_auto", [id, on])
		return true
	things[id].auto = on
	changed.emit()
	return true


## Kisten und die Ladefläche der Draisine
func holds_stock(id: int) -> bool:
	return things.has(id) and things[id].kind in [CRATE, CAR]


## Aus einer Kiste in die Tasche. Wer selbst eine Kiste trägt, lädt in diese um.
func unload(pid: int, id: int, material: int, many := 1) -> int:
	if not holds_stock(id) or hauling(pid) == id or site.carrying(pid) >= 0 or pushing(pid) >= 0:
		return 0
	var n := mini(mini(many, things[id].bag[material]), site.space(pid))
	if n <= 0:
		return 0
	if site.remote.is_valid():
		site.remote.call(&"unload", [id, material, n])
		return n
	things[id].bag[material] -= n
	site.add(pid, material, n)
	changed.emit()
	return n


func fill(pid: int, id: int, material: int, many := 1) -> int:
	if not holds_stock(id) or hauling(pid) == id:
		return 0
	var n := mini(mini(many, site.stock(pid)[material]), room(id) - load_of(id))
	if n <= 0:
		return 0
	if site.remote.is_valid():
		site.remote.call(&"fill", [id, material, n])
		return n
	things[id].bag[material] += n
	site.add(pid, material, -n)
	_ride_up(id)
	changed.emit()
	return n


## Kistenaufzug: Kisten am Fuß des Gerüsts fahren allein nach oben.
func _ride_up(id: int) -> void:
	if not things.has(id) or things[id].kind != CRATE or not site.shared.has("vh") or not lift_ready():
		return
	var at: Vector3 = things[id].at.origin
	if site.plan.kind == Plan.STATION:
		var foot := Station.TO * Station.LIFT
		if at.y < 0.6 and Vector2(at.x - foot.x, at.z - foot.z).length() < 2.6:
			var level := Station.work_level(site)
			var n := things.values().filter(func(q: Dictionary) -> bool: return q.kind == CRATE and q.by == 0 and absf(q.at.origin.y - Station.DECKS[level]) < 0.4).size()
			things[id].at = Transform3D(Basis(), Station.TO * Vector3(0.8 - 0.85 * (n % 12), Station.DECKS[level], -2.55))
		return
	for s: float in [-1.0, 1.0]:
		if at.y < 0.6 and Vector2(at.x - s * LIFT_X, at.z - LIFT_Z).length() < 2.6:
			things[id].at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * (LIFT_X + 0.31), DECK, -2.3 + 0.85 * _on_deck(s)))


func _on_deck(side: float) -> int:
	var n := 0
	for id: int in things:
		n += int(things[id].kind == CRATE and things[id].by == 0 and things[id].at.origin.y > 1.5 and signf(things[id].at.origin.x) == side)
	return n


func set_zip(_pid: int, a: Vector3, b: Vector3) -> bool:
	if not site.shared.has("mz") or not _sane(a) or not _sane(b) or a.distance_to(b) < 3.0 or a.distance_to(b) > ZIP_LONG:
		return false
	if site.remote.is_valid():
		site.remote.call(&"set_zip", [a, b])
		return true
	zip = [a, b]
	changed.emit()
	return true


## Auf dem Gerüst oder seiner Treppe
func on_scaffold(at: Vector3) -> bool:
	if site.plan.kind == Plan.STATION:
		return Station.on_scaffold(at)
	return at.y > 0.05 and at.y < DECK + 0.6 and absf(at.x) > 2.95 and absf(at.x) < 4.40 and at.z > -4.5 and at.z < 6.0


## Das Gerüst wird abgebaut: Kisten und Lampen darauf stehen dann am Boden, eine Seilrutsche daran verschwindet.
func clear_scaffold() -> void:
	lifts = [lifts[0] if has_car() else false, false]
	for id: int in things:
		if things[id].by == 0 and on_scaffold(things[id].at.origin):
			things[id].at.origin.y = ground(things[id].at.origin)
	if zip.any(on_scaffold):
		zip.clear()
	changed.emit()


## Wo neuer Boden liegt, stehen lose Kisten, Scheiben und Stahl darauf statt darin.
func raise_loose() -> void:
	if site.plan.kind != Plan.STATION or site.remote.is_valid():
		return
	for all: Dictionary in [things, site.panes]:
		for id: int in all:
			var q: Dictionary = all[id]
			if q.by != 0 or q.kind == CAR and all == things or q.get("fall", 0.0) > 0.0 or q.at.origin.y > Station.HIGH:
				continue
			var y := Station.deck(site, q.at.origin)
			if q.at.origin.y < y - 0.03:
				q.at.origin.y = y
				if all == things:
					changed.emit()
				else:
					site.pane_changed.emit(id)


## Bodenhöhe unter dem Gerüst
func ground(at: Vector3) -> float:
	return Station.deck(site, at) if site.plan.kind == Plan.STATION else 0.0


## side: 0 links oder die Draisine, 1 rechts. Am Bahnhof hat der Aufzug vier Halte, side ist dort 1 + Halt, an dem man steht:
## Er kommt erst dorthin und fährt beim nächsten Druck eine Ebene höher, von ganz oben wieder nach unten.
func call_lift(_pid: int, side: int) -> bool:
	var tall := site.plan.kind == Plan.STATION
	if side < 0 or side > (4 if tall else 1) or not lift_ready() and not (side == 0 and has_car()):
		return false
	if site.remote.is_valid():
		site.remote.call(&"call_lift", [side])
		return true
	if tall and side > 0:
		lifts[1] = side - 1 if int(lifts[1]) != side - 1 else side % 4
	else:
		lifts[side] = not lifts[side]
	changed.emit()
	return true


## Beide Flügel eines Tors öffnen oder schließen
func swing(_pid: int, nr: int) -> bool:
	if site.plan.kind != Plan.STATION or nr < 0 or nr > 1:
		return false
	if site.remote.is_valid():
		site.remote.call(&"swing", [nr])
		return true
	doors[nr] = not doors[nr]
	changed.emit()
	return true


## Robos machen sich auf, was im Weg ist.
func _let_through() -> void:
	for nr in 2:
		if not doors[nr]:
			continue
		var at := Station.TO * Vector3([-0.3, -13.7][nr], Station.TOP, 17)
		if bots.values().any(func(b: Dictionary) -> bool: return b.state in [FETCH, GO] and _place_of(b).distance_to(at) < 3.0):
			doors[nr] = false
			changed.emit()


## Steht irgendwo die Draisine?
func has_car() -> bool:
	return count(CAR) > 0


## Auf welchem Gleis sie steht, sonst -1
func car_track() -> int:
	for id: int in things:
		if things[id].kind == CAR:
			var z: float = (Station.TO.affine_inverse() * things[id].at.origin).z
			for nr in Station.TRACKS.size():
				if absf(Station.TRACKS[nr] - z) < 1.0:
					return nr
	return -1


## Sie kommt von selbst, sobald das Gleis ganz liegt, und geht, wenn der Bahnsteig daran fertig ist und niemand mehr darauf steht.
func _roll_out() -> void:
	var on := Station.car_track(site)
	if on >= 0 and not has_car():
		_put(CAR, Transform3D(Basis(), Station.car_at(false, on)))
		changed.emit()
	elif has_car() and (on < 0 or on != car_track()) and not (riding.is_valid() and riding.call()):
		_roll_off()


## Die Draisine hat ausgedient. Was noch darauf lag, steht in einer Kiste am Anfang des Bahnsteigs.
func _roll_off() -> void:
	for id: int in things.keys():
		if things[id].kind == CAR:
			if load_of(id) > 0 and count(CRATE) < maxi(1, most(CRATE)):
				things[id].kind = CRATE
				things[id].at = Transform3D(Basis(), Station.TO * (Vector3(Station.GAP.x - 1.2, 0, -0.9) if car_track() == 0 else Vector3(7.0, 0, 29.5)))
				things[id].at.origin.y = Station.deck(site, things[id].at.origin)
			else:
				_pour(id)
	lifts[0] = false
	changed.emit()


func order(pid: int, at: Vector3) -> bool:
	if not site.has(pid, "ro") or not _sane(at):
		return false
	if site.remote.is_valid():
		site.remote.call(&"order", [at])
		return true
	orders[pid] = at
	for key: String in bots:          # wer unterwegs oder an der Arbeit ist, orientiert sich neu
		if bots[key].own == pid and bots[key].state in [GO, WORK]:
			_choose(bots[key])
	changed.emit()
	return true


## Blaupausen-Karte ausrollen, alle in der Nähe können mitlesen
func unroll(pid: int, at: Transform3D) -> bool:
	if not site.has(pid, "ik") or not at.is_finite() or not _sane(at.origin):
		return false
	if site.remote.is_valid():
		site.remote.call(&"unroll", [at])
		return true
	maps[pid] = at.orthonormalized()
	changed.emit()
	return true


func roll_up(pid: int) -> bool:
	if not maps.has(pid):
		return false
	if site.remote.is_valid():
		site.remote.call(&"roll_up", [])
		maps.erase(pid)          # gleich zeigen, der Host bestätigt es
		return true
	maps.erase(pid)
	changed.emit()
	return true


## Lieferdrohne: bringt Material zu einem Spieler
func call_drone(pid: int, to: int, material: int) -> bool:
	if not site.has(pid, "vd") or not site.players.has(to) or material < 0 or material > 2 or site.players[pid].drone > 0.0:
		return false
	if site.remote.is_valid():
		site.remote.call(&"call_drone", [to, material])
		return true
	site.players[pid].drone = DRONE_PAUSE
	_send(to, -1, material, DRONE_LOAD)
	return true


func _send(to: int, thing: int, material: int, many: int) -> void:
	drones[_next] = {"to": to, "thing": thing, "material": material, "count": many, "t": 0.0}
	_next += 1
	changed.emit()


# --- Zeit ---

func tick(delta: float) -> void:
	var host := not site.remote.is_valid()
	for id: int in drones.keys():
		var d: Dictionary = drones[id]
		var before: float = d.t
		d.t += delta
		if host and before < DRONE_OUT and d.t >= DRONE_OUT:
			_deliver(d)
		if d.t > DRONE_OUT * 2.0:
			drones.erase(id)
	for key: String in bots:
		bots[key].t += delta
	_lift(delta)
	freight.tick(delta)
	if not host:
		return
	_roster -= delta
	if _roster <= 0.0:
		_roster = 1.0
		_roll_out()
		_enlist()
	for key: String in bots:
		_run(bots[key], delta)
	if true in doors:
		_let_through()
	if site.shared.has("vx"):
		_refill -= delta
		if _refill <= 0.0:
			_refill = 60.0
			for id: int in things:
				if things[id].kind == CRATE and things[id].auto and load_of(id) < room(id):
					_send(0, id, MIXED, 10)


func _deliver(d: Dictionary) -> void:
	if d.thing >= 0:
		if things.has(d.thing):
			even_out(things[d.thing].bag, mini(d.count, maxi(0, room(d.thing) - load_of(d.thing))))
			changed.emit()
	elif site.players.has(d.to):
		site.add(d.to, d.material, mini(d.count, maxi(0, site.space(d.to))))


## Stück für Stück dorthin, wo am wenigsten ist. Bei Gleichstand entscheidet der Zufall.
static func even_out(bag: Array, many: int) -> void:
	for i in many:
		var least: int = bag.min()
		bag[range(bag.size()).filter(func(m: int) -> bool: return bag[m] == least).pick_random()] += 1


const CREW := {Plan.HAMMER: "r1", Plan.SAW: "rs", Plan.SCREW: "rd", Plan.WELD: "wr"}       ## Tätigkeit -> Upgrade

## Wer mitbaut, bekommt seine Robos, wer geht, nimmt sie mit.
func _enlist() -> void:
	var fresh := false
	var wanted := {}
	for pid: int in site.present():
		for act: int in CREW:
			if site.has(pid, CREW[act]):
				for nr in 2 if site.has(pid, "rz") and act < 3 else 1:
					wanted["%d:%d:%d" % [pid, act, nr]] = [pid, act, nr]
	for key: String in bots.keys():
		if not wanted.has(key):
			bots.erase(key)
			fresh = true
	for key: String in wanted:
		if not bots.has(key):
			var w: Array = wanted[key]
			var home := BOT_HOME + Vector3(w[1] * 0.8 - w[2] * 0.35, 0, -0.7 * w[2])
			bots[key] = {"own": w[0], "act": w[1], "nr": w[2], "state": IDLE, "path": PackedVector3Array([home]), "t": 0.0, "part": -1, "load": 0.0, "step": 0, "from": -1}
			fresh = true
	if fresh:
		changed.emit()


# --- Robos ---

## Stufen, Höhenunterschiede und Lücken weit oben überwindet ein Robo mit einem einzigen Sprung, sonst läuft er.
static func leaps(a: Vector3, b: Vector3) -> bool:
	return not steps(a, b) and (absf(a.y - b.y) > 0.15 or maxf(a.y, b.y) > 0.6 and a.distance_to(b) > 1.0)


const STEP := 0.62         ## bis zu dieser Höhe steigt ein Robo zu Fuß, das reicht für den Bahnsteig

static func steps(a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	return absf(a.y - b.y) > 0.15 and absf(a.y - b.y) <= STEP and flat > 0.1 and flat <= 1.0


## Länge einer Teilstrecke. Ein Sprung zählt so viele Meter, wie der Robo in derselben Zeit laufen würde.
static func _span(a: Vector3, b: Vector3, jump: bool) -> float:
	if jump and steps(a, b):
		return Vector2(b.x - a.x, b.z - a.z).length() + 2.5 * absf(b.y - a.y)
	return Robot.leap_time(a, b) * BOT_SPEED if jump and leaps(a, b) else a.distance_to(b)


static func length(path: PackedVector3Array, jump := true) -> float:
	var sum := 0.0
	for i in range(1, path.size()):
		sum += _span(path[i - 1], path[i], jump)
	return sum


## [Ort, Richtung, (1 in der Luft, Schub der Düsen, 0)] und auf einer Stufe noch [unten, oben, (Verlauf von unten nach oben, 0, 0)] nach so vielen Metern. jump: false folgt der Linie ohne Sprünge
static func along(path: PackedVector3Array, far: float, jump := true) -> Array[Vector3]:
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var d := _span(a, b, jump)
		if far <= d and d > 0.001:
			if jump and steps(a, b):
				var up := b.y > a.y
				var v := far / d if up else 1.0 - far / d
				var at := a.lerp(b, far / d)
				at.y = lerpf(minf(a.y, b.y), maxf(a.y, b.y), smoothstep(0.30, 0.85, v))
				return [at, a.direction_to(b), Vector3.ZERO, a if up else b, b if up else a, Vector3(v, 0, 0)]
			if jump and leaps(a, b):
				var now := Robot.leap(a, b, far / d)
				return [now[0], a.direction_to(b), Vector3(float(far / d > Robot.LEAP_READY), now[1], 0)]
			return [a.lerp(b, far / d), a.direction_to(b), Vector3.ZERO]
		far -= d
	return [path[-1], Vector3.ZERO, Vector3.ZERO]


func _place_of(b: Dictionary) -> Vector3:
	return along(b.path, b.t * BOT_SPEED)[0] if b.state in [FETCH, GO] else b.path[-1]


func _run(b: Dictionary, delta: float) -> void:
	match b.state:
		IDLE:
			if b.t > 2.0:
				b.t = 0.0
				_choose(b)
		FETCH:
			if b.t * BOT_SPEED >= length(b.path) + BOT_LOADING * BOT_SPEED:
				b.load = _collect(b) * Site.UNIT_SECONDS
				_choose(b)
		GO:
			if not _wanted(b, b.part):
				_choose(b)
			elif b.t * BOT_SPEED >= length(b.path):
				_state(b, WORK, b.path)
		WORK:
			if b.t >= 0.25:
				var secs: float = b.t
				b.t = 0.0
				if not _wanted(b, b.part):
					_choose(b)
					return
				if site.costs(b.part):
					b.load -= secs
				site.bot_work(b.own, b.part, b.act, secs, bot_screw(b))
				if not _wanted(b, b.part):
					_choose(b)
				elif b.load <= 0.0 and site.costs(b.part):
					_fetch(b, site.plan.parts[b.part])


## Ein Schraub-Robo nimmt immer die offene Schraube, die seinem Platz am nächsten ist.
func bot_screw(b: Dictionary) -> int:
	return site.near_screw(b.part, b.path[-1] + Vector3(0, 0.6, 0)) if b.act == Plan.SCREW else -1


func _state(b: Dictionary, state: int, path: PackedVector3Array) -> void:
	b.state = state
	b.path = path
	b.t = 0.0
	b.step += 1
	changed.emit()


func _home(b: Dictionary) -> Vector3:
	if b.act == Plan.WELD:
		return World.DEPOT + Vector3(-1.4, 0, 4.4)
	return World.DEPOT + [Vector3(1.2, 0, -2.2), Vector3(1.6, 0, 0.6), Vector3(1.6, 0, 3.0)][b.act] - Vector3(0.6 * b.nr, 0, 0)


## Material holen, wo es für das nächste Bauteil am schnellsten geht: im Lager oder aus einer Kiste
func _fetch(b: Dictionary, p: Plan.Part) -> void:
	var here := _place_of(b)
	var goal := spot(p, b.act)
	var to := _home(b)
	var least := here.distance_to(to) + to.distance_to(goal)
	b.from = -1
	for id: int in things:
		var q: Dictionary = things[id]
		if q.kind != CRATE or q.by != 0 or q.bag[b.act] <= 0:
			continue
		var at: Vector3 = q.at.origin
		if at.y > 0.6 and not site.has(b.own, "rk" if at.y < 3.0 else "rh"):
			continue
		var side := Vector3(here.x - at.x, 0, here.z - at.z).normalized()
		if at.y > 0.6 or side == Vector3.ZERO:       # auf dem schmalen Gerüst daneben, nicht davor
			side = Vector3(0, 0, 1.0 if here.z > at.z else -1.0)
		var stand := at + side * BESIDE
		var far := here.distance_to(stand) + stand.distance_to(goal)
		if far < least:
			least = far
			to = stand
			b.from = id
	_walk(b, FETCH, to)


## Am Ziel: so viele Stücke nimmt er mit. Ist die Kiste weg oder leer, sucht er neu.
func _collect(b: Dictionary) -> int:
	var id: int = b.from
	b.from = -1
	if id < 0:
		return BOT_LOAD
	if not things.has(id) or things[id].by != 0 or things[id].at.origin.distance_to(b.path[-1]) > BESIDE + 0.3:
		return 0
	var n := mini(BOT_LOAD, things[id].bag[b.act])
	things[id].bag[b.act] -= n
	changed.emit()
	return n


func _wanted(b: Dictionary, part: int) -> bool:
	return part >= 0 and site.is_open(part) and site.act(part) == b.act


## Nächste Aufgabe: erst Material, dann das passende Bauteil
func _choose(b: Dictionary) -> void:
	var here := _place_of(b)
	var best := -1
	var least := INF
	var taken := {}
	for key: String in bots:
		if bots[key] != b and bots[key].state in [GO, WORK]:
			taken[bots[key].part] = true
	for p in site.plan.parts:
		if p.stage > site.stage or taken.has(p.id) or not _wanted(b, p.id) or not (b.act == Plan.WELD or reaches(b.own, p, b.act)) or site.touched(p.id):
			continue
		var at := p.xform.origin
		var cost := at.distance_to(here)
		if orders.has(b.own):
			var off := at.distance_to(orders[b.own])
			cost = off - (1000.0 if off < 3.5 else 0.0)
		if site.has(b.own, "rv"):
			cost -= 100.0 * waiting_for(p.id)
		if cost < least:
			least = cost
			best = p.id
	if best < 0:
		b.part = -1
		b.from = -1
		if b.state != IDLE:
			if here.distance_to(_home(b)) > 1.0:
				_walk(b, FETCH, _home(b))
			else:
				_state(b, IDLE, PackedVector3Array([here]))
		return
	if b.load <= 0.0 and site.costs(best):
		_fetch(b, site.plan.parts[best])
		return
	b.part = best
	_state(b, GO, route(here, spot(site.plan.parts[best], b.act)))


func waiting_for(id: int) -> int:
	if _waits.is_empty():
		_waits.resize(site.plan.parts.size())
		for p in site.plan.parts:
			for n in p.need:
				_waits[n] += 1
	return _waits[id]


func _walk(b: Dictionary, state: int, to: Vector3) -> void:
	_state(b, state, route(_place_of(b), to))


const ARM := 2.2           ## bis hierher reicht ein Robo mit ausgefahrenem Arm vom Boden aus

## 0: vom Boden aus, 1: braucht Kletterfüße, 2: braucht das Schwebemodul.
## Mit act zählt, wo er wirklich arbeitet, nicht die Mitte des Teils: Pfosten und Rahmen werden unten verschraubt,
## und der Hammer trifft die Kante, die ihm am nächsten ist. Gesägt wird an hohen Teilen immer oben.
static func height(p: Plan.Part, act := -1) -> int:
	var high := _height(p)
	if high != 1:
		return high
	var near := false
	if act == Plan.SCREW:
		near = not p.screws.is_empty() and p.screws.all(func(x: Transform3D) -> bool: return (p.xform * x.origin).y < ARM)
	elif act == Plan.HAMMER:
		near = (p.xform * AABB(-p.size * 0.5, p.size)).position.y < ARM
	return 0 if near else 1


static func _height(p: Plan.Part) -> int:
	if p.high >= 0:
		return p.high
	if p.stage == 2:
		return 2
	return 1 if p.stage == 1 and p.xform.origin.y > 1.4 else 0


func reaches(pid: int, p: Plan.Part, act := -1) -> bool:
	return site.has(pid, ["r1", "rk", "rh"][height(p, act)])


## Teile neben dem Haus: der Unterstand aus Stahl
static func aside(p: Plan.Part) -> bool:
	return p.since >= 4 and p.stage == 4


func _inside(p: Plan.Part) -> bool:
	if site.plan.kind != Plan.HOUSE:
		return false
	return p.stage == 3 or p.stage == 0 and p.label != "Foundation stone"


## Wo der Robo steht, wenn er an diesem Teil arbeitet
func spot(p: Plan.Part, act := -1) -> Vector3:
	var o := p.xform.origin
	if site.plan.kind == Plan.STATION:
		return Station.spot(site, p, height(p, act))
	if site.plan.kind != Plan.HOUSE:
		return Vector3(o.x, 0.0 if p.high < 0 else floorf(o.y), o.z + 0.9)
	if aside(p):         # steht oder schwebt unter dem Dach des Unterstands
		var to := (Plan.CARPORT - o) * Vector3(1, 0, 1)
		return Vector3(o.x, maxf(0.0, o.y - 1.1) if p.high == 2 else 0.0, o.z) + to.limit_length(0.8 if p.high < 2 else 0.35)
	if height(p) == 2:
		return _roof_spot(p)
	if _inside(p):
		if p.stage == 0:
			return Vector3(o.x + (0.45 if o.x < 0.0 else -0.45), Plan.FLOOR, o.z)
		return Vector3(clampf(o.x, -1.6, 1.6), Plan.FLOOR, clampf(o.z + 0.75, -2.1, 1.4))
	var out := _outward(o)
	if height(p, act) == 1:
		return Vector3(o.x, o.y - 0.45, o.z) + out * 0.50
	return Vector3(o.x, 0, o.z) + out * 0.95


const RIDGE := Plan.PLATE + 0.20 + Plan.HALF_X * 0.781      ## Firsthöhe, 0.781 ist die Steigung des Dachs


## Oben steht der Robo auf dem, was schon gebaut ist: Balken, First oder Dachfläche
static func _roof_spot(p: Plan.Part) -> Vector3:
	var o := p.xform.origin
	var side := 1.0 if o.x >= 0.0 else -1.0
	match p.label:
		"King post": return Vector3(0.50, Plan.PLATE + 0.20, o.z)
		"Ridge beam": return Vector3(0.45, RIDGE - 0.45, 0.6)
		"Gable panel": return Vector3(p.xform.basis.x.x * 1.1, Plan.PLATE + 0.20, o.z - signf(o.z) * 0.16)
		"Rafter": return Vector3(side * 0.05, RIDGE + 0.04, clampf(o.z + 0.40, -2.9, 2.9))
		"Slate tiles": return o - p.xform.basis.x * 0.45 + p.xform.basis.y * 0.03
	return Vector3(0.60, RIDGE - 0.24, o.z)


## Nur am Firstbalken gibt es noch nichts, worauf er stehen könnte.
static func stands(p: Plan.Part) -> bool:
	return p.label not in ["Ridge beam", "Roof board"] and not (aside(p) and p.high == 2)


## An der Wand hält er sich mit den Kletterfüßen fest. In der Testwelt steht er auf den Plattformen.
static func hangs(p: Plan.Part, kind: StringName, act := -1) -> bool:
	return kind in Plan.SITES and height(p, act) == 1


static func _outward(o: Vector3) -> Vector3:
	return Vector3(signf(o.x), 0, 0) if absf(o.x) / Plan.HALF_X > absf(o.z) / Plan.HALF_Z else Vector3(0, 0, signf(o.z))


## Nächster Punkt auf dem Weg ums Haus
static func _gate(at: Vector3, ring := RING) -> Vector3:
	var a := ring.position
	var b := ring.end
	if at.x < a.x or at.x > b.x or at.z < a.y or at.z > b.y:
		return Vector3(clampf(at.x, a.x, b.x), 0, clampf(at.z, a.y, b.y))
	var gaps := [at.x - a.x, b.x - at.x, at.z - a.y, b.y - at.z]
	match gaps.find(gaps.min()):
		0: return Vector3(a.x, 0, at.z)
		1: return Vector3(b.x, 0, at.z)
		2: return Vector3(at.x, 0, a.y)
	return Vector3(at.x, 0, b.y)


## Strecke auf dem Ring, im Uhrzeigersinn ab der Ecke links hinten
static func _lap(at: Vector3, ring := RING) -> float:
	var w := ring.size.x
	var h := ring.size.y
	if absf(at.z - ring.position.y) < 0.01: return at.x - ring.position.x
	if absf(at.x - ring.end.x) < 0.01: return w + at.z - ring.position.y
	if absf(at.z - ring.end.y) < 0.01: return w + h + ring.end.x - at.x
	return w * 2.0 + h + ring.end.y - at.z


static func _around(from: Vector3, to: Vector3, ring := RING) -> PackedVector3Array:
	var w := ring.size.x
	var h := ring.size.y
	var whole := (w + h) * 2.0
	var corners := [[0.0, Vector3(ring.position.x, 0, ring.position.y)], [w, Vector3(ring.end.x, 0, ring.position.y)], [w + h, Vector3(ring.end.x, 0, ring.end.y)], [w * 2.0 + h, Vector3(ring.position.x, 0, ring.end.y)]]
	var a := _lap(from, ring)
	var far := fposmod(_lap(to, ring) - a, whole)
	var back := far > whole * 0.5
	var pass_by := []
	for c: Array in corners:
		var d := fposmod(a - c[0], whole) if back else fposmod(c[0] - a, whole)
		if d > 0.01 and d < (whole - far if back else far):
			pass_by.append([d, c[1]])
	pass_by.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := PackedVector3Array([from])
	for c: Array in pass_by:
		out.append(c[1])
	out.append(to)
	return out


## Weg von einer Stelle zur anderen, außen ums Haus. Hinauf und hinunter geht es erst zuletzt, mit einem Sprung.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	if site.plan.kind == Plan.BIRDHOUSE or from.distance_to(to) < 1.6 and not Station.indoors(site, from, to):
		return PackedVector3Array([from, to])
	if site.plan.kind == Plan.TEST:
		return _across(from, to)
	if site.plan.kind == Plan.STATION:
		return Station.route(site, from, to)
	if minf(from.y, to.y) > ROOF:
		if from.x * to.x < -0.05:                # über den First auf die andere Seite
			return PackedVector3Array([from, Vector3(0, RIDGE + 0.05, (from.z + to.z) * 0.5), to])
		return PackedVector3Array([from, to])
	var out := PackedVector3Array([from])
	var leave := _exit(from)
	var enter := _exit(to)
	out.append_array(leave)
	enter.reverse()
	out.append_array(_around(leave[-1], enter[0]))
	out.append_array(enter)
	out.append(to)
	return out


const ROOF := 2.9          ## darüber gilt eine Stelle als oben auf dem Haus


## Testwelt: zu Fuß bis vor die Plattform, dann ein Sprung hinauf. Hinunter genauso.
func _across(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := from if from.y < 1.0 else Vector3(from.x, 0, from.z + 4.2)
	var b := to if to.y < 1.0 else Vector3(to.x, 0, to.z + 4.2)
	var out := PackedVector3Array([from])
	if a != from:
		out.append(a)
	if not _clear(a, b):
		out.append_array(_around(_gate(a), _gate(b)))
	if b != to:
		out.append(b)
	out.append(to)
	return out


## Führt der gerade Weg am Bauplatz in der Mitte vorbei?
static func _clear(from: Vector3, to: Vector3) -> bool:
	for i in 21:
		var at := from.lerp(to, i / 20.0)
		if RING.has_point(Vector2(at.x, at.z)):
			return false
	return true


## Aus dem Haus bis auf den Ring. Stehen die Wände, geht es durch die Tür.
func _exit(at: Vector3) -> PackedVector3Array:
	if site.stage >= 1 and at.y < 1.0 and absf(at.x) < Plan.HALF_X - 0.2 and absf(at.z) < Plan.HALF_Z - 0.2:
		return PackedVector3Array([Vector3(0, Plan.FLOOR, 1.7), Vector3(0, Plan.FLOOR, 3.1), Vector3(0, 0, 3.9), Vector3(0, 0, RING.end.y)])
	if at.y > ROOF:            # vom Dach immer über die Traufe, weit genug am Gerüst vorbei
		var side := 1.0 if at.x >= 0.0 else -1.0
		var z := clampf(at.z, -4.0, 5.0)
		return PackedVector3Array([Vector3(side * 6.2, 0, z), Vector3(side * RING.end.x, 0, z)])
	return PackedVector3Array([_gate(at)])


# --- Netz und Spielstand ---

func pack() -> Array:
	var t := []
	for id: int in things:
		var q: Dictionary = things[id]
		var o: Vector3 = q.at.origin
		t.append([id, q.kind, q.by, o.x, o.y, o.z, q.at.basis.get_euler().y] + q.bag + [q.auto])
	var z := []
	for p in zip:
		z.append_array([p.x, p.y, p.z])
	var c := []
	if not crane.is_empty():
		var o: Vector3 = crane.at.origin
		c = [o.x, o.y, o.z, crane.at.basis.get_euler().y, crane.t, crane.kind]
	return [t, z, [lifts[0], int(lifts[1]) if site.plan.kind == Plan.STATION else lifts[1]], c, [int(doors[0]), int(doors[1])], freight.pack()]


## Was sich ständig bewegt. Kommt nicht in den Spielstand, Robos melden sich nach dem Laden neu.
func pack_moving() -> Array:
	var b := []
	for key: String in bots:
		var q: Dictionary = bots[key]
		b.append([key, q.own, q.act, q.nr, q.state, q.path, q.t, q.part, q.step])
	var d := []
	for id: int in drones:
		var q: Dictionary = drones[id]
		d.append([id, q.to, q.thing, q.material, q.count, q.t])
	return [b, d, orders.duplicate(), maps.duplicate()]


## Aus der Schubkarre alter Spielstände wird eine Kiste an derselben Stelle. Ist keine Kiste mehr frei,
## kommt der Inhalt in die leerste, auch wenn sie davon übervoll wird.
func retire_barrow() -> void:
	for id: int in things.keys():
		var q: Dictionary = things[id]
		if q.kind != _BARROW:
			continue
		if load_of(id) > 0 and count(CRATE) < most(CRATE):
			q.kind = CRATE
			q.by = 0
			continue
		_pour(id)


## Ding wegnehmen, sein Inhalt kommt in die leerste Kiste, auch wenn sie davon übervoll wird
func _pour(id: int) -> void:
	var q: Dictionary = things[id]
	things.erase(id)
	var to := -1
	for other: int in things:
		if things[other].kind == CRATE and (to < 0 or load_of(other) < load_of(to)):
			to = other
	if to >= 0:
		for m in 3:
			things[to].bag[m] += q.bag[m]


func unpack(a: Array, moving: Array = []) -> void:
	things.clear()
	zip.clear()
	crane = {}
	doors = [false, false]
	freight.unpack(a[5] if a.size() >= 6 else [], not moving.is_empty())
	if a.size() >= 5 and a[4] is Array and a[4].size() == 2:
		doors = [int(a[4][0]) == 1, int(a[4][1]) == 1]
	if a.size() >= 4 and a[3] is Array and a[3].size() == 6 and _sane(Vector3(a[3][0], a[3][1], a[3][2])):
		crane = {"at": Transform3D(Basis(Vector3.UP, float(a[3][3])), Vector3(a[3][0], a[3][1], a[3][2])), "t": clampf(float(a[3][4]), 0.0, 30.0), "kind": clampi(int(a[3][5]), -1, Site.PLATE)}
	if a.size() in [3, 4, 5, 6] and a[0] is Array and a[1] is Array and a[2] is Array:
		for q: Variant in a[0]:
			if q is Array and q.size() in [10, 11] and int(q[1]) >= 0 and int(q[1]) <= CAR and things.size() < 40:
				var at := Vector3(q[3], q[4], q[5])
				if _sane(at):
					things[int(q[0])] = {"kind": int(q[1]), "by": int(q[2]), "at": Transform3D(Basis(Vector3.UP, float(q[6])), at), "bag": [maxi(0, int(q[7])), maxi(0, int(q[8])), maxi(0, int(q[9]))], "auto": q.size() < 11 or bool(q[10])}
					_next = maxi(_next, int(q[0]) + 1)
		if a[1].size() == 6:
			var one := Vector3(a[1][0], a[1][1], a[1][2])
			var two := Vector3(a[1][3], a[1][4], a[1][5])
			if _sane(one) and _sane(two):
				zip = [one, two]
		if a[2].size() == 2:
			lifts = [bool(a[2][0]), clampi(int(a[2][1]), 0, 3) if site.plan.kind == Plan.STATION else bool(a[2][1])]
	if moving.is_empty():
		raise_loose()
	if moving.size() == 4 and moving[3] is Dictionary and moving[0] is Array and moving[1] is Array and moving[2] is Dictionary:
		var old := bots
		bots = {}
		for q: Variant in moving[0]:
			if q is Array and q.size() == 9 and q[5] is PackedVector3Array and q[5].size() > 0 and CREW.has(int(q[2])):
				var key := str(q[0])
				var same: bool = old.has(key) and old[key].step == q[8]
				bots[key] = {"own": int(q[1]), "act": int(q[2]), "nr": int(q[3]), "state": int(q[4]), "path": q[5], "t": old[key].t if same else float(q[6]), "part": int(q[7]), "load": 0.0, "step": int(q[8]), "from": -1}
		var flying := drones
		drones = {}
		for q: Variant in moving[1]:
			if q is Array and q.size() == 6 and int(q[3]) in [MIXED, 0, 1, 2]:
				drones[int(q[0])] = flying[int(q[0])] if flying.has(int(q[0])) else {"to": int(q[1]), "thing": int(q[2]), "material": int(q[3]), "count": int(q[4]), "t": float(q[5])}
		orders = {}
		for pid: Variant in moving[2]:
			if pid is int and moving[2][pid] is Vector3:
				orders[pid] = moving[2][pid]
		maps = {}
		for pid: Variant in moving[3]:
			if pid is int and moving[3][pid] is Transform3D and _sane(moving[3][pid].origin):
				maps[pid] = moving[3][pid].orthonormalized()
	changed.emit()


## Wer eine Kiste trug, hat sie beim Laden losgelassen. Die Kiste steht wieder am alten Platz.
func forget_pushed() -> void:
	for id: int in things:
		if things[id].by != 0:
			things[id].by = 0


func drop_of(pid: int, at: Vector3) -> void:
	maps.erase(pid)
	if hauling(pid) >= 0:
		let_go(pid, Transform3D(Basis(), at))
	freight.drop_deco(pid, Transform3D(Basis(), at))
