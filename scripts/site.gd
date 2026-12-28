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
signal given(from: int, to: int, material: int, count: int)

const FORMAT := 1
const RATE: Array[float] = [1.0, 2.5]          ## Punkte pro Sekunde je Werkzeugstufe
const TOOL_UPGRADE: Array[String] = ["h2", "s2", "d2"]
const UNIT_SECONDS := 5.0                      ## So lange reicht ein Stück Material
const BONUS := 0.5                             ## Bestes Timing: 50 % mehr Tempo
const BAG := 30

var plan: Plan
var done := PackedFloat32Array()               ## geleistete Punkte je Bauteil
var money := 0.0
var clock := 0.42                              ## Tageszeit, 0 bis 1
var players := {}                              ## pid -> {up: {id: true}, bag: [3], left: [3]}
var stage := 0
var shared := {}                               ## Upgrades, die auf der Baustelle stehen und für alle gelten
var remote := Callable()                       ## nur bei Gästen: remote.call(Name, Argumente)


func _init(p: Plan) -> void:
	plan = p
	done.resize(p.parts.size())


func join(pid: int) -> void:
	if not players.has(pid):
		players[pid] = {"up": {}, "bag": [0, 0, 0], "left": [0.0, 0.0, 0.0]}


# --- Abfragen ---

func has(pid: int, upgrade: String) -> bool:
	return players[pid].up.has(upgrade) or shared.has(upgrade)


## Werkzeugstufe
func tier(pid: int, act: int) -> int:
	for t in [3, 2, 1]:
		if has(pid, TOOL_UPGRADE[act].left(1) + str(t + 1)):
			return t
	return 0


func rate(pid: int, act: int) -> float:
	var r: float = RATE[1 if has(pid, TOOL_UPGRADE[act]) else 0]
	return r * (1.05 if has(pid, "t0") else 1.0)


func capacity(pid: int) -> int:
	return 40 if has(pid, "v0") else BAG


func carried(pid: int) -> int:
	var b: Array = players[pid].bag
	return b[0] + b[1] + b[2]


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
	if id < 0 or id >= done.size() or not is_open(id) or act(id) != tool or not is_finite(seconds) or not is_finite(quality):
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
		me.left[tool] += UNIT_SECONDS
		player_changed.emit(pid)
	me.left[tool] -= seconds
	return _apply(pid, id, seconds * rate(pid, tool) * (1.0 + BONUS * clampf(quality, 0.0, 1.0)))


## Perfekt losgelassene Schraube: der Rest dieser Schraube sitzt sofort, die nächste startet mit Schwung.
func snap_screw(pid: int, id: int) -> float:
	if id < 0 or id >= done.size() or not is_open(id) or act(id) != Plan.SCREW:
		return 0.0
	if remote.is_valid():
		remote.call(&"snap_screw", [id])
		return 0.0
	var per := screw_points(id)
	var f := screw_fraction(id)
	return _apply(pid, id, per * (1.0 - f) + per * 0.35)


func screw_points(id: int) -> float:
	if is_done(id):
		return 0.0
	return plan.parts[id].steps[step(id)].pts / maxi(1, plan.parts[id].screws.size())


## Wie weit die aktuelle Schraube eingedreht ist
func screw_fraction(id: int) -> float:
	if act(id) != Plan.SCREW:
		return 0.0
	var n := maxi(1, plan.parts[id].screws.size())
	return fmod(step_progress(id, step(id)) * n + 0.0001, 1.0)


func _apply(pid: int, id: int, points: float) -> float:
	var s := step(id)
	var room: float = plan.parts[id].steps[s].pts * (1.0 - step_progress(id, s))
	points = minf(points, room)
	if room - points < 0.02:       # Rundungsreste nie stehen lassen
		points = room
	done[id] += points
	money += points * (1.1 if has(pid, "e1") else 1.0)
	money_changed.emit(money)
	part_changed.emit(id)
	if is_done(id):
		done[id] = plan.parts[id].total()
		part_done.emit(id)
		_check_stage()
	return points


func _check_stage() -> void:
	while stage < plan.stages.size():
		var n := stage_progress(stage)
		if n.x < n.y:
			return
		stage += 1
		stage_done.emit(stage - 1)


func take(pid: int, material: int, count := 1) -> int:
	var n := mini(count, capacity(pid) - carried(pid))
	if n > 0 and remote.is_valid():
		remote.call(&"take", [material, n])
	elif n > 0:
		players[pid].bag[material] += n
		player_changed.emit(pid)
	return maxi(n, 0)


