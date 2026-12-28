class_name Chart
extends Node3D
## Die Blaupausen-Karten am Boden, die eigene und die der Mitspieler. Wo eine liegt, steht in Field.maps.
## Alle zeigen dasselbe Bild, gezeichnet von MapSheet.

const TIME := 1.1                ## Sekunden zum Ausrollen, die Figur kniet so lange
const WIDE := 1.5
const DEEP := 1.0
const AHEAD := 1.2               ## Mitte des Blatts vor den Füßen
const LEAVE := 3.5               ## wer weiter weggeht, rollt sie wieder ein

var game: Node
var _open := {}                  ## Spieler -> {node, mat, roll, k, at}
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
	if not p.is_on_floor() or p.pushing or game.site.busy(p.pid):
		game.sounds.play("deny")
		return
	var turn := Basis(Vector3.UP, p.yaw)
	var at := p.global_position - turn.z * AHEAD
	for q: Vector3 in [Vector3(), Vector3(-0.7, 0, 0.45), Vector3(0.7, 0, 0.45), Vector3(-0.7, 0, -0.45), Vector3(0.7, 0, -0.45)]:
		var from := at + turn * q
		var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, from + Vector3.DOWN * 0.4, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit or absf(hit.position.y - p.global_position.y) > 0.12:
			game.sounds.play("deny")
			game.hud.toast("The map needs a flat, free spot in front of you")
			return
	f.unroll(p.pid, Transform3D(turn, at))


func _process(delta: float) -> void:
	var f: Field = game.site.field
	var p: Player = game.player
	if f.maps.has(p.pid) and (f.maps[p.pid].origin.distance_to(p.global_position) > LEAVE or p.pushing):
		f.roll_up(p.pid)
	for pid: int in f.maps:
		if not _open.has(pid):
			_open[pid] = _lay(f.maps[pid])
			if pid == p.pid:
				game.sounds.play("take_wood", 0.8)
	var changed := false
	for pid: int in _open.keys():
		var o: Dictionary = _open[pid]
		var goal := 1.0 if f.maps.has(pid) else 0.0
		var before: float = o.k
		o.k = move_toward(o.k, goal, delta / TIME)
		var busy: bool = o.k != before
		if before == 0.0 or o.k != before:
			var s := clampf((o.k - 0.25) / 0.6, 0.0, 1.0)
			o.mat.set_shader_parameter("open", s)
			o.roll.position.z = DEEP * (0.5 - s)
			o.roll.rotation.x = -s * DEEP / 0.045
			o.roll.scale = Vector3(1.0, 1.0 - 0.6 * s, 1.0 - 0.6 * s)      # wird beim Ausrollen dünner
			o.roll.position.y = 0.045 * o.roll.scale.y
		_pose(pid, o.k if busy else -1.0)
		if o.k <= 0.0 and goal == 0.0:
			o.node.queue_free()
			_open.erase(pid)
			changed = true
		changed = changed or before == 0.0
	if changed:
		var spots: Array[Vector4] = []
		for o: Dictionary in _open.values():
			spots.append(Vector4(o.at.origin.x, o.at.origin.z, o.at.basis.x.x, o.at.basis.x.z))
		game.world.grass.clear_at(spots)
	_wait -= delta
	if _wait <= 0.0 and not _open.is_empty():
		_wait = 0.5
		_sheet.queue_redraw()
		_paper.render_target_update_mode = SubViewport.UPDATE_ONCE


func _pose(pid: int, k: float) -> void:
	var p: Player = game.player
	if pid == p.pid:
		p.unroll = k
	elif game.net.mates.has(pid):
		game.net.mates[pid].robot.set("unroll", k)      # set() übergeht, was die Figur noch nicht kennt


func _lay(at: Transform3D) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	node.global_transform = at
	var paper := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(WIDE, DEEP)
	paper.mesh = mesh
	paper.position.y = 0.012
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map.gdshader")
	mat.set_shader_parameter("sheet", _paper.get_texture())
	mat.set_shader_parameter("open", 0.0)
	paper.material_override = mat
	node.add_child(paper)
	var roll := Node3D.new()
	node.add_child(roll)
	if Blend.parts(Blend.SITE).has("Kartenrolle"):
		Blend.put(Blend.SITE, "Kartenrolle", roll)
		Blend.put(Blend.SITE, "Kartenleiste", node, Transform3D(Basis(), Vector3(0, 0, DEEP * 0.5)))
	else:
		var k := MeshKit.new()
		k.tube(MeshKit.seg(Vector3(-WIDE * 0.52, 0, 0), Vector3(WIDE * 0.52, 0, 0)), 0.045, 20)
		var m := MeshInstance3D.new()
		m.mesh = k.mesh()
		m.material_override = Mats.paint(Color(0.05, 0.16, 0.29), 0.7)
		roll.add_child(m)
	return {"node": node, "mat": mat, "roll": roll, "k": 0.0, "at": at}
