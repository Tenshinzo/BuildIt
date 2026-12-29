class_name Site
extends RefCounted
## Der Bauzustand: Arbeit an jedem Bauteil, gemeinsame Kasse und je Spieler Upgrades und Tasche.
##
## Hier steckt die ganze Spielregel, aber keine Szene, keine Eingabe und kein Bild. Alle Änderungen
## laufen über work(), snap_screw(), take(), put_back(), give() und buy() mit einer Spieler-Nummer.
## Im Netz rechnet nur der Host. Bei Gästen ist remote gesetzt: Dieselben Funktionen schicken dann nur
## die Bitte los, und der Stand kommt über apply() zurück. Ein Spielstand ist to_dict().

signal part_changed(id: int)
signal part_done(id: int)
signal stage_done(stage: int)
signal money_changed(amount: float)
signal player_changed(pid: int)
signal bought(pid: int, id: String)
signal pane_changed(id: int)                    ## aufgehoben, abgestellt oder weg
signal pane_broken(id: int, at: Transform3D)
signal given(from: int, to: int, material: int, count: int)
signal boosted(pid: int)                       ## Tempo eines Spielers hat sich spürbar geändert
signal paid(kind: String, amount: float)       ## Geld, das nicht direkt aus der Arbeit kommt

const FORMAT := 1
const RATE := [[1.0, 1.7, 2.8, 4.5, 7.0], [0.65, 1.0, 1.5, 2.2, 3.4], [0.65, 1.0, 1.5, 2.2, 3.4]]     ## Punkte pro Sekunde je Tätigkeit und Stufe
const TOOL_UPGRADE := [["h2", "h3", "h4", "h5"], ["s2", "s3", "s4", "s5"], ["d2", "d3", "d4", "d5"]]
const PAY: Array[float] = [0.7, 1.6, 3.5, 7.0] ## Euro pro Punkt, spätere Abschnitte zahlen besser
const HEAD_START := 0.35                       ## so weit ist die nächste Schraube nach perfektem Timing schon drin
const UNIT_SECONDS := 5.0                      ## So lange reicht ein Stück Material
const BONUS := 0.5                             ## Bestes Timing: 50 % mehr Tempo
const BAG := 30
const COFFEE := 180.0
const BUILDER := 10.0                          ## so lange hält der Schwung nach einem großen Teil
const BIG := 9.0                               ## ab so vielen Punkten gilt ein Bauteil als groß
const NEXT_TO := 1.5                           ## so nah liegen Nachbarteile
const SERIES := 3.0                            ## Sekunden bis zum Klick auf das nächste Teil beim Serienlauf
const MAX_PANES := 20                          ## so viele lose Scheiben gibt es höchstens gleichzeitig

var plan: Plan
var done := PackedFloat32Array()               ## geleistete Punkte je Bauteil
var money := 0.0
var skip := 0.0                               ## so viel Tageszeit vergeht gerade zusätzlich im Zeitraffer
var clock := 0.42                              ## Tageszeit, 0 bis 1
var players := {}                              ## pid -> {up: {id: true}, bag: [3], left: [3]}
var stage := 0
var peaceful := false                         ## niemand kann andere schubsen, stellt der Host im Menü ein
## Lose Glasscheiben: Nummer -> {by: Spieler oder 0, at: Mitte der Unterkante, wenn sie abgestellt ist}
var panes := {}
var _next_pane := 1
var shared := {}                               ## Upgrades, die auf der Baustelle stehen und für alle gelten
var field := Field.new(self)                   ## Kisten, Lampen, Robos und alles andere, was herumsteht
var crew := []                                 ## wer gerade da ist, leer heißt alle
var time := 0.0                                ## Sekunden seit dem Öffnen, nur für Fristen
var earned := 0.0                              ## Lohn und Arbeitszeit der letzten Minuten, daraus folgt der Minutenlohn
var busy_for := 0.0
var _donation := 60.0
var _hands := {}                               ## Bauteil -> {Spieler oder "bot": Zeit der letzten Arbeit}
var remote := Callable()                       ## nur bei Gästen: remote.call(Name, Argumente)


func _init(p: Plan) -> void:
	plan = p
	done.resize(p.parts.size())


func join(pid: int) -> void:
	if not players.has(pid):
		players[pid] = _fresh()


