class_name Marks
extends Control
## Markierungen: Wer auf eine Stelle zeigt, setzt dort für alle ein Zeichen in seiner Helmfarbe.
## Es ist auch durch Wände zu sehen, steht auf der Blaupausen-Karte und lässt sich auf ihr setzen.
## Jeder Spieler hat höchstens eines, ein neues ersetzt das alte.

const STAY := 7.0
const FAR := 160.0
const EDGE := 70.0

var game: Node
var list := {}                   ## pid -> {at, normal, age, node, ring, color}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	game.net.marked.connect(_on_marked)


## Taste X
func point() -> void:
	var hit := aim()
	if hit.is_empty() or not game.net.mark(hit.at, hit.normal):
		game.sounds.play("deny")


## Die Stelle unter dem Fadenkreuz. Auf einer Karte ist es die Stelle, die dort gezeichnet ist.
func aim() -> Dictionary:
	var cam: Camera3D = game.player.cam
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * FAR, 1 | 2 | 4 | 8 | Yard.USE_LAYER)
	var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
	var map: Dictionary = game.chart.pointed(from, dir, from.distance_to(h.position) + 0.05 if h else INF)
	if map:
		return {} if map.at == null else {"at": map.at, "normal": Vector3.UP}
	return {"at": h.position, "normal": h.normal} if h else {}


func _on_marked(pid: int, at: Vector3, normal: Vector3) -> void:
	_drop(pid)
	var people: Dictionary = game.net.people
	var color: Color = Robot.COLORS[people[pid].color if people.has(pid) else game.start.color].lerp(Color.WHITE, 0.12)
	var n := Node3D.new()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.add_child(n)
	n.global_transform = Transform3D(_basis(normal), at + normal * 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.albedo_color = color
	var rings: Array[MeshInstance3D] = []
	for i in 2:
		var t := TorusMesh.new()
		t.inner_radius = 0.24 if i == 0 else 0.225
		t.outer_radius = 0.28 if i == 0 else 0.24
		t.rings = 40
		t.ring_segments = 8
		var m := MeshInstance3D.new()
		m.mesh = t
		m.material_override = mat if i == 0 else mat.duplicate()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
		rings.append(m)
	list[pid] = {"at": at, "age": 0.0, "node": n, "rings": rings, "color": color}
	game.chart.redraw()
	if Sounds.LIST.has("marker"):
		game.sounds.play("marker")
	else:
		game.sounds.play("swap", 1.4)


static func _basis(n: Vector3) -> Basis:
	var x := n.cross(Vector3.FORWARD if absf(n.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, n, x.cross(n))


func _drop(pid: int) -> void:
	if list.has(pid):
		list[pid].node.queue_free()
		list.erase(pid)


func clear() -> void:
	for pid: int in list.keys():
		_drop(pid)


## 1, solange das Zeichen steht, am Ende verblasst es
static func shown(m: Dictionary) -> float:
	return clampf(m.age / 0.12, 0.0, 1.0) * clampf((STAY - m.age) / 0.8, 0.0, 1.0)


func _process(delta: float) -> void:
	if list.is_empty():
		return
	for pid: int in list.keys():
		var m: Dictionary = list[pid]
		m.age += delta
		if m.age >= STAY:
			_drop(pid)
			game.chart.redraw()
			continue
		var a := shown(m)
		var away: float = game.player.cam.global_position.distance_to(m.at)
		var big := clampf(away / 9.0, 0.7, 4.0)       # auch weit weg noch zu erkennen
		m.rings[0].scale = Vector3.ONE * big * (1.0 + 0.9 * exp(-m.age * 7.0))
		m.rings[0].material_override.albedo_color.a = 0.9 * a
		var wave := fposmod(m.age, 1.1) / 1.1
		m.rings[1].scale = Vector3.ONE * big * (1.0 + wave * 1.5)
		m.rings[1].material_override.albedo_color.a = 0.7 * a * (1.0 - wave)
	queue_redraw()


func _draw() -> void:
	if not game.player.active:
		return
	var cam: Camera3D = game.player.cam
	var area := Rect2(Vector2.ZERO, size).grow(-minf(EDGE, minf(size.x, size.y) * 0.2))
	for pid: int in list:
		var m: Dictionary = list[pid]
		var a := shown(m)
		var local: Vector3 = cam.global_transform.affine_inverse() * m.at
		var mine: bool = pid == game.player.pid
		var who: String = "" if mine or not game.net.people.has(pid) else game.net.people[pid].name + "   "
		var text := "%s%d m" % [who, roundi(game.player.global_position.distance_to(m.at))]
		var at := cam.unproject_position(m.at) * size / get_viewport().get_visible_rect().size if local.z < -0.1 else Vector2.INF
		if at.is_finite() and area.has_point(at):
			_pin(at, Vector2.DOWN, m, a, text)
			continue
		var way := Vector2(local.x, -local.y if local.z < -0.1 else absf(local.y) + 0.3 * absf(local.z))      # hinter einem: nach unten zeigen
		way = way.normalized() if way.length() > 0.01 else Vector2.DOWN
		var half := area.size * 0.5
		var k := minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		_pin(area.get_center() + way * k, way, m, a, text)


## Nadel mit der Spitze an der Stelle. dir: wohin die Spitze zeigt.
func _pin(tip: Vector2, dir: Vector2, m: Dictionary, a: float, text: String) -> void:
	var lift := 34.0 + 26.0 * exp(-m.age * 6.0) * absf(cos(m.age * 14.0))      # springt beim Setzen kurz auf
	var c := tip - dir * lift
	var side := dir.orthogonal()
	var dark := Color(0.02, 0.05, 0.09, 0.85 * a)
	var col := Color(m.color, a)
	draw_circle(c, 17.0, dark)
	draw_colored_polygon(PackedVector2Array([c + dir * 31.0, c + side * 14.0 + dir * 7.0, c - side * 14.0 + dir * 7.0]), dark)
	draw_circle(c, 13.5, col)
	draw_colored_polygon(PackedVector2Array([c + dir * 25.0, c + side * 11.0 + dir * 7.0, c - side * 11.0 + dir * 7.0]), col)
	draw_circle(c, 5.5, dark)
	var w := UiKit.SIGN.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var at := (c + Vector2(-w * 0.5, -25.0)).clamp(Vector2(10, 26), size - Vector2(w + 10, 10))
	draw_string_outline(UiKit.SIGN, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, dark)
	draw_string(UiKit.SIGN, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, a))
