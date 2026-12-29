class_name Count
extends Node
## Zählt für die Tafel am Ende mit, was der eigene Spieler tut, und gibt es alle paar Sekunden an den Host.

const EVERY := 4.0

var game: Node
var _new := {}                   ## seit der letzten Meldung
var _old := {}
var _wait := EVERY
var _share := 0.0


func _ready() -> void:
	game.player.crashed.connect(func(_h: float) -> void: add("falls"))
	game.worker.coffee_used.connect(func() -> void: add("coffee"))
	game.net.marked.connect(func(pid: int, _at: Vector3, _n: Vector3) -> void:
		if pid == game.player.pid:
			add("marks"))
	game.net.said.connect(func(pid: int, _t: String) -> void:
		if pid == game.player.pid:
			add("lines"))


func add(key: String, n := 1.0) -> void:
	if game.playing and n > 0.0:
		_new[key] = _new.get(key, 0.0) + n


func _process(delta: float) -> void:
	if not game.playing:
		return
	var p: Player = game.player
	var w: Worker = game.worker
	var now := {"walk": p.walked, "jumps": p.jumps, "trips": w.stats.trips, "perfect": w.stats.perfect, "misses": w.stats.misses}
	for k: String in now:
		add(k, now[k] - _old.get(k, now[k]))
	_old = now
	if p.active and p.is_on_floor() and Vector2(p.velocity.x, p.velocity.z).length() < 0.2 and w.beat > 4.0 and not w.working and not w.held and not w.take_held:
		add("idle", delta)
	if p.active and (p.jet > 0.0 or p.hovering):
		add("air", delta)
	var net: Net = game.net
	var t: Tally = game.site.tally
	if net.state != Net.GUEST and not game.site.finished():
		t.time += delta
	_wait -= delta
	if _wait > 0.0:
		return
	flush()


func flush() -> void:
	_wait = EVERY
	var net: Net = game.net
	var t: Tally = game.site.tally
	if net.state == Net.GUEST:
		if _new:
			net.report(_new)
	else:
		for k: String in _new:
			t.add(game.player.pid, k, _new[k])
		t.named(game.player.pid, game.start.player_name, game.start.color)
		for pid: int in net.people:
			t.named(pid, net.people[pid].name, net.people[pid].color)
		if net.state == Net.HOST and t.dirty:
			net.share_tally()
		t.dirty = false
	_new = {}