## boost: Tempo durch Kaffee, Schwung und Mitspieler. whirl: Schwungrad beim Schrauben, 0 bis 1.
## gift: geschenktes Material, das noch in der Tasche ist, mit seinem Zuschlag. gold: so oft die Goldene Kelle gekauft.
static func _fresh() -> Dictionary:
	return {"up": {}, "bag": [0, 0, 0], "left": [0.0, 0.0, 0.0], "gift": [0, 0, 0], "extra": [0.0, 0.0, 0.0], "using": [0.0, 0.0, 0.0], "gold": 0,
		"boost": 1.0, "whirl": 0.0, "coffee": 0.0, "double": 0.0, "drone": 0.0,
		"flow": 0.0, "last": -100.0, "act": -1, "variety": -100.0, "hits": 0, "snap": -100.0, "snap_part": -1, "told": 1.0}


func present() -> Array:
	return crew if crew else players.keys()


# --- Abfragen ---

func has(pid: int, upgrade: String) -> bool:
	return players[pid].up.has(upgrade) or shared.has(upgrade)


func rate(pid: int, act: int) -> float:
	var p: Dictionary = players[pid]
	return calm_rate(pid, act) * p.boost * (1.0 + 0.3 * p.whirl if act == Plan.SCREW else 1.0)


## Tempo ohne alles, was nur eine Weile wirkt
func calm_rate(pid: int, act: int) -> float:
	return RATE[act][tier(pid, act)] * (1.0 + Upgrades.sum(self, pid, {"t0": 0.05, "t1": 0.10, "t2": 0.15, "t3": 0.20})) * (1.25 if act == Plan.HAMMER and has(pid, "hm") else 1.0)


## So viele Schrauben drehen sich an diesem Bauteil gleichzeitig
func bundle(pid: int, id: int) -> int:
	var n := maxi(1, plan.parts[id].screws.size())
	var own := _bits(pid, n)
	if tier(pid, Plan.SCREW) < 4:
		return own
	# Der schnellste Schrauber nimmt so viele auf einmal, dass für das Loslassen im richtigen Moment Zeit bleibt.
	var per: float = plan.parts[id].steps[mini(step(id), plan.parts[id].steps.size() - 1)].pts / n
	return clampi(ceili(0.45 * calm_rate(pid, Plan.SCREW) * own / per), own, n)


## Sägeblätter für besondere Teile: Bögen und Stein
func _blade(pid: int, id: int) -> float:
	var p := plan.parts[id]
	return (1.4 if p.cut_of(step(id)).get("mode") == &"curve" and has(pid, "sb") else 1.0) * (1.5 if p.material == &"stone" and has(pid, "sd") else 1.0)


func _bits(pid: int, n: int) -> int:
	return n if has(pid, "dm") else (mini(2, n) if has(pid, "dz") else 1)


## Werkzeugstufe 0 bis 4
func tier(pid: int, act: int) -> int:
	for i in range(4, 0, -1):
		if has(pid, TOOL_UPGRADE[act][i - 1]):
			return i
	return 0


## Euro pro Punkt an diesem Bauteil
func pay(pid: int, id: int) -> float:
	return PAY[plan.parts[id].stage] * plan.pay * (1.0 + Upgrades.sum(self, pid, {"e1": 0.10, "e2": 0.15, "e3": 0.25, "e4": 0.25, "e5": 0.30}) + 0.05 * players[pid].gold)


## Zuschläge, die von der Arbeit selbst abhängen
func _extra(pid: int, act: int, quality: float) -> float:
	var p: Dictionary = players[pid]
	return (1.0 + 0.25 * quality if has(pid, "ep") else 1.0) * (1.2 if has(pid, "ew") and time < p.variety else 1.0) * (1.0 + p.using[act])


## Was eine Minute Arbeit gerade einbringt
func minute_wage() -> float:
	return 60.0 * earned / busy_for if busy_for > 5.0 else 0.0


func price(pid: int, id: String) -> float:
	var full: float = Upgrades.find(id).price
	if id == "eg":
		full *= pow(1.5, players[pid].gold)
	return floorf(full * (0.9 if id != "er" and has(pid, "er") else 1.0))


func capacity(pid: int) -> int:
	if has(pid, "v3"):
		return 110 if has(pid, "v4") else 85
	return 65 if has(pid, "v2") else (50 if has(pid, "v1") else (40 if has(pid, "v0") else BAG))


func unit_seconds(pid: int) -> float:
	return UNIT_SECONDS * (1.2 if has(pid, "vz") else 1.0)


func carried(pid: int) -> int:
	var b: Array = players[pid].bag
	return b[0] + b[1] + b[2]


## Woraus man gerade nimmt und wohin man lädt: die geschobene Karre oder die Tasche
func stock(pid: int) -> Array:
	var id := field.pushing(pid)
	return field.things[id].bag if id >= 0 else players[pid].bag


func space(pid: int) -> int:
	var id := field.pushing(pid)
	return field.room(id) - field.load_of(id) if id >= 0 else capacity(pid) - carried(pid)


