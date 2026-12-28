class_name Flow
extends Node3D
## Material, das sichtbar wandert: vom Stapel in die Tasche, zurück, und von einem Spieler zum anderen.
## Liest nur mit, wie sich die Taschen ändern. Darum sieht man es beim Host, bei Gästen und an jeder Figur gleich.

const MOST := 72                 ## fliegende Stücke gleichzeitig
const AT_ONCE := 6               ## je Änderung, wenn viele Stücke auf einmal wandern
const NEAR := 5.0                ## so nah am Stapel gilt eine Änderung als Holen oder Zurücklegen
const TIME := 0.42

var site: Site
var player: Player
var net: Net
var yard: Yard

var _known := {}                 ## pid -> zuletzt gesehene Tasche
var _fresh := {}
var _pieces: Array[Dictionary] = []
var _idle: Array[MeshInstance3D] = []
var _made := 0
var _piles := {}
static var _look := []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _look.is_empty():
		var s := MeshKit.new()
		s.stone(Vector3(0.15, 0.10, 0.12), 3, 0.010, 0.020, 0.05)
		var w := MeshKit.new()
		w.box(Vector3(), Vector3(0.075, 0.026, 0.34), Basis(), 0.004)
		_look = [[s.mesh(), Mats.build(&"rubble")], [w.mesh(), Mats.build(&"offcut")], [Shapes.screw(), Mats.brass()]]
	site.player_changed.connect(func(pid: int) -> void: _fresh[pid] = true)
	reset()


## Nach dem Laden oder Beitreten: den jetzigen Stand als Ausgangspunkt nehmen
func reset() -> void:
	_known.clear()
	_fresh.clear()
	for pid: int in site.players:
		_known[pid] = site.players[pid].bag.duplicate()


## Ort eines Spielers (Füße), INF wenn er nicht auf der Baustelle zu sehen ist
func _place(pid: int) -> Vector3:
	if pid == player.pid:
		return player.get_global_transform_interpolated().origin
	return net.mates[pid].global_position if net.mates.has(pid) and net.mates[pid].visible else Vector3.INF


func _bag(pid: int) -> Vector3:
	if pid == player.pid:        # knapp unter dem Bild, damit man es in die Tasche fliegen sieht
		return player.cam.global_transform * Vector3(0.10, -0.50, -0.42)
	return _place(pid) + Vector3(0, 0.88, 0)


func _pile(material: int) -> Vector3:
	if not _piles.has(material):
		_piles[material] = Vector3.INF
		for b in yard.find_children("*", "StaticBody3D", true, false):
			if b.get_meta("supply", -1) == material:
				_piles[material] = b.global_position + Vector3(0, 0.25, 0)
	return _piles[material]


func _changes() -> void:
	var more := []               # [pid, Material, Anzahl]
	var less := []
	for pid: int in _fresh:
		if not site.players.has(pid):
			continue
		var now: Array = site.players[pid].bag
		if _known.has(pid):
			for m in now.size():
				var d: int = now[m] - (_known[pid][m] if m < _known[pid].size() else 0)
				if d > 0:
					more.append([pid, m, d])
				elif d < 0:
					less.append([pid, m, -d])
		_known[pid] = now.duplicate()
	_fresh.clear()
	for a: Array in more:
		for b: Array in less:    # im selben Moment bei einem anderen verschwunden: weitergegeben
			var n := mini(a[2], b[2])
			if n > 0 and a[1] == b[1] and a[0] != b[0] and _place(a[0]).distance_to(_place(b[0])) < 8.0:
				_send(a[1], n, _bag(b[0]), a[0])
				a[2] -= n
				b[2] -= n
		if a[2] > 0 and _at_pile(a[0], a[1]):
			_send(a[1], a[2], _pile(a[1]), a[0])
	for b: Array in less:
		if b[2] > 0 and _at_pile(b[0], b[1]):
			_send(b[1], b[2], _bag(b[0]), 0)


func _at_pile(pid: int, material: int) -> bool:
	return _place(pid).is_finite() and _pile(material).is_finite() and _place(pid).distance_to(_pile(material)) < NEAR


## to: Spieler, der es einsaugt, oder 0 für den Stapel
func _send(material: int, count: int, from: Vector3, to: int) -> void:
	for i in mini(count, AT_ONCE):
		if _pieces.size() >= MOST:
			return
		var m: MeshInstance3D = _idle.pop_back()
		if m == null:
			m = MeshInstance3D.new()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(m)
			_made += 1
		m.mesh = _look[material][0]
		m.material_override = _look[material][1]
		m.visible = false
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.6), randf_range(-1, 1))
		_pieces.append({"node": m, "from": from + spread * (0.03 if to == 0 else 0.22), "to": to, "material": material, "t": -i * 0.05,
			"arc": randf_range(0.25, 0.55) * (0.6 if to == 0 else 1.0), "side": spread * (0.10 if to == 0 else 0.25), "grow": 0.55 if to == 0 else 0.12, "turn": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(),
			"size": (1.8 if material == 2 else 1.0) * randf_range(0.85, 1.1)})


func _process(delta: float) -> void:
	if not _fresh.is_empty():
		_changes()
	for i in range(_pieces.size() - 1, -1, -1):
		var p := _pieces[i]
		p.t += delta / TIME
		var goal: Vector3 = _bag(p.to) if p.to else _pile(p.material)
		if p.t >= 1.0 or not goal.is_finite():
			p.node.visible = false
			_idle.append(p.node)
			_pieces.remove_at(i)
			continue
		if p.t < 0.0:
			continue
		# Erst ein kleiner Hüpfer, dann immer schneller ans Ziel, wie angesaugt
		var pull := pow(p.t, 2.2)
		var up := sin(p.t * PI) * float(p.arc)
		var at: Vector3 = (p.from as Vector3).lerp(goal, pull) + Vector3.UP * up + (p.side as Vector3) * sin(p.t * PI)
		var size: float = p.size * smoothstep(-0.15 if p.to == 0 else 0.0, p.grow, p.t) * lerpf(1.0, 0.25, smoothstep(0.65, 1.0, p.t))
		p.node.visible = true
		p.node.transform = Transform3D(Basis(p.turn, p.t * 7.0).scaled(Vector3.ONE * size), at)
