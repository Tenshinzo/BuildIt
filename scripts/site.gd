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
const RATE := [[1.0, 1.7, 2.8, 4.5, 7.0], [0.65, 1.0, 1.5, 2.2, 3.4], [0.65, 1.0, 1.5, 2.2, 3.4], [], [1.0, 1.5, 2.3]]     ## Punkte pro Sekunde je Tätigkeit und Stufe
const TOOL_UPGRADE := [["h2", "h3", "h4", "h5"], ["s2", "s3", "s4", "s5"], ["d2", "d3", "d4", "d5"]]
const PAY: Array[float] = [0.7, 1.6, 3.5, 7.0, 9.0] ## Muttern pro Punkt am Haus, spätere Abschnitte zahlen besser. Andere Baupläne haben eigene Löhne in wages
const HEAD_START := 0.35                       ## so weit ist die nächste Schraube nach perfektem Timing schon drin
const USE := 1.35                              ## Grundverbrauch an Stein, Holz und Schrauben, hier nachstellen
const UNIT_SECONDS := 5.0 / USE                ## So lange reicht ein Stück Material
const BONUS := 0.5                             ## Bestes Timing: 50 % mehr Tempo
const BAG := 30
const COFFEE := 180.0
const BUILDER := 10.0                          ## so lange hält der Schwung nach einem großen Teil
const BIG := 9.0                               ## ab so vielen Punkten gilt ein Bauteil als groß
const NEXT_TO := 1.5                           ## so nah liegen Nachbarteile
const SERIES := 3.0                            ## Sekunden bis zum Klick auf das nächste Teil beim Serienlauf
const FRAGILE := 1.2                           ## fällt Glas tiefer, zerbricht es
const MAX_PANES := 20                          ## so viele lose Scheiben gibt es höchstens gleichzeitig
const MAX_STEEL := 30                          ## und so viele lose Stahlteile
const GLASS := 0                               ## was in den Gestellen steht und einzeln getragen wird
const BEAM := 1
const PLATE := 2
const HAUL := 0.34                             ## Punkte je Meter Weg mit Stahl am Bahnhof. So lange braucht man beladen, also zählt der Hinweg wie Arbeit mit der Hand

var plan: Plan
var done := PackedFloat32Array()               ## geleistete Punkte je Bauteil
var turned := {}                               ## Bauteil -> wie weit jede seiner Schrauben sitzt, solange dort geschraubt wird
var money := 0.0
var skip := 0.0                               ## so viel Tageszeit vergeht gerade zusätzlich im Zeitraffer
var clock := 0.42                              ## Tageszeit, 0 bis 1
var players := {}                              ## pid -> {up: {id: true}, bag: [3], left: [3]}
var stage := 0
var peaceful := false                         ## niemand kann andere schubsen, stellt der Host im Menü ein
## Lose Glasscheiben und Stahlteile: Nummer -> {kind: GLASS, BEAM oder PLATE, n: Stück in den Händen oder auf dem Stapel, by: Spieler oder 0, at: Mitte der Unterkante, wenn sie abgestellt ist,
## fall: Höhe, aus der sie gerade auf "at" fällt, t: seit wann, safe: kommt auf jeden Fall heil an}
var panes := {}
var tally := Tally.new()                       ## Werte für die Tafel am Ende
var _next_pane := 1
const FOLLOW := 0.75                           ## Preis eines persönlichen Upgrades, das ein Mitspieler schon hat, als Anteil
var gold := 0                                 ## so oft wurde die Goldene Kelle gekauft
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


## Andere Baustelle, noch ohne Arbeit. Alles, was mit diesem Site-Objekt verbunden ist, bleibt es.
func replan(p: Plan) -> void:
	plan = p
	done.clear()
	done.resize(p.parts.size())
	turned.clear()
	_hands.clear()
	stage = 0
	field.forget_plan()


func join(pid: int) -> void:
	if not players.has(pid):
		players[pid] = _fresh()


## boost: Tempo durch Kaffee, Schwung und Mitspieler. whirl: Schwungrad beim Schrauben, 0 bis 1.
## gift: geschenktes Material, das noch in der Tasche ist, mit seinem Zuschlag.
static func _fresh() -> Dictionary:
	return {"up": {}, "bag": [0, 0, 0], "left": [0.0, 0.0, 0.0], "gift": [0, 0, 0], "extra": [0.0, 0.0, 0.0], "using": [0.0, 0.0, 0.0],
		"boost": 1.0, "whirl": 0.0, "coffee": 0.0, "double": 0.0, "drone": 0.0,
		"flow": 0.0, "last": -100.0, "act": -1, "variety": -100.0, "hits": 0, "snap": -100.0, "snap_part": -1, "told": 1.0}


func present() -> Array:
	return crew if crew else players.keys()


# --- Abfragen ---

func has(pid: int, upgrade: String) -> bool:
	return players[pid].up.has(upgrade) or shared.has(upgrade) or Upgrades.BASIC.has(upgrade)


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
	return (1.4 if p.cut_of(step(id)).get("mode") == &"curve" and has(pid, "sb") else 1.0) * (2.5 if p.kin() == &"stone" and has(pid, "sd") else 1.0)


func _bits(pid: int, n: int) -> int:
	return n if has(pid, "dm") else (mini(2, n) if has(pid, "dz") else 1)


## Werkzeugstufe 0 bis 4, beim Schweißen 0 bis 2
func tier(pid: int, act: int) -> int:
	if act == Plan.WELD:
		return 2 if has(pid, "w5") else int(has(pid, "w4"))
	for i in range(4, 0, -1):
		if has(pid, TOOL_UPGRADE[act][i - 1]):
			return i
	return 0