func add(pid: int, material: int, count: int) -> void:
	stock(pid)[material] += count
	if field.pushing(pid) >= 0:
		field.changed.emit()
	else:
		var p: Dictionary = players[pid]
		p.gift[material] = mini(p.gift[material], p.bag[material])
	player_changed.emit(pid)


## Beide Hände voll: Glas, Schubkarre oder Kiste
func busy(pid: int) -> bool:
	return carrying(pid) >= 0 or field.pushing(pid) >= 0 or field.hauling(pid) >= 0


## Hat hier gerade jemand selbst Hand angelegt?
func touched(id: int) -> bool:
	if _hands.has(id):
		for who: Variant in _hands[id]:
			if who is int and time - _hands[id][who] < 4.0:
				return true
	return false


## Reicht das Material für den nächsten Handgriff?
func supplied(pid: int, act: int) -> bool:
	return players[pid].left[act] > 0.0 or players[pid].bag[act] > 0


func is_done(id: int) -> bool:
	return done[id] >= plan.parts[id].total() - 0.001


func is_open(id: int) -> bool:
	var p := plan.parts[id]
	if p.stage > stage or is_done(id):
		return false
	for n in p.need:
		if not is_done(n):
			return false
	return true


## Aktueller Arbeitsgang, bei fertigen Teilen gleich der Anzahl der Gänge
func step(id: int) -> int:
	var rest := done[id]
	var p := plan.parts[id]
	for i in p.steps.size():
		rest -= p.steps[i].pts
		if rest < -0.001:
			return i
	return p.steps.size()


## Fortschritt im Arbeitsgang i, 0 bis 1
func step_progress(id: int, i: int) -> float:
	var before := 0.0
	var p := plan.parts[id]
	if i >= p.steps.size():
		return 1.0
	for k in i:
		before += p.steps[k].pts
	return clampf((done[id] - before) / p.steps[i].pts, 0.0, 1.0)


func act(id: int) -> int:
	var s := step(id)
	return plan.parts[id].steps[s].act if s < plan.parts[id].steps.size() else -1


func stage_progress(s: int) -> Vector2i:
	var n := Vector2i()
	for p in plan.parts:
		if p.stage == s:
			n.y += 1
			n.x += int(is_done(p.id))
	return n


func finished() -> bool:
	return stage >= plan.stages.size()


# --- Änderungen ---

## Arbeit an einem Bauteil. seconds: Arbeitszeit, quality: Timing 0 bis 1.
## Gibt die geleisteten Punkte zurück, 0 wenn es nicht geht.
func work(pid: int, id: int, tool: int, seconds: float, quality := 0.0) -> float:
	if id < 0 or id >= done.size() or tool < 0 or tool > 2 or busy(pid) or not is_open(id) or act(id) != tool or not is_finite(seconds) or not is_finite(quality):
		return 0.0
	if remote.is_valid():
		if supplied(pid, tool):
			remote.call(&"work", [id, tool, seconds, quality])
		return 0.0
	var me: Dictionary = players[pid]
	seconds = clampf(seconds, 0.0, 2.0)
	if me.left[tool] <= 0.0:
		if me.bag[tool] <= 0:
			return 0.0
		me.bag[tool] -= 1
		me.left[tool] += unit_seconds(pid)
		me.using[tool] = me.extra[tool] if me.gift[tool] > 0 else 0.0
		me.gift[tool] = maxi(0, me.gift[tool] - 1)
		player_changed.emit(pid)
	me.left[tool] -= seconds
	quality = clampf(quality, 0.0, 1.0)
	_notice(pid, id, tool, seconds)
	var bonus := BONUS
	if tool == Plan.HAMMER and has(pid, "ht"):
		bonus = 0.75
	var points := seconds * rate(pid, tool) * (1.0 + bonus * quality)
	if tool == Plan.SCREW:
		points *= _bits(pid, maxi(1, plan.parts[id].screws.size()))
	if tool == Plan.SAW:
		points *= _blade(pid, id)
	if tool == Plan.HAMMER and quality >= 1.0 and has(pid, "hd"):
		me.hits += 1
		if me.hits % 5 == 0:
			points *= 2.0
	busy_for += seconds
	var fade := exp(-seconds / 300.0)
	busy_for *= fade
	earned *= fade
	var along: Array[int] = []
	if tool == Plan.SAW:
		along = twins(pid, id)
	elif tool == Plan.HAMMER and has(pid, "hw"):
		along = _neighbours(id)
	for other in along:
		_apply(pid, other, points if tool == Plan.SAW else points * 0.2, quality)
	return _apply(pid, id, points, quality)