func put_back(pid: int, material: int, count := 1) -> int:
	var n := mini(count, players[pid].bag[material])
	if n > 0 and remote.is_valid():
		remote.call(&"put_back", [material, n])
	elif n > 0:
		players[pid].bag[material] -= n
		player_changed.emit(pid)
	return maxi(n, 0)


## Material an einen Mitspieler weitergeben
func give(pid: int, to: int, material: int, count := 1) -> int:
	if pid == to or not players.has(to):
		return 0
	var n := mini(mini(count, players[pid].bag[material]), capacity(to) - carried(to))
	if n > 0 and remote.is_valid():
		remote.call(&"give", [to, material, n])
	elif n > 0:
		players[pid].bag[material] -= n
		players[to].bag[material] += n
		player_changed.emit(pid)
		player_changed.emit(to)
		given.emit(pid, to, material, n)
	return maxi(n, 0)


func can_buy(pid: int, id: String) -> bool:
	var u := Upgrades.find(id)
	if u.is_empty() or has(pid, id) or money < u.price:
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
	money -= Upgrades.find(id).price
	_own(pid, id)
	money_changed.emit(money)
	return true


func _own(pid: int, id: String) -> void:
	if Upgrades.find(id).get("shared", false):
		shared[id] = true
	else:
		players[pid].up[id] = true
	player_changed.emit(pid)
	bought.emit(pid, id)


# --- Netz ---

## Bitte eines Gastes beim Host ausführen. Was nicht passt, wird übergangen.
func request(pid: int, what: StringName, a: Array) -> void:
	if not players.has(pid):
		return
	var kinds := {&"work": [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT], &"snap_screw": [TYPE_INT], &"take": [TYPE_INT, TYPE_INT],
		&"put_back": [TYPE_INT, TYPE_INT], &"give": [TYPE_INT, TYPE_INT, TYPE_INT], &"buy": [TYPE_STRING]}
	if not kinds.has(what) or a.map(func(v: Variant) -> int: return typeof(v)) != kinds[what]:
		return
	var material: int = {&"take": 0, &"put_back": 0, &"give": 1}.get(what, -1)
	if material >= 0 and (a[material] < 0 or a[material] > 2):
		return
	callv(what, [pid] + a)


## Vorrat eines Spielers in Kurzform: Tasche und angefangene Stücke
func pockets(pid: int) -> PackedFloat32Array:
	var p: Dictionary = players[pid]
	return PackedFloat32Array(p.bag + p.left)


## Änderungen vom Host übernehmen: parts und values gehören zusammen, dazu Kasse, Taschen und neue Upgrades
func apply(parts: PackedInt32Array, values: PackedFloat32Array, purse: float, bags: Dictionary, owned: Array) -> void:
	money = purse
	for pid: int in bags:
		join(pid)
		var b: PackedFloat32Array = bags[pid]
		players[pid].bag = [int(b[0]), int(b[1]), int(b[2])]
		players[pid].left = [b[3], b[4], b[5]]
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
		who[str(pid)] = {"up": p.up.keys(), "bag": p.bag.duplicate(), "left": p.left.duplicate()}
	return {"format": FORMAT, "plan": Plan.VERSION, "kind": String(plan.kind), "done": Array(done), "money": money, "clock": clock, "shared": shared.keys(), "players": who}


func from_dict(d: Dictionary) -> bool:
	if int(d.get("format", 0)) != FORMAT or int(d.get("plan", 0)) != Plan.VERSION or str(d.get("kind", Plan.HOUSE)) != plan.kind or d.done.size() != done.size():
		return false
	for i in done.size():
		done[i] = clampf(float(d.done[i]), 0.0, plan.parts[i].total())
	money = float(d.money)
	clock = float(d.clock)
	players.clear()
	shared.clear()
	for u in d.get("shared", []):
		shared[str(u)] = true
	for key: String in d.players:
		var p: Dictionary = d.players[key]
		var up := {}
		for u in p.up:
			up[str(u)] = true
		players[int(key)] = {"up": up, "bag": [int(p.bag[0]), int(p.bag[1]), int(p.bag[2])], "left": [float(p.left[0]), float(p.left[1]), float(p.left[2])]}
	stage = 0
	while stage < plan.stages.size() and stage_progress(stage).x == stage_progress(stage).y:
		stage += 1
	return true