## Muttern pro Punkt an diesem Bauteil
func pay(pid: int, id: int) -> float:
	return plan.wages[plan.parts[id].stage] * plan.pay * (1.0 + Upgrades.sum(self, pid, {"e1": 0.10, "e2": 0.15, "e3": 0.25, "e4": 0.25, "e5": 0.30}) + 0.05 * gold)


## Muttern für den Weg, auf dem dieses Stahlteil vom Regal hergetragen wurde. Am Haus liegt alles nah beieinander.
func haul(pid: int, id: int) -> float:
	var p := plan.parts[id]
	if plan.kind != Plan.STATION or p.piece() == GLASS:
		return 0.0
	var way := p.xform.origin - World.DEPOT - Yard.STEEL
	return HAUL * Vector2(way.x, way.z).length() * pay(pid, id)


## Zuschläge, die von der Arbeit selbst abhängen
func _extra(pid: int, act: int, quality: float) -> float:
	var p: Dictionary = players[pid]
	return (1.0 + 0.25 * quality if has(pid, "ep") else 1.0) * (1.2 if has(pid, "ew") and time < p.variety else 1.0) * (1.0 + p.using[act] if act < 3 else 1.0)


## Was eine Minute Arbeit gerade einbringt
func minute_wage() -> float:
	return 60.0 * earned / busy_for if busy_for > 5.0 else 0.0


## Hat ein anderer in diesem Spielstand das persönliche Upgrade schon? Auch wer gerade nicht da ist, zählt.
func follows(pid: int, id: String) -> bool:
	return players.keys().any(func(other: int) -> bool: return other != pid and players[other].up.has(id))


func price(pid: int, id: String) -> float:
	var full: float = Upgrades.find(id).price
	if id == "eg":
		full *= pow(1.5, gold)
	if follows(pid, id):
		full = roundf(full * FOLLOW / 10.0) * 10.0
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


## Woraus man gerade nimmt und wohin man lädt: die getragene Kiste oder die Tasche
func stock(pid: int) -> Array:
	var id := field.hauling(pid)
	return field.things[id].bag if id >= 0 else players[pid].bag


func space(pid: int) -> int:
	var id := field.hauling(pid)
	return field.room(id) - field.load_of(id) if id >= 0 else capacity(pid) - carried(pid)


func add(pid: int, material: int, count: int) -> void:
	stock(pid)[material] += count
	if field.hauling(pid) >= 0:
		field.changed.emit()
	else:
		var p: Dictionary = players[pid]
		p.gift[material] = mini(p.gift[material], p.bag[material])
	player_changed.emit(pid)


## Beide Hände voll: Glas, Stahl, Kiste oder Stahlwagen
func busy(pid: int) -> bool:
	return carrying(pid) >= 0 or field.hands(pid) >= 0 or field.freight.carried(pid) >= 0


## Hat hier gerade jemand selbst Hand angelegt?
func touched(id: int) -> bool:
	if _hands.has(id):
		for who: Variant in _hands[id]:
			if who is int and time - _hands[id][who] < 4.0:
				return true
	return false


## Kostet der offene Arbeitsgang Material? Steht das Teil schon, ist das Nachsägen frei, und das Einschlagen einer Stütze auch.
func costs(id: int) -> bool:
	return act(id) < Plan.PLACE and (act(id) == Plan.SCREW or step(id) == 0)


## Reicht das Material für den nächsten Handgriff, bei einem bestimmten Bauteil oder überhaupt?
func supplied(pid: int, act: int, id := -1) -> bool:
	return players[pid].left[act] > 0.0 or players[pid].bag[act] > 0 or id >= 0 and not costs(id)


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

## Arbeit an einem Bauteil. seconds: Arbeitszeit, quality: Timing 0 bis 1, screw: welche Schraube, -1 nimmt die erste offene.
## Gibt die geleisteten Punkte zurück, 0 wenn es nicht geht.
func work(pid: int, id: int, tool: int, seconds: float, quality := 0.0, screw := -1) -> float:
	if id < 0 or id >= done.size() or tool < 0 or tool > 2 or busy(pid) or not is_open(id) or act(id) != tool or not is_finite(seconds) or not is_finite(quality):
		return 0.0
	if tool == Plan.SCREW and screw >= 0 and block_done(id, pid, screw):      # die sitzt schon
		return 0.0
	var free := not costs(id)
	if remote.is_valid():
		if supplied(pid, tool, id):
			remote.call(&"work", [id, tool, seconds, quality, maxi(0, open_screw(id) if tool == Plan.SCREW and screw < 0 else screw)])
		return 0.0
	var me: Dictionary = players[pid]
	seconds = clampf(seconds, 0.0, 2.0)
	if me.left[tool] <= 0.0 and not free:
		if me.bag[tool] <= 0:
			return 0.0
		me.bag[tool] -= 1
		me.left[tool] += unit_seconds(pid)
		me.using[tool] = me.extra[tool] if me.gift[tool] > 0 else 0.0
		me.gift[tool] = maxi(0, me.gift[tool] - 1)
		player_changed.emit(pid)
	if not free:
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
	return _apply(pid, id, points, quality, false, screw)