## Merken, wer wo arbeitet, und daraus das Tempo der nächsten Sekunden bestimmen
func _notice(pid: int, id: int, tool: int, seconds: float) -> void:
	var me: Dictionary = players[pid]
	var pause: float = time - me.last
	me.last = time
	if me.act != tool:
		if me.act >= 0 and has(pid, "ew"):
			me.variety = time + 20.0
		me.act = tool
	me.flow = me.flow + seconds if pause < 5.0 else 0.0
	me.whirl = clampf(me.whirl + seconds / 4.0, 0.0, 1.0) if tool == Plan.SCREW and pause < 1.0 and has(pid, "da") else 0.0
	if not _hands.has(id):
		_hands[id] = {}
	_hands[id][pid] = time
	_boost(pid, id)


func _boost(pid: int, id := -1) -> void:
	var me: Dictionary = players[pid]
	var b := 1.0
	if has(pid, "tw") and time - me.last < 5.0:
		b += 0.25 * clampf(me.flow / 60.0, 0.0, 1.0)
	if me.coffee > 0.0:
		b *= 1.2
	if me.double > 0.0:
		b *= 2.0
	if id >= 0 and has(pid, "tt"):
		for who: Variant in _hands[id]:
			if not is_same(who, pid) and time - _hands[id][who] < 2.0:
				b *= 1.15
				break
	me.boost = b
	if absf(me.boost - me.told) > 0.03:
		me.told = me.boost
		boosted.emit(pid)


## Gleiche Bretter, die beim Sägen mitgeschnitten werden
func twins(pid: int, id: int) -> Array[int]:
	var out: Array[int] = []
	var near := int(has(pid, "sp"))
	var far := 2 if has(pid, "ss") else 0
	if near + far == 0:
		return out
	var me := plan.parts[id]
	var found := []
	for p in plan.parts:
		if p.id != id and p.stage == me.stage and p.label == me.label and p.size.distance_to(me.size) < 0.02 and is_open(p.id) and step(p.id) == step(id) and act(p.id) == Plan.SAW:
			var d := p.xform.origin.distance_to(me.xform.origin)
			if d < 5.0:
				found.append([d, p.id])
	found.sort()
	for q: Array in found:
		if near > 0 and q[0] < 3.0:
			near -= 1
		elif far > 0:
			far -= 1
		else:
			continue
		out.append(q[1])
	return out


func _neighbours(id: int) -> Array[int]:
	var out: Array[int] = []
	for p in plan.parts:
		if p.id != id and is_open(p.id) and act(p.id) == Plan.HAMMER and p.xform.origin.distance_to(plan.parts[id].xform.origin) < NEXT_TO:
			out.append(p.id)
	return out


## Arbeit eines Robos für seinen Besitzer
func bot_work(pid: int, id: int, tool: int, seconds: float) -> float:
	if remote.is_valid() or not is_open(id) or act(id) != tool:
		return 0.0
	var share := 0.25 if has(pid, "rc") else (0.18 if has(pid, "rb") else (0.14 if has(pid, "ra") else 0.10))
	if has(pid, "rn") and World.is_night(clock):
		share *= 1.5
	if not _hands.has(id):
		_hands[id] = {}
	if has(pid, "tt"):
		for who: Variant in _hands[id]:
			if who is int and time - _hands[id][who] < 2.0:
				share *= 1.15
				break
	_hands[id]["bot"] = time
	return _apply(pid, id, seconds * calm_rate(pid, tool) * share * (_blade(pid, id) if tool == Plan.SAW else 1.0), 0.0, true)


## Testwelt: alle Teile wieder offen, Geld und Upgrades bleiben
func start_over() -> void:
	done.fill(0.0)
	stage = 0
	_hands.clear()
	for i in done.size():
		part_changed.emit(i)


## Der Tag läuft weiter, die Nacht doppelt so schnell. Vorspulen geschieht in einem kurzen Zeitraffer.
func pass_time(delta: float) -> void:
	var jump := clampf(skip, -delta * SKIP / 4.0, delta * SKIP / 4.0)
	skip -= jump
	clock = fposmod(clock + jump + delta / World.DAY_SECONDS * (2.0 if World.is_night(clock) else 1.0), 1.0)


## Uhrzeit vom Host: kleine Unterschiede gleicht pass_time() unmerklich aus
func set_time(now: float) -> void:
	var off := wrapf(now - clock, -0.5, 0.5)
	if absf(off) > 0.2:
		clock = now
		off = 0.0
	skip = off


const SKIP := 2.0 / 24.0                      ## in der Testwelt spult die Taste T zwei Stunden vor


