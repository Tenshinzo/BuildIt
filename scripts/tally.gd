class_name Tally
extends RefCounted
## Was jeder auf dieser Baustelle erlebt hat, für die Tafel am Ende. Geführt beim Host, gespeichert mit der Baustelle.

## Höchstwerte für das, was ein Gast auf einmal meldet
const KEYS := {"walk": 400.0, "falls": 10.0, "jumps": 60.0, "trips": 30.0, "perfect": 120.0, "misses": 120.0, "idle": 60.0, "air": 60.0, "coffee": 5.0, "marks": 20.0, "lines": 20.0,
	"parts": 0.0, "nuts": 0.0, "glass": 0.0, "shoves": 0.0, "shoved": 0.0}      ## 0: das zählt nur der Host

## Titel: [Wert, Titel, Text, ab diesem Wert]. "clock" im Text heißt Minuten und Sekunden, "km" Kilometer.
const AWARDS := [
	["falls", "Crash test dummy", "%d hard landings", 2.0],
	["idle", "Site supervisor", "clock standing around", 90.0],
	["shoves", "Class clown", "%d teammates shoved", 3.0],
	["shoved", "Punching bag", "shoved %d times", 3.0],
	["glass", "Butterfingers", "%d panes broken", 1.0],
	["coffee", "Runs on coffee", "%d cups of coffee", 2.0],
	["marks", "Backseat builder", "%d markers set", 8.0],
	["lines", "Chatterbox", "%d messages written", 8.0],
	["jumps", "Grasshopper", "%d jumps", 60.0],
	["air", "Rocket pilot", "clock in the air", 45.0],
	["misses", "Loose screw", "%d missed moments", 40.0],
	["walk", "Marathon runner", "km on foot", 1500.0],
	["trips", "Errand runner", "%d supply trips", 12.0],
	["perfect", "Human metronome", "%d perfect hits", 80.0],
	["parts", "Master builder", "%d parts finished", 25.0],
]

var time := 0.0                  ## Bauzeit in Sekunden
var whole := true                ## false: Die Baustelle ist älter als diese Zählung
var people := {}                 ## pid -> {name, color, Wert: Zahl}
var dirty := false


func clear() -> void:
	time = 0.0
	whole = true
	people.clear()
	dirty = true


func add(pid: int, key: String, n := 1.0) -> void:
	if not KEYS.has(key) or n <= 0.0:
		return
	if not people.has(pid):
		people[pid] = {}
	people[pid][key] = people[pid].get(key, 0.0) + n
	dirty = true


## Meldung eines Gastes
func take(pid: int, d: Dictionary) -> void:
	for key: Variant in d:
		if key is String and KEYS.has(key) and (d[key] is float or d[key] is int) and is_finite(d[key]):
			add(pid, key, minf(d[key], KEYS[key]))


func named(pid: int, who: String, color: int) -> void:
	if not people.has(pid):
		people[pid] = {}
	people[pid].name = who
	people[pid].color = color


func value(pid: int, key: String) -> float:
	return people[pid].get(key, 0.0)


func pack() -> Dictionary:
	var out := {}
	for pid: int in people:
		var p := {"name": "", "color": 0}
		for k: String in people[pid]:
			var v: Variant = people[pid][k]
			p[k] = snappedf(v, 0.1) if v is float else v
		out[str(pid)] = p
	return {"time": snappedf(time, 0.1), "whole": whole, "people": out}


## Ältere Spielstände haben keine Zahlen, dann beginnt die Zählung jetzt.
func unpack(d: Variant, begun: bool) -> void:
	clear()
	dirty = false
	if not d is Dictionary:
		whole = not begun
		return
	time = maxf(0.0, float(d.get("time", 0.0)))
	whole = bool(d.get("whole", true))
	var all: Variant = d.get("people", {})
	if not all is Dictionary:
		return
	for key: Variant in all:
		if not all[key] is Dictionary:
			continue
		var p := {}
		for k: String in KEYS:
			var v: Variant = all[key].get(k, 0.0)
			if (v is float or v is int) and v > 0.0:
				p[k] = float(v)
		p.name = Net.clean(str(all[key].get("name", "")), Net.NAME_LENGTH)
		p.color = clampi(int(all[key].get("color", 0)), 0, Robot.COLORS.size() - 1)
		people[int(key)] = p


static func clock(seconds: float) -> String:
	var s := roundi(seconds)
	if s >= 3600:
		return "%d h %d min" % [s / 3600, s / 60 % 60]
	return "%d min" % (s / 60) if s >= 600 else "%d:%02d min" % [s / 60, s % 60]


static func _say(award: Array, v: float) -> String:
	var t: String = award[2]
	if t.begins_with("clock"):
		return t.replace("clock", clock(v))
	if t.begins_with("km"):
		return "%.1f %s" % [v / 1000.0, t]
	return t % roundi(v)


## Zeilen der Tafel, wer am meisten gebaut hat zuerst: {pid, name, color, title, why, facts, parts, nuts}.
## Jeder Titel geht nur an einen, und zwar an den, bei dem er am meisten auffällt.
func rows() -> Array:
	var who := people.keys().filter(func(pid: int) -> bool: return value(pid, "parts") + value(pid, "walk") > 0.0)
	who.sort_custom(func(a: int, b: int) -> bool: return value(a, "parts") > value(b, "parts"))
	var found := []
	for w: Array in AWARDS:
		var best := 0
		var most := 0.0
		var second := 0.0
		for pid: int in who:
			var v := value(pid, w[0])
			if v > most:
				second = most
				most = v
				best = pid
			else:
				second = maxf(second, v)
		if best and most >= w[3]:
			found.append([minf(most / w[3], 6.0) * most / (second + w[3] * 0.5), best, w])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var title := {}
	for f: Array in found:
		if not title.has(f[1]):
			title[f[1]] = f[2]
	var out := []
	for pid: int in who:
		var mine: Array = title.get(pid, [])
		var facts := AWARDS.filter(func(w: Array) -> bool: return w != mine and w[0] != "parts" and value(pid, w[0]) >= maxf(1.0, w[3] * 0.25))
		facts.sort_custom(func(a: Array, b: Array) -> bool: return value(pid, a[0]) / a[3] > value(pid, b[0]) / b[3])
		out.append({"pid": pid, "name": people[pid].get("name", "Builder"), "color": people[pid].get("color", 0), "parts": roundi(value(pid, "parts")), "nuts": value(pid, "nuts"),
			"title": mine[1] if mine else "Reliable helper", "why": _say(mine, value(pid, mine[0])) if mine else "always there when needed",
			"facts": facts.slice(0, 3).map(func(w: Array) -> String: return _say(w, value(pid, w[0])))})
	return out