## Schweißen an einer Naht, dafür braucht es kein Material. quality: wie ruhig der Brenner geführt wird
func weld(pid: int, id: int, seam: int, seconds: float, quality := 0.0) -> float:
	if not weldable(pid, id, seam) or not is_finite(seconds) or not is_finite(quality):
		return 0.0
	if remote.is_valid():
		remote.call(&"weld", [id, seam, seconds, quality])
		return 0.0
	seconds = clampf(seconds, 0.0, 2.0)
	quality = clampf(quality, 0.0, 1.0)
	_notice(pid, id, Plan.WELD, seconds)
	busy_for += seconds
	var fade := exp(-seconds / 300.0)
	busy_for *= fade
	earned *= fade
	return _join(pid, id, seam, seconds * rate(pid, Plan.WELD) * (1.0 + BONUS * quality), quality)


func weldable(pid: int, id: int, seam: int) -> bool:
	return id >= 0 and id < done.size() and is_open(id) and act(id) == Plan.WELD and seam >= 0 and seam < plan.parts[id].seams.size() and turns(id)[seam] < 1.0 and not busy(pid)


## Punktschweißen: Eine kurze Naht ist mit einem Klick fertig.
func can_spot(pid: int, id: int, seam: int) -> bool:
	return weldable(pid, id, seam) and has(pid, "wp") and seam_length(id, seam) <= Plan.SHORT


func spot_weld(pid: int, id: int, seam: int) -> bool:
	if not can_spot(pid, id, seam):
		return false
	if remote.is_valid():
		remote.call(&"spot_weld", [id, seam])
		return true
	_notice(pid, id, Plan.WELD, 0.2)
	_join(pid, id, seam, plan.parts[id].steps[step(id)].pts, 1.0)
	return true


func seam_length(id: int, seam: int) -> float:
	return plan.parts[id].seams[seam].a.distance_to(plan.parts[id].seams[seam].b)


## Mit der Doppelnaht wird die Naht genau gegenüber mitgeschweißt.
func _join(pid: int, id: int, seam: int, points: float, quality: float, bot := false) -> float:
	var all := plan.parts[id].seams
	var got := _apply(pid, id, points, quality, bot, seam)
	var twin := seam ^ 1
	if has(pid, "wd") and twin < all.size() and all[twin].n.dot(all[seam].n) < -0.9 and is_open(id) and turns(id)[twin] < 1.0:
		got += _apply(pid, id, points, quality, bot, twin)
	return got


## Punkte auf eine Naht geben
func _fuse(id: int, points: float, seam: int) -> float:
	var t := turns(id)
	var s := _screw_step(id)
	var per: float = plan.parts[id].steps[s].pts / t.size()
	if seam < 0 or seam >= t.size():
		seam = maxi(open_screw(id), 0)
	var room := (1.0 - t[seam]) * per
	var put := minf(points, room)
	if room - put < 0.02:
		put = room
		t[seam] = 1.0
	else:
		t[seam] += put / per
	_note_turns(id, s, t, per)
	return put


func _note_turns(id: int, s: int, t: PackedFloat32Array, per: float) -> void:
	turned[id] = t
	var sum := 0.0
	for f in t:
		sum += f
	var before := 0.0
	for k in s:
		before += plan.parts[id].steps[k].pts
	done[id] = before + sum * per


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
		if p.id != id and is_open(p.id) and act(p.id) == Plan.HAMMER and (p.xform.origin.distance_to(plan.parts[id].xform.origin) < NEXT_TO or _touching(p, plan.parts[id])):
			out.append(p.id)
	return out


## Liegen zwei Teile Kante an Kante? Bei großen Platten und Steinen sind die Mitten dafür zu weit auseinander. Nur über Eck zählt nicht.
static func _touching(a: Plan.Part, b: Plan.Part) -> bool:
	if a.xform.origin.distance_to(b.xform.origin) > (a.size.length() + b.size.length()) * 0.5 + 0.1:
		return false
	for q: Array in [[a, b], [b, a]]:
		var box: AABB = (q[0].xform.affine_inverse() * q[1].xform) * AABB(q[1].size * -0.5, q[1].size)
		var beside := 0
		for i in 3:
			var gap: float = maxf(box.position[i] - q[0].size[i] * 0.5, -q[0].size[i] * 0.5 - box.end[i])
			if gap > 0.1:
				return false
			beside += int(gap > -0.03)
		if beside > 1:
			return false
	return true


## Arbeit eines Robos für seinen Besitzer
func bot_work(pid: int, id: int, tool: int, seconds: float, screw := -1) -> float:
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
	if tool == Plan.WELD:
		return _join(pid, id, maxi(open_screw(id), 0), seconds * calm_rate(pid, tool) * share, 0.0, true)
	return _apply(pid, id, seconds * calm_rate(pid, tool) * share * (_blade(pid, id) if tool == Plan.SAW else 1.0), 0.0, true, screw)


## Testwelt: alle Teile wieder offen, Geld und Upgrades bleiben
func start_over() -> void:
	done.fill(0.0)
	turned.clear()
	stage = 0
	_hands.clear()
	tally.clear()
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
	_fall(delta)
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


## Perfekt losgelassene Schraube: der Rest dieser Schraube sitzt sofort, die nächstgelegene startet mit Schwung.
func snap_screw(pid: int, id: int, screw := -1) -> float:
	if id < 0 or id >= done.size() or not is_open(id) or act(id) != Plan.SCREW:
		return 0.0
	if screw < 0:
		screw = open_screw(id)
	if screw >= plan.parts[id].screws.size() or block_done(id, pid, screw):
		return 0.0
	if remote.is_valid():
		remote.call(&"snap_screw", [id, screw])
		return 0.0
	players[pid].snap = time
	players[pid].snap_part = id
	var got := _apply(pid, id, screw_points(id, pid, screw) * (1.0 - screw_fraction(id, pid, screw)) + 0.001, 1.0, false, screw)
	if act(id) == Plan.SCREW and is_open(id):
		screw = near_screw(id, screw_at(id, screw))
		got += _apply(pid, id, screw_points(id, pid, screw) * _head(pid, id, screw), 1.0, false, screw)
	return got