## Kaffee vom Tisch neben der Werkbank
func coffee(pid: int) -> bool:
	if not has(pid, "tk"):
		return false
	if remote.is_valid():
		remote.call(&"coffee", [])
		return true
	players[pid].coffee = COFFEE
	_boost(pid)
	player_changed.emit(pid)
	return true


## Was von allein geschieht. Beim Host läuft hier alles, bei Gästen zählen nur die Uhren mit.
func tick(delta: float) -> void:
	time += delta
	for pid: int in players:
		var p: Dictionary = players[pid]
		var over: bool = p.coffee > 0.0 and p.coffee <= delta or p.double > 0.0 and p.double <= delta
		for key: String in ["coffee", "double", "drone"]:
			p[key] = maxf(0.0, p[key] - delta)
		if not remote.is_valid() and (over or p.boost > 1.0 and time - p.last > 5.0 and p.flow > 0.0):
			if time - p.last > 5.0:
				p.flow = 0.0
				p.whirl = 0.0
			_boost(pid)
	field.tick(delta)
	if remote.is_valid() or not shared.has("es") or finished():
		return
	_donation -= delta
	if _donation <= 0.0:
		_donation = 60.0
		_gain("donation", minute_wage() * (0.10 if shared.has("ef") else 0.05))


func _gain(kind: String, amount: float) -> void:
	if amount < 0.01:
		return
	money += amount
	money_changed.emit(money)
	paid.emit(kind, amount)


## Perfekt losgelassene Schraube: der Rest dieser Schraube sitzt sofort, die nächste startet mit Schwung.
func snap_screw(pid: int, id: int) -> float:
	if id < 0 or id >= done.size() or not is_open(id) or act(id) != Plan.SCREW:
		return 0.0
	if remote.is_valid():
		remote.call(&"snap_screw", [id])
		return 0.0
	var f := screw_fraction(id, pid)
	players[pid].snap = time
	players[pid].snap_part = id
	var got := _apply(pid, id, screw_points(id, pid) * (1.0 - f + _head(pid, id)), 1.0)
	return got


## So weit sitzt die nächste Schraube nach perfektem Timing schon drin.
## Bei schnellen Schraubern kleiner, sonst bliebe bis zum nächsten Loslassen keine Zeit.
func _head(pid: int, id: int) -> float:
	return clampf(0.85 - 0.45 * rate(pid, Plan.SCREW) * _bits(pid, maxi(1, plan.parts[id].screws.size())) / screw_points(id, pid), 0.0, HEAD_START)


## Serienlauf: Gleich nach einer perfekt beendeten Reihe beginnt ein Teil in der Nähe mit Vorsprung.
func can_run_on(pid: int, id: int) -> bool:
	var p: Dictionary = players[pid]
	if not has(pid, "ds") or p.snap_part < 0 or p.snap_part == id or not is_done(p.snap_part) or time - p.snap > SERIES + 0.5:
		return false
	if not is_open(id) or act(id) != Plan.SCREW or step_progress(id, step(id)) > 0.0:
		return false
	for a in plan.parts[id].screws:
		for b in plan.parts[p.snap_part].screws:
			if (plan.parts[id].xform * a.origin).distance_to(plan.parts[p.snap_part].xform * b.origin) < 1.0:
				return true
	return false


func run_on(pid: int, id: int) -> bool:
	if id < 0 or id >= done.size() or not remote.is_valid() and not can_run_on(pid, id) or not supplied(pid, Plan.SCREW):
		return false
	if remote.is_valid():
		remote.call(&"run_on", [id])
		return true
	players[pid].snap_part = -1
	_apply(pid, id, screw_points(id, pid) * _head(pid, id))
	return true


## Punkte für eine Schraube, oder für alle, die dieser Spieler zugleich eindreht
func screw_points(id: int, pid := 0) -> float:
	if is_done(id):
		return 0.0
	return plan.parts[id].steps[step(id)].pts / maxi(1, plan.parts[id].screws.size()) * (bundle(pid, id) if pid else 1)


## Wie weit die aktuelle Schraube eingedreht ist
func screw_fraction(id: int, pid := 0) -> float:
	if act(id) != Plan.SCREW:
		return 0.0
	var n := maxi(1, plan.parts[id].screws.size())
	var b := bundle(pid, id) if pid else 1
	var now := step_progress(id, step(id)) * n
	var first := floorf(now / b + 0.0001) * b
	return clampf((now - first) / minf(b, n - first), 0.0, 1.0) if first < n else 0.0


