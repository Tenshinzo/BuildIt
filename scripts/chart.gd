class_name Chart
extends Node3D
## Die Blaupausen-Karten am Boden, die eigene und die der Mitspieler. Wo eine liegt, steht in Field.maps.
## Alle zeigen dasselbe Bild, gezeichnet von MapSheet.

const LEAVE := 3.5               ## wer weiter weggeht, rollt sie wieder ein

var game: Node
var _open := {}                  ## Spieler -> MapRoll
var _paper := SubViewport.new()
var _sheet := MapSheet.new()
var _wait := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 3         # vor den Figuren
	_paper.size = Vector2i(MapSheet.SIZE)
	_paper.disable_3d = true
	_paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sheet.game = game
	_paper.add_child(_sheet)
	add_child(_paper)


## Taste M
func toggle() -> void:
	var p: Player = game.player
	var f: Field = game.site.field
	if p.unroll >= 0.0:
		return
	if f.maps.has(p.pid):
		f.roll_up(p.pid)
		return
	if not p.is_on_floor() or game.site.busy(p.pid):
		game.sounds.play("deny")
		return
	var turn := Basis(Vector3.UP, p.yaw)
	var at := p.global_position - turn.z * (MapRoll.AHEAD + MapRoll.SIZE.y * 0.5)
	for q: Vector3 in [Vector3(), Vector3(-0.7, 0, 0.45), Vector3(0.7, 0, 0.45), Vector3(-0.7, 0, -0.45), Vector3(0.7, 0, -0.45)]:
		var from := at + turn * q
		var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, from + Vector3.DOWN * 0.4, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit or absf(hit.position.y - p.global_position.y) > 0.12:
			game.sounds.play("deny")
			game.hud.toast("The map needs a flat, free spot in front of you")
			return
	f.unroll(p.pid, Transform3D(turn, p.global_position))


## Zeigt dieser Blick auf eine ausgerollte Karte? {} wenn nicht, sonst {at: Stelle in der Welt oder null}
func pointed(from: Vector3, dir: Vector3, nearer: float) -> Dictionary:
	for m: MapRoll in _open.values():
		var hit: Variant = Plane(m.global_basis.y, m.global_position).intersects_ray(from, dir)
		if m.progress < 1.0 or hit == null or from.distance_to(hit) > minf(3.5, nearer):
			continue
		var at := m.to_local(hit)
		var on := Vector2(at.x / MapRoll.SIZE.x + 0.5, 1.0 + at.z / MapRoll.SIZE.y)
		if Rect2(0, 0, 1, 1).has_point(on):
			return {"at": _sheet.spot(on * MapSheet.SIZE, get_world_3d())}
	return {}


func redraw() -> void:
	_wait = 0.0


func _process(delta: float) -> void:
	var f: Field = game.site.field
	var p: Player = game.player
	if f.maps.has(p.pid) and (f.maps[p.pid].origin.distance_to(p.global_position) > LEAVE or game.site.busy(p.pid)):
		f.roll_up(p.pid)
	for pid: int in f.maps:
		if not _open.has(pid):
			var m := MapRoll.new()
			add_child(m)
			m.show_map(_paper.get_texture())
			m.lay(f.maps[pid].origin, f.maps[pid].basis.get_euler().y)
			_open[pid] = m
			_wait = 0.0
			if pid == p.pid:
				game.sounds.play("take_wood", 0.8)
	for pid: int in _open.keys():
		var m: MapRoll = _open[pid]
		var goal := 1.0 if f.maps.has(pid) else 0.0
		var kneels := m.progress != goal
		if kneels:
			m.progress = move_toward(m.progress, goal, delta / MapRoll.TIME)
		var gone := m.progress <= 0.0 and goal == 0.0
		_pose(pid, m.progress if kneels and not gone else -1.0, not gone)
		if gone:
			m.queue_free()
			_open.erase(pid)
	var cam := p.cam.global_transform
	p.reading = false
	for m: MapRoll in _open.values():      # wer auf eine Karte schaut, sieht sie größer, auch die der anderen
		var hit: Variant = Plane(m.global_basis.y, m.global_position).intersects_ray(cam.origin, -cam.basis.z)
		if m.progress >= 1.0 and hit != null and cam.origin.distance_to(hit) < 3.0:
			var at := m.to_local(hit)
			p.reading = p.reading or absf(at.x) < MapRoll.SIZE.x * 0.6 and at.z < 0.2 and at.z > -MapRoll.SIZE.y - 0.2
	_wait -= delta
	if _wait <= 0.0 and not _open.is_empty():
		_wait = 0.5 if game.marks.list.is_empty() else 0.05
		_sheet.queue_redraw()
		_paper.render_target_update_mode = SubViewport.UPDATE_ONCE


## Wer weit weg von seiner Karte ist, während sie sich einrollt, kniet dabei nicht.
func _pose(pid: int, k: float, out: bool) -> void:
	var p: Player = game.player
	var who: Node3D = p if pid == p.pid else game.net.mates.get(pid)
	if who == null:
		return
	if who.global_position.distance_to(_open[pid].global_position) > 1.2:
		k = -1.0
	if pid == p.pid:
		p.unroll = k
		p.map_out = out
	else:
		who.robot.unroll = k
		who.robot.map_out = out