## So weit sitzt die nächste Schraube nach perfektem Timing schon drin.
## Bei schnellen Schraubern kleiner, sonst bliebe bis zum nächsten Loslassen keine Zeit.
func _head(pid: int, id: int, screw: int) -> float:
	return clampf(0.85 - 0.45 * rate(pid, Plan.SCREW) * _bits(pid, maxi(1, plan.parts[id].screws.size())) / screw_points(id, pid, screw), 0.0, HEAD_START)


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


func run_on(pid: int, id: int, screw := -1) -> bool:
	if id < 0 or id >= done.size() or not remote.is_valid() and not can_run_on(pid, id) or not supplied(pid, Plan.SCREW):
		return false
	if remote.is_valid():
		remote.call(&"run_on", [id, maxi(screw, 0)])
		return true
	players[pid].snap_part = -1
	screw = clampi(screw, 0, plan.parts[id].screws.size() - 1)
	_apply(pid, id, screw_points(id, pid, screw) * _head(pid, id, screw), 0.0, false, screw)
	return true


# Jede Schraube hat ihren eigenen Fortschritt, man darf überall anfangen. Wer mehrere zugleich dreht, bekommt
# immer denselben Block: Schrauben, die im Bauplan nebeneinander stehen. Bei Stahl zählen turns() und turned die Nähte.

## Wie weit jede Schraube sitzt, 0 bis 1. Ist nichts vermerkt, etwa bei älteren Spielständen, sind sie der Reihe nach drin.
func turns(id: int) -> PackedFloat32Array:
	var n := _marks(id)
	var now := step_progress(id, _screw_step(id)) * n
	if turned.has(id):
		var sum := 0.0
		for f: float in turned[id]:
			sum += f
		if absf(sum - now) < 0.02:
			return turned[id]
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = clampf(now - i, 0.0, 1.0)
		if out[i] > 0.9995:
			out[i] = 1.0
	return out


func _marks(id: int) -> int:
	return maxi(plan.parts[id].screws.size(), plan.parts[id].seams.size())


func _screw_step(id: int) -> int:
	for i in plan.parts[id].steps.size():
		if plan.parts[id].steps[i].act in [Plan.SCREW, Plan.WELD]:
			return i
	return 0


func screw_at(id: int, screw: int) -> Vector3:
	return plan.parts[id].xform * plan.parts[id].screws[screw].origin


## Erste offene Schraube in der Reihenfolge des Bauplans, sonst -1
func open_screw(id: int) -> int:
	var t := turns(id)
	for i in t.size():
		if t[i] < 1.0:
			return i
	return -1


## Offene Schraube, die dieser Stelle am nächsten liegt, sonst -1
func near_screw(id: int, at: Vector3) -> int:
	var t := turns(id)
	var best := -1
	var least := INF
	for i in t.size():
		var far := screw_at(id, i).distance_to(at)
		if t[i] < 1.0 and far < least - 0.001:
			least = far
			best = i
	return best


## Der Block, den dieser Spieler mit dieser Schraube zugleich dreht: erste Schraube und Anzahl
func block(id: int, pid: int, screw: int) -> Vector2i:
	var b := bundle(pid, id) if pid else 1
	var first := screw / b * b
	return Vector2i(first, mini(b, plan.parts[id].screws.size() - first))


func block_done(id: int, pid: int, screw: int) -> bool:
	return screw >= plan.parts[id].screws.size() or screw_fraction(id, pid, screw) >= 1.0


## Punkte für diese Schraube, oder für alle, die dieser Spieler zugleich eindreht
func screw_points(id: int, pid: int, screw: int) -> float:
	return plan.parts[id].steps[_screw_step(id)].pts / plan.parts[id].screws.size() * block(id, pid, screw).y


## Wie weit sie eingedreht sind, im Schnitt
func screw_fraction(id: int, pid: int, screw: int) -> float:
	var t := turns(id)
	var b := block(id, pid, screw)
	var sum := 0.0
	for i in range(b.x, b.x + b.y):
		sum += t[i]
	return sum / b.y


## Punkte auf die Schrauben verteilen. Ohne genannte Schraube geht es der Reihe nach weiter, bis alles verbraucht ist.
func _turn(pid: int, id: int, points: float, screw: int) -> float:
	var t := turns(id)
	var s := _screw_step(id)
	var per: float = plan.parts[id].steps[s].pts / t.size()
	var used := 0.0
	var i := screw if screw >= 0 else open_screw(id)
	while i >= 0 and i < t.size() and points > 0.0:
		var b := block(id, pid, i)
		var open := range(b.x, b.x + b.y).filter(func(k: int) -> bool: return t[k] < 1.0)
		while not open.is_empty() and points > 0.0:
			var share := points / open.size()
			for k: int in open.duplicate():
				var room := (1.0 - t[k]) * per
				var put := minf(share, room)
				if room - put < 0.02:        # Rundungsreste nie stehen lassen
					put = room
					t[k] = 1.0
					open.erase(k)
				else:
					t[k] += put / per
				used += put
				points -= put
		if screw >= 0:
			break
		i = -1
		for k in t.size():
			if t[k] < 1.0:
				i = k
				break
	_note_turns(id, s, t, per)
	return used