func _apply(pid: int, id: int, points: float, quality := 0.0, bot := false) -> float:
	if not is_open(id):
		return 0.0
	var tool := act(id)
	var s := step(id)
	var room: float = plan.parts[id].steps[s].pts * (1.0 - step_progress(id, s))
	points = minf(points, room)
	if room - points < 0.02:       # Rundungsreste nie stehen lassen
		points = room
	done[id] += points
	var wage := points * pay(pid, id) * (_extra(pid, tool, quality) if tool < 3 and not bot else 1.0)
	money += wage
	if not bot:
		earned += wage
	money_changed.emit(money)
	part_changed.emit(id)
	if is_done(id):
		done[id] = plan.parts[id].total()
		_hands.erase(id)
		if has(pid, "ea"):
			money += 0.10 * done[id] * pay(pid, id)
			money_changed.emit(money)
		if has(pid, "tb") and not bot and done[id] >= BIG:
			players[pid].double = BUILDER
			_boost(pid)
		part_done.emit(id)
		if tool == Plan.HAMMER and has(pid, "hk") and not _chain:
			_chain = true            # ein Nachbar, der dadurch fertig wird, stößt nicht noch weitere an
			for n in _neighbours(id):
				_apply(pid, n, 0.15 * plan.parts[n].steps[step(n)].pts, 0.0, bot)
			_chain = false
		_check_stage()
	return points


var _chain := false


func _check_stage() -> void:
	while stage < plan.stages.size():
		var n := stage_progress(stage)
		if n.x < n.y:
			return
		stage += 1
		if shared.has("ej") and not remote.is_valid():
			_gain("section", 2.0 * minute_wage())
		stage_done.emit(stage - 1)


func take(pid: int, material: int, count := 1) -> int:
	var n := mini(count, space(pid)) if carrying(pid) < 0 and field.hauling(pid) < 0 else 0
	if n > 0 and remote.is_valid():
		remote.call(&"take", [material, n])
	elif n > 0:
		add(pid, material, n)
	return maxi(n, 0)


func put_back(pid: int, material: int, count := 1) -> int:
	var n := mini(count, stock(pid)[material]) if field.hauling(pid) < 0 else 0
	if n > 0 and remote.is_valid():
		remote.call(&"put_back", [material, n])
	elif n > 0:
		add(pid, material, -n)
	return maxi(n, 0)


## Material an einen Mitspieler weitergeben. Bei seiner Arbeit bringt es dann mehr Geld.
func give(pid: int, to: int, material: int, count := 1) -> int:
	if pid == to or not players.has(to):
		return 0
	var n := mini(mini(count, players[pid].bag[material]), capacity(to) - carried(to))
	if n > 0 and remote.is_valid():
		remote.call(&"give", [to, material, n])
	elif n > 0:
		players[pid].bag[material] -= n
		players[to].bag[material] += n
		players[pid].gift[material] = mini(players[pid].gift[material], players[pid].bag[material])
		players[to].gift[material] += n
		players[to].extra[material] = 0.30 if has(pid, "vl") else (0.20 if has(pid, "va") else 0.10)
		player_changed.emit(pid)
		player_changed.emit(to)
		given.emit(pid, to, material, n)
	return maxi(n, 0)


# --- Glas ---

## Die Scheibe in den Händen dieses Spielers, sonst -1
func carrying(pid: int) -> int:
	for id: int in panes:
		if panes[id].by == pid:
			return id
	return -1


## Neue Scheibe aus dem Gestell
func pane_take(pid: int) -> bool:
	if busy(pid) or panes.size() >= MAX_PANES:
		return false
	if remote.is_valid():
		remote.call(&"pane_take", [])
		return true
	var id := _next_pane
	_next_pane += 1
	panes[id] = {"by": pid, "at": Transform3D()}
	pane_changed.emit(id)
	return true


## Abgestellte Scheibe aufheben
func pane_lift(pid: int, id: int) -> bool:
	if busy(pid) or not panes.has(id) or panes[id].by != 0:
		return false
	if remote.is_valid():
		remote.call(&"pane_lift", [id])
		return true
	panes[id].by = pid
	pane_changed.emit(id)
	return true


func pane_drop(pid: int, at: Transform3D) -> bool:
	var id := carrying(pid)
	if id < 0 or not at.is_finite():
		return false
	if remote.is_valid():
		remote.call(&"pane_drop", [at])
		return true
	panes[id] = {"by": 0, "at": at.orthonormalized()}
	pane_changed.emit(id)
	return true


## Zurück ins Gestell
func pane_return(pid: int) -> bool:
	var id := carrying(pid)
	if id < 0:
		return false
	if remote.is_valid():
		remote.call(&"pane_return", [])
		return true
	panes.erase(id)
	pane_changed.emit(id)
	return true