func _apply(pid: int, id: int, points: float, quality := 0.0, bot := false, screw := -1) -> float:
	if not is_open(id):
		return 0.0
	var tool := act(id)
	var s := step(id)
	if tool == Plan.SCREW:
		points = _turn(0 if bot else pid, id, points, screw)
	elif tool == Plan.WELD:
		points = _fuse(id, points, screw)
	else:
		var room: float = plan.parts[id].steps[s].pts * (1.0 - step_progress(id, s))
		points = minf(points, room)
		if room - points < 0.02:       # Rundungsreste nie stehen lassen
			points = room
		done[id] += points
	var wage := points * pay(pid, id) * (_extra(pid, tool, quality) if tool != Plan.PLACE and not bot else 1.0)
	money += wage
	if not bot:
		earned += wage
		tally.add(pid, "nuts", wage)
	money_changed.emit(money)
	part_changed.emit(id)
	if is_done(id):
		done[id] = plan.parts[id].total()
		_hands.erase(id)
		turned.erase(id)
		if has(pid, "ea"):
			money += 0.10 * done[id] * pay(pid, id)
			money_changed.emit(money)
		if has(pid, "tb") and not bot and done[id] >= BIG:
			players[pid].double = BUILDER
			_boost(pid)
		if not bot:
			tally.add(pid, "parts")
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
		if not remote.is_valid():
			_clear_scaffold()
		if shared.has("ej") and not remote.is_valid():
			_gain("section", 2.0 * minute_wage())
		stage_done.emit(stage - 1)


## Am Haus stehen die Gerüste nur, solange am Dach gebaut wird. Am Bahnhof kommen sie für das Stahldach noch einmal.
func scaffold() -> bool:
	return plan.kind in Plan.SITES and stage == 2 or plan.kind == Plan.STATION and stage == Station.STEEL or plan.kind == Plan.TEST


## Das Gerüst ist weg: Was darauf stand, kommt heil auf den Boden.
func _clear_scaffold() -> void:
	if plan.kind not in Plan.SITES or stage < 3 or scaffold():
		return
	field.clear_scaffold()
	for id: int in panes:
		var at: Vector3 = panes[id].at.origin
		if panes[id].by == 0 and field.on_scaffold(at):
			pane_sink(id, Vector3(at.x, field.ground(at), at.z))


func take(pid: int, material: int, count := 1) -> int:
	var n := mini(count, space(pid)) if carrying(pid) < 0 else 0
	if n > 0 and remote.is_valid():
		remote.call(&"take", [material, n])
	elif n > 0:
		add(pid, material, n)
	return maxi(n, 0)


func put_back(pid: int, material: int, count := 1) -> int:
	var n := mini(count, stock(pid)[material])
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

## Die Scheibe oder das Stahlteil in den Händen dieses Spielers, auch am anderen Ende, sonst -1
func carrying(pid: int) -> int:
	if pid == 0:
		return -1
	for id: int in panes:
		if panes[id].by == pid or panes[id].with == pid:
			return id
	return -1


static func _pane(by: int, at: Transform3D, fall := 0.0, safe := false, kind := GLASS, n := 1) -> Dictionary:
	return {"kind": kind, "n": n, "by": by, "with": 0, "at": at, "fall": fall, "t": 0.0, "safe": safe}


## Was dieser Spieler in den Händen hat: GLASS, BEAM oder PLATE, sonst -1
func holds(pid: int) -> int:
	var id := carrying(pid)
	return panes[id].kind if id >= 0 else -1


## Steckt der Spieler noch ein Stück davon dazu? Zwei auf einmal trägt nur, wer das Exoskelett hat, und nur Stahl.
func can_hold(pid: int, kind: int, n := 1) -> bool:
	if not busy(pid):
		return true
	var id := carrying(pid)
	return id >= 0 and kind != GLASS and panes[id].kind == kind and panes[id].n + n <= 2 and has(pid, "wx")


## Lose Stücke aus Glas oder aus Stahl
func loose(steel: bool) -> int:
	var sum := 0
	for id: int in panes:
		if (panes[id].kind != GLASS) == steel:
			sum += panes[id].n
	return sum


## Wer das andere Ende hält, 0 ohne
func partner(pid: int) -> int:
	var id := carrying(pid)
	return 0 if id < 0 or panes[id].with == 0 else (panes[id].with if panes[id].by == pid else panes[id].by)


func paired(pid: int) -> bool:
	return partner(pid) != 0


## Das freie Ende eines Stahlteils nehmen, das ein Mitspieler trägt. Beide sind dann gleichberechtigt.
func pane_join(pid: int, to: int) -> bool:
	var id := carrying(to)
	if to == pid or busy(pid) or id < 0 or panes[id].kind == GLASS or panes[id].with != 0:
		return false
	if remote.is_valid():
		remote.call(&"pane_join", [to])
		return true
	panes[id].with = pid
	pane_changed.emit(id)
	return true


## Das eigene Ende loslassen, der andere trägt allein weiter. Wer schon allein trägt, behält das Teil.
func pane_leave(pid: int) -> bool:
	if not paired(pid):
		return false
	if remote.is_valid():
		remote.call(&"pane_leave", [])
		return true
	var id := carrying(pid)
	if panes[id].by == pid:
		panes[id].by = panes[id].with
	panes[id].with = 0
	pane_changed.emit(id)
	return true


## Geht man mit dem, was man trägt, langsamer?
func slowed(pid: int) -> bool:
	return holds(pid) > GLASS and not has(pid, "wm") and not paired(pid)


## Neue Scheibe, neuer Stahlträger oder neue Stahlplatte aus dem Gestell
func pane_take(pid: int, kind := GLASS) -> bool:
	if kind < GLASS or kind > PLATE or not can_hold(pid, kind) or loose(kind != GLASS) >= (MAX_PANES if kind == GLASS else MAX_STEEL):
		return false
	if remote.is_valid():
		remote.call(&"pane_take", [kind])
		return true
	hand(pid, kind)
	return true


## Ein Stück in die Hände geben, zu dem anderen dazu oder allein
func hand(pid: int, kind: int) -> void:
	var id := carrying(pid)
	if id >= 0:
		panes[id].n += 1
	else:
		id = _add_piece(pid, kind, Transform3D())
	pane_changed.emit(id)


func _add_piece(by: int, kind: int, at: Transform3D) -> int:
	var id := _next_pane
	_next_pane += 1
	panes[id] = _pane(by, at, 0.0, false, kind)
	return id


## Abgestellte Scheibe aufheben
func pane_lift(pid: int, id: int) -> bool:
	if not panes.has(id) or panes[id].by != 0 or panes[id].fall > 0.0:
		return false
	var take: int = panes[id].n if has(pid, "wx") and not busy(pid) else 1
	if not can_hold(pid, panes[id].kind, take):
		return false
	if remote.is_valid():
		remote.call(&"pane_lift", [id])
		return true
	var mine := carrying(pid)
	if mine >= 0:
		panes[mine].n += take
		pane_changed.emit(mine)
	elif take < panes[id].n:             # vom Stapel nur das oberste
		pane_changed.emit(_add_piece(pid, panes[id].kind, panes[id].at))
	if mine >= 0 or take < panes[id].n:
		_use_up(id, take)
		return true
	panes[id].by = pid
	pane_changed.emit(id)
	return true


## Loslassen. at: wo sie am Boden ankommt, fall: wie tief sie bis dahin fällt
func pane_drop(pid: int, at: Transform3D, fall := 0.0) -> bool:
	var id := carrying(pid)
	if id < 0 or not at.is_finite() or not is_finite(fall):
		return false
	if remote.is_valid():
		remote.call(&"pane_drop", [at, fall])
		return true
	if panes[id].with != 0:
		return pane_leave(pid)
	panes[id] = _pane(0, at.orthonormalized(), clampf(fall, 0.0, 200.0), false, panes[id].kind, panes[id].n)
	pane_changed.emit(id)
	return true


## Eine Scheibe, unter der nichts mehr steht, sinkt heil auf den Boden.
func pane_sink(id: int, to: Vector3) -> void:
	var at: Transform3D = panes[id].at
	var fall := at.origin.y - to.y
	at.origin = to
	panes[id] = _pane(0, at, maxf(fall, 0.0), true, panes[id].kind, panes[id].n)
	pane_changed.emit(id)


## Wie hoch eine fallende Scheibe noch über ihrem Ziel ist
static func pane_height(pane: Dictionary) -> float:
	return maxf(0.0, pane.fall - 4.9 * pane.t * pane.t)


## Fallende Scheiben. Bei Gästen läuft nur die Zeit mit, ob sie zerbricht, sagt der Host.
func _fall(delta: float) -> void:
	for id: int in panes.keys():
		var pane: Dictionary = panes[id]
		if pane.fall <= 0.0:
			continue
		pane.t += delta
		if remote.is_valid() or pane_height(pane) > 0.0:
			continue
		if pane.fall > FRAGILE and not pane.safe and pane.kind == GLASS:
			panes.erase(id)
			pane_changed.emit(id)
			pane_broken.emit(id, pane.at)
		else:
			panes[id] = _pane(0, pane.at, 0.0, false, pane.kind, pane.n)
			pane_changed.emit(id)


## Zurück ins Gestell
func pane_return(pid: int) -> bool:
	var id := carrying(pid)
	if id < 0:
		return false
	if remote.is_valid():
		remote.call(&"pane_return", [])
		return true
	_use_up(id)
	return true


## Ein Stück weniger, das letzte nimmt den Eintrag mit
func _use_up(id: int, n := 1) -> void:
	panes[id].n -= n
	if panes[id].n <= 0:
		panes.erase(id)
	pane_changed.emit(id)


func pane_break(pid: int, at: Transform3D) -> bool:
	var id := carrying(pid)
	if id < 0 or panes[id].kind != GLASS or not at.is_finite():
		return false
	if remote.is_valid():
		remote.call(&"pane_break", [at])
		return true
	panes.erase(id)
	tally.add(pid, "glass")
	pane_changed.emit(id)
	pane_broken.emit(id, at)
	return true


## Passt das, was dieser Spieler trägt, hierher?
func fits(pid: int, part: int) -> bool:
	return part >= 0 and part < done.size() and is_open(part) and act(part) == Plan.PLACE and holds(pid) == plan.parts[part].piece()


## Scheibe in den Rahmen oder Stahl in die Blaupause setzen
func pane_set(pid: int, part: int) -> bool:
	var id := carrying(pid)
	if not fits(pid, part):
		return false
	if remote.is_valid():
		remote.call(&"pane_set", [part])
		return true
	_use_up(id)
	var way := haul(pid, part)
	_apply(pid, part, plan.parts[part].steps[step(part)].pts)
	if way > 0.0:
		earned += way
		tally.add(pid, "nuts", way)
		_gain("steel", way)
	return true