func pane_break(pid: int, at: Transform3D) -> bool:
	var id := carrying(pid)
	if id < 0 or not at.is_finite():
		return false
	if remote.is_valid():
		remote.call(&"pane_break", [at])
		return true
	panes.erase(id)
	pane_changed.emit(id)
	pane_broken.emit(id, at)
	return true


## Scheibe in den Rahmen setzen
func pane_set(pid: int, part: int) -> bool:
	var id := carrying(pid)
	if id < 0 or part < 0 or part >= done.size() or not is_open(part) or act(part) != Plan.PLACE:
		return false
	if remote.is_valid():
		remote.call(&"pane_set", [part])
		return true
	panes.erase(id)
	pane_changed.emit(id)
	_apply(pid, part, 1.0)
	return true


## Beim Öffnen eines Spielstands: Was jemand in der Hand hatte, holt man sich neu.
func forget_carried() -> void:
	for id: int in panes.keys():
		if panes[id].by != 0:
			panes.erase(id)
	field.forget_pushed()


## Scheiben in einer Form, die auch als JSON gespeichert werden kann
func pack_panes() -> Array:
	var out := []
	for id: int in panes:
		var t: Transform3D = panes[id].at
		out.append([id, panes[id].by, t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y])
	return out


func unpack_panes(list: Array) -> void:
	var old := panes
	panes = {}
	for q: Variant in list:
		if q is Array and q.size() == 6 and panes.size() < MAX_PANES:
			panes[int(q[0])] = {"by": int(q[1]), "at": Transform3D(Basis(Vector3.UP, float(q[5])), Vector3(q[2], q[3], q[4]))}
			_next_pane = maxi(_next_pane, int(q[0]) + 1)
	for id: int in old:
		if not panes.has(id):
			pane_changed.emit(id)
	for id: int in panes:
		if not old.has(id) or old[id] != panes[id]:
			pane_changed.emit(id)


## Für Testläufe: den offenen Arbeitsgang eines Teils ein Stück weiterbringen
func push(pid: int, id: int, seconds := 2.0) -> void:
	if act(id) == Plan.PLACE:
		pane_take(pid)
		pane_set(pid, id)
	elif act(id) >= 0:
		players[pid].bag[act(id)] = maxi(players[pid].bag[act(id)], 5)
		work(pid, id, act(id), seconds)


func can_buy(pid: int, id: String) -> bool:
	var u := Upgrades.find(id)
	if u.is_empty() or has(pid, id) and id != "eg" or money < price(pid, id):
		return false
	for n: String in u.need:
		if not has(pid, n):
			return false
	return true


func buy(pid: int, id: String) -> bool:
	if not can_buy(pid, id):
		return false
	if remote.is_valid():
		remote.call(&"buy", [id])
		return false
	money -= price(pid, id)
	_own(pid, id)
	money_changed.emit(money)
	return true


func _own(pid: int, id: String) -> void:
	if Upgrades.find(id).get("shared", false):
		shared[id] = true
	else:
		players[pid].up[id] = true
		players[pid].gold += int(id == "eg")
	field._roster = 0.0          # Schubkarre und Robos kommen gleich
	player_changed.emit(pid)
	bought.emit(pid, id)


# --- Netz ---

## Bitte eines Gastes beim Host ausführen. Was nicht passt, wird übergangen.
func request(pid: int, what: StringName, a: Array) -> void:
	if not players.has(pid):
		return
	var kinds := {&"work": [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT], &"snap_screw": [TYPE_INT], &"take": [TYPE_INT, TYPE_INT],
		&"put_back": [TYPE_INT, TYPE_INT], &"give": [TYPE_INT, TYPE_INT, TYPE_INT], &"buy": [TYPE_STRING],
		&"pane_take": [], &"pane_lift": [TYPE_INT], &"pane_drop": [TYPE_TRANSFORM3D], &"pane_return": [], &"pane_break": [TYPE_TRANSFORM3D], &"pane_set": [TYPE_INT],
		&"coffee": [], &"run_on": [TYPE_INT]}
	var things := {&"place": [TYPE_INT, TYPE_TRANSFORM3D], &"grab": [TYPE_INT], &"set_auto": [TYPE_INT, TYPE_BOOL], &"let_go": [TYPE_TRANSFORM3D], &"unload": [TYPE_INT, TYPE_INT, TYPE_INT], &"fill": [TYPE_INT, TYPE_INT, TYPE_INT],
		&"set_zip": [TYPE_VECTOR3, TYPE_VECTOR3], &"call_lift": [TYPE_INT], &"order": [TYPE_VECTOR3], &"call_drone": [TYPE_INT, TYPE_INT], &"unroll": [TYPE_TRANSFORM3D], &"roll_up": []}
	kinds.merge(things)
	if not kinds.has(what) or a.map(func(v: Variant) -> int: return typeof(v)) != kinds[what]:
		return
	var material: int = {&"take": 0, &"put_back": 0, &"give": 1, &"unload": 1, &"fill": 1, &"call_drone": 1}.get(what, -1)
	if material >= 0 and (a[material] < 0 or a[material] > 2):
		return
	for v: Variant in a:             # Mengen und Nummern sind nie negativ
		if v is int and v < 0:
			return
	if things.has(what):
		field.callv(what, [pid] + a)
	else:
		callv(what, [pid] + a)