## Beim Öffnen eines Spielstands: Was jemand in der Hand hatte, holt man sich neu.
func forget_carried() -> void:
	for id: int in panes.keys():
		if panes[id].by != 0:
			panes.erase(id)
		else:
			panes[id].safe = true
	field.forget_pushed()


## Scheiben in einer Form, die auch als JSON gespeichert werden kann
func pack_panes() -> Array:
	var out := []
	for id: int in panes:
		var t: Transform3D = panes[id].at
		out.append([id, panes[id].by, t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y, panes[id].fall, panes[id].t, panes[id].safe, panes[id].kind, panes[id].n, panes[id].with])
	return out


func unpack_panes(list: Array) -> void:
	var old := panes
	panes = {}
	for q: Variant in list:
		if q is Array and q.size() in [6, 9, 11, 12] and panes.size() < MAX_PANES + MAX_STEEL:
			var id := int(q[0])
			panes[id] = _pane(int(q[1]), Transform3D(Basis(Vector3.UP, float(q[5])), Vector3(q[2], q[3], q[4])))
			if q.size() >= 11:          # bis Version 0.3.1 gab es nur Glas
				panes[id].kind = clampi(int(q[9]), GLASS, PLATE)
				panes[id].n = clampi(int(q[10]), 1, 2)
			if q.size() > 11 and panes[id].by != 0:
				panes[id].with = int(q[11])
			if q.size() > 6:
				panes[id].fall = float(q[6])
				panes[id].t = float(q[7])
				panes[id].safe = bool(q[8])
			if old.has(id) and old[id].fall > 0.0 and old[id].fall == panes[id].fall:      # fällt hier schon
				panes[id].t = old[id].t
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
		pane_take(pid, plan.parts[id].piece())
		pane_set(pid, id)
	elif act(id) == Plan.WELD:
		weld(pid, id, open_screw(id), seconds)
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
		gold += int(id == "eg")
	else:
		players[pid].up[id] = true
	field._roster = 0.0          # Robos kommen gleich
	player_changed.emit(pid)
	bought.emit(pid, id)


# --- Netz ---

## Bitte eines Gastes beim Host ausführen. Was nicht passt, wird übergangen.
func request(pid: int, what: StringName, a: Array) -> void:
	if not players.has(pid):
		return
	var kinds := {&"work": [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT], &"snap_screw": [TYPE_INT, TYPE_INT], &"take": [TYPE_INT, TYPE_INT],
		&"put_back": [TYPE_INT, TYPE_INT], &"give": [TYPE_INT, TYPE_INT, TYPE_INT], &"buy": [TYPE_STRING],
		&"pane_take": [TYPE_INT], &"pane_lift": [TYPE_INT], &"pane_drop": [TYPE_TRANSFORM3D, TYPE_FLOAT], &"pane_return": [], &"pane_break": [TYPE_TRANSFORM3D], &"pane_set": [TYPE_INT], &"pane_join": [TYPE_INT], &"pane_leave": [],
		&"weld": [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT], &"spot_weld": [TYPE_INT, TYPE_INT], &"coffee": [], &"run_on": [TYPE_INT, TYPE_INT]}
	var things := {&"place": [TYPE_INT, TYPE_TRANSFORM3D], &"grab": [TYPE_INT], &"set_auto": [TYPE_INT, TYPE_BOOL], &"let_go": [TYPE_TRANSFORM3D], &"stow": [TYPE_INT], &"rack_cart": [TYPE_INT, TYPE_INT], &"unstow": [TYPE_INT, TYPE_INT], &"set_crane": [TYPE_TRANSFORM3D], &"unload": [TYPE_INT, TYPE_INT, TYPE_INT], &"fill": [TYPE_INT, TYPE_INT, TYPE_INT],
		&"set_zip": [TYPE_VECTOR3, TYPE_VECTOR3], &"call_lift": [TYPE_INT], &"swing": [TYPE_INT], &"order": [TYPE_VECTOR3], &"call_drone": [TYPE_INT, TYPE_INT], &"unroll": [TYPE_TRANSFORM3D], &"roll_up": []}
	var deco := {&"order_deco": [TYPE_INT, TYPE_INT], &"take_deco": [TYPE_INT], &"put_deco": [TYPE_INT], &"drop_deco": [TYPE_TRANSFORM3D]}
	kinds.merge(things)
	kinds.merge(deco)
	if not kinds.has(what) or a.map(func(v: Variant) -> int: return typeof(v)) != kinds[what]:
		return
	var material: int = {&"take": 0, &"put_back": 0, &"give": 1, &"unload": 1, &"fill": 1, &"call_drone": 1}.get(what, -1)
	if material >= 0 and (a[material] < 0 or a[material] > 2):
		return
	for v: Variant in a:             # Mengen und Nummern sind nie negativ
		if v is int and v < 0:
			return
	if deco.has(what):
		field.freight.callv(what, [pid] + a)
	elif things.has(what):
		field.callv(what, [pid] + a)
	else:
		callv(what, [pid] + a)


## Vorrat eines Spielers in Kurzform: Tasche, angefangene Stücke und was sein Tempo gerade ändert
func pockets(pid: int) -> PackedFloat32Array:
	var p: Dictionary = players[pid]
	return PackedFloat32Array(p.bag + p.left + [p.boost, p.whirl, p.coffee, p.double, p.drone])


## Änderungen vom Host übernehmen: parts und values gehören zusammen, dazu Kasse, Taschen, neue Upgrades und der Stand einzelner Schrauben
func apply(parts: PackedInt32Array, values: PackedFloat32Array, purse: float, bags: Dictionary, owned: Array, screws := {}) -> void:
	money = purse
	_take_turns(screws)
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


## Stand der Schrauben an diesen Teilen, für Gäste und Spielstände
func pack_turns(ids: Array) -> Dictionary:
	var out := {}
	for id: int in ids:
		if turned.has(id) and act(id) in [Plan.SCREW, Plan.WELD]:
			out[id] = Array(turned[id])
	return out


func _take_turns(all: Dictionary) -> void:
	for key: Variant in all:
		var id := int(key)
		if id >= 0 and id < done.size() and all[key] is Array and all[key].size() == _marks(id):
			var t := PackedFloat32Array()
			for f: Variant in all[key]:
				t.append(clampf(float(f), 0.0, 1.0))
			turned[id] = t


# --- Spielstand ---

func to_dict() -> Dictionary:
	var who := {}
	for pid: int in players:
		var p: Dictionary = players[pid]
		who[str(pid)] = {"up": p.up.keys(), "bag": p.bag.duplicate(), "left": p.left.duplicate()}
	return {"format": FORMAT, "plan": Plan.VERSION, "kind": String(plan.kind), "done": Array(done), "turns": _named(pack_turns(turned.keys())), "money": money, "clock": clock, "shared": shared.keys(), "gold": gold, "panes": pack_panes(), "field": field.pack(), "wage": [earned, busy_for], "peaceful": peaceful, "players": who, "tally": tally.pack()}


## Schlüssel als Text, wie sie auch aus dem JSON zurückkommen
static func _named(d: Dictionary) -> Dictionary:
	var out := {}
	for k: int in d:
		out[str(k)] = d[k]
	return out


func from_dict(d: Dictionary) -> bool:
	if int(d.get("format", 0)) != FORMAT or int(d.get("plan", 0)) not in range(1, Plan.VERSION + 1) or str(d.get("kind", Plan.HOUSE)) != plan.kind:
		return false
	var known := plan.parts.filter(func(p: Plan.Part) -> bool: return p.since <= int(d.plan)).size()      # später dazugekommene Teile stehen am Ende der Liste
	if d.done.size() != known:
		return false
	done.fill(0.0)
	for i in known:
		var points := float(d.done[i])
		if int(d.plan) == 1 and plan.parts[i].shape == &"glass" and points > 0.0:
			points += 1.0        # vor Version 2 gab es das Einsetzen noch nicht
		if int(d.plan) < 3 and plan.parts[i].was > 0.0:      # Teile, die seit Version 3 länger dauern
			points *= plan.parts[i].total() / plan.parts[i].was
		var prior := plan.parts[i].prior
		if int(d.plan) < 5 and prior > 0.0:
			points *= plan.parts[i].total() / prior
		elif int(d.plan) < 6 and plan.parts[i].held > 0.0:
			points *= plan.parts[i].total() / plan.parts[i].held
		elif int(d.plan) < 8 and plan.parts[i].last > 0.0:
			points *= plan.parts[i].total() / plan.parts[i].last
		if int(d.plan) < 11 and plan.parts[i].past > 0.0:
			points *= plan.parts[i].total() / plan.parts[i].past
		done[i] = clampf(points, 0.0, plan.parts[i].total())
	for i in range(known, plan.parts.size()):          # was zu einem schon fertigen Abschnitt dazukam, ist mit ihm fertig
		var beside := range(known).filter(func(k: int) -> bool: return plan.parts[k].stage == plan.parts[i].stage)
		if not beside.is_empty() and plan.parts[i].since > int(d.plan) and beside.all(func(k: int) -> bool: return is_done(k)):
			done[i] = plan.parts[i].total()
	turned.clear()
	_take_turns(d.get("turns", {}))
	money = float(d.money)
	clock = float(d.clock)
	peaceful = bool(d.get("peaceful", false))
	players.clear()
	shared.clear()
	gold = int(d.get("gold", 0))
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
			var known_one := Upgrades.find(str(u))
			var less := 0.9 if "er" in p.up and str(u) != "er" else 1.0
			if Upgrades.BASIC.has(str(u)):           # hat jetzt jeder
				money += floorf(Upgrades.BASIC[str(u)] * less)
			elif known_one.get("shared", false):     # Kaffee, Lohn und Karte gehörten früher einem allein
				if shared.has(str(u)) and str(u) != "eg":        # mehrere hatten es: Die übrigen bekommen ihren Preis zurück
					money += floorf(known_one.get("was", known_one.price) * less)
				shared[str(u)] = true
			else:
				up[str(u)] = true
		var me := _fresh()
		me.up = up
		me.bag = [int(p.bag[0]), int(p.bag[1]), int(p.bag[2])]
		me.left = [float(p.left[0]), float(p.left[1]), float(p.left[2])]
		gold += int(p.get("gold", 0))        # Goldene Kellen aller Mitspieler zusammen
		players[int(key)] = me
	stage = 0
	while stage < plan.stages.size() and stage_progress(stage).x == stage_progress(stage).y:
		stage += 1
	field.unpack(d.get("field", []))
	if shared.erase("vs"):       # die Schubkarre gab es bis Version 0.3.1, ihr Preis kommt zurück
		money += 200.0
	field.retire_barrow()
	_clear_scaffold()
	tally.unpack(d.get("tally"), Array(done).any(func(v: float) -> bool: return v > 0.0))
	return true