## Vorrat eines Spielers in Kurzform: Tasche, angefangene Stücke und was sein Tempo gerade ändert
func pockets(pid: int) -> PackedFloat32Array:
	var p: Dictionary = players[pid]
	return PackedFloat32Array(p.bag + p.left + [p.boost, p.whirl, p.coffee, p.double, p.drone])


## Änderungen vom Host übernehmen: parts und values gehören zusammen, dazu Kasse, Taschen und neue Upgrades
func apply(parts: PackedInt32Array, values: PackedFloat32Array, purse: float, bags: Dictionary, owned: Array) -> void:
	money = purse
	for pid: int in bags:
		join(pid)
		var b: PackedFloat32Array = bags[pid]
		if b.size() != 11:
			continue
		players[pid].bag = [int(b[0]), int(b[1]), int(b[2])]
		players[pid].left = [b[3], b[4], b[5]]
		for i in 5:
			players[pid][["boost", "whirl", "coffee", "double", "drone"][i]] = b[6 + i]
		player_changed.emit(pid)
	for o: Array in owned:
		join(o[0])
		_own(o[0], o[1])
	for i in mini(parts.size(), values.size()):
		var id := parts[i]
		if id < 0 or id >= done.size():
			continue
		var before := is_done(id)
		done[id] = values[i]
		part_changed.emit(id)
		if is_done(id) and not before:
			part_done.emit(id)
			_check_stage()
	money_changed.emit(money)


# --- Spielstand ---

func to_dict() -> Dictionary:
	var who := {}
	for pid: int in players:
		var p: Dictionary = players[pid]
		who[str(pid)] = {"up": p.up.keys(), "bag": p.bag.duplicate(), "left": p.left.duplicate(), "gold": p.gold}
	return {"format": FORMAT, "plan": Plan.VERSION, "kind": String(plan.kind), "done": Array(done), "money": money, "clock": clock, "shared": shared.keys(), "panes": pack_panes(), "field": field.pack(), "wage": [earned, busy_for], "peaceful": peaceful, "players": who}


func from_dict(d: Dictionary) -> bool:
	if int(d.get("format", 0)) != FORMAT or int(d.get("plan", 0)) not in range(1, Plan.VERSION + 1) or str(d.get("kind", Plan.HOUSE)) != plan.kind or d.done.size() != done.size():
		return false
	for i in done.size():
		var points := float(d.done[i])
		if int(d.plan) == 1 and plan.parts[i].shape == &"glass" and points > 0.0:
			points += 1.0        # vor Version 2 gab es das Einsetzen noch nicht
		if int(d.plan) < 3 and plan.parts[i].was > 0.0:      # Teile, die seit Version 3 länger dauern
			points *= plan.parts[i].total() / plan.parts[i].was
		done[i] = clampf(points, 0.0, plan.parts[i].total())
	money = float(d.money)
	clock = float(d.clock)
	peaceful = bool(d.get("peaceful", false))
	players.clear()
	shared.clear()
	unpack_panes(d.get("panes", []))
	var wage: Array = d.get("wage", [0.0, 0.0])
	earned = float(wage[0])
	busy_for = float(wage[1])
	for u in d.get("shared", []):
		shared[str(u)] = true
	for key: String in d.players:
		var p: Dictionary = d.players[key]
		var up := {}
		for u in p.up:
			if Upgrades.find(str(u)).get("shared", false):       # der Kaffee gehörte früher einem allein
				shared[str(u)] = true
			else:
				up[str(u)] = true
		var me := _fresh()
		me.up = up
		me.bag = [int(p.bag[0]), int(p.bag[1]), int(p.bag[2])]
		me.left = [float(p.left[0]), float(p.left[1]), float(p.left[2])]
		me.gold = int(p.get("gold", 0))
		players[int(key)] = me
	stage = 0
	while stage < plan.stages.size() and stage_progress(stage).x == stage_progress(stage).y:
		stage += 1
	field.unpack(d.get("field", []))
	return true
