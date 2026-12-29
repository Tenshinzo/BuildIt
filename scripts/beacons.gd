class_name Beacons
extends Control
## Zeigt die Orte, von denen das Tutorial gerade spricht: Leuchtkreis am Boden, Lichtsäule und Schild mit Entfernung.
## Liegt der Ort außerhalb des Bildes, zeigt ein Pfeil am Rand in die Richtung.

const EDGE := 115.0
const TALL := 3.4

var guide: Guide
var player: Player
var world: Node3D
var _shown := {}                 ## Name -> {at, r, node, ring, beam, show}


func setup(g: Guide, p: Player, into: Node3D) -> void:
	guide = g
	player = p
	world = into
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Namen der Orte, die gerade leuchten
func lit() -> Array:
	return _shown.keys().filter(func(n: String) -> bool: return _shown[n].on)


func _process(delta: float) -> void:
	var want := {}
	for q: Dictionary in guide.places():
		want[q.name] = q
	for n: String in want:
		var q: Dictionary = want[n]
		if not _shown.has(n):
			_shown[n] = _make(q)
		elif _shown[n].at != q.at:
			_shown[n].at = q.at
			_shown[n].node.position = q.at
	for n: String in _shown.keys():
		var s: Dictionary = _shown[n]
		s.on = want.has(n)
		s.show = move_toward(s.show, 1.0 if s.on else 0.0, delta * 2.5)
		if s.show <= 0.0 and not s.on:
			s.node.queue_free()
			_shown.erase(n)
			continue
		# Wer davorsteht, sieht nur noch den Kreis, die Säule stört sonst bei der Arbeit
		var far := _far(s)
		s.ring.set_shader_parameter("strength", s.show * (0.9 if far > 0.0 else 0.6))
		s.beam.set_shader_parameter("strength", s.show * smoothstep(0.6, 5.0, far) * 0.8)
	queue_redraw()


func _far(s: Dictionary) -> float:
	var d: Vector3 = s.at - player.global_position
	return Vector2(d.x, d.z).length() - s.r


func _make(q: Dictionary) -> Dictionary:
	var n := Node3D.new()
	n.position = q.at
	world.add_child(n)
	var out := {"at": q.at, "r": q.r, "node": n, "show": 0.0, "on": true}
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * q.r * 2.0
	var tube := CylinderMesh.new()
	tube.top_radius = q.r * 0.93
	tube.bottom_radius = q.r * 0.93
	tube.height = TALL
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 48
	for key: String in ["ring", "beam"]:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/marker.gdshader")
		mat.set_shader_parameter("ring", key == "ring")
		var m := MeshInstance3D.new()
		m.mesh = flat if key == "ring" else tube
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.y = 0.07 if key == "ring" else TALL * 0.5
		n.add_child(m)
		out[key] = mat
	return out


func _draw() -> void:
	if not player.active:
		return
	var cam := player.cam
	var area := Rect2(Vector2.ZERO, size).grow(-EDGE)
	var outside := Outside.new()      # von allen Orten außerhalb des Bildes nur der nächste, sonst liegen die Schilder übereinander
	for n: String in _shown:
		var s: Dictionary = _shown[n]
		var far := _far(s)
		var a: float = s.show * smoothstep(1.0, 3.0, far)
		var at: Vector3 = s.at + Vector3.UP * 2.3
		var local: Vector3 = cam.global_transform.affine_inverse() * at
		var p := cam.unproject_position(at) if local.z < -0.1 else Vector2.INF
		var text := "%s  %d m" % [n, roundi(far + s.r)]
		if p.is_finite() and area.has_point(p):
			if a > 0.0:
				_tag(p, text, a)
				var tip := p + Vector2(0, 32)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -12), tip + Vector2(9, -12)]), Color(UiKit.SAFETY, a))
			continue
		if far < outside.far:
			outside.far = far
			outside.local = local
			outside.text = text
			outside.show = s.show
	if outside.show > 0.0:           # Pfeil am Bildrand, in die Richtung, in die man sich drehen muss
		var local := outside.local
		var way := Vector2(local.x, -local.y if local.z < -0.1 else 0.0)
		way = way.normalized() if way.length() > 0.01 else Vector2.RIGHT
		var half := area.size * 0.5
		var k := minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		var q := area.get_center() + way * k
		var box := _tag(q, outside.text, outside.show)
		var out := minf(box.size.x * 0.5 / maxf(absf(way.x), 0.001), box.size.y * 0.5 / maxf(absf(way.y), 0.001)) + 7.0
		var side := way.orthogonal() * 15.0
		var foot := box.get_center() + way * out
		draw_colored_polygon(PackedVector2Array([foot + way * 22.0, foot + side, foot - side]), Color(UiKit.SAFETY, outside.show))


class Outside:
	var far := INF
	var local := Vector3.ZERO
	var text := ""
	var show := 0.0


func _tag(at: Vector2, text: String, a: float) -> Rect2:
	var w := UiKit.SIGN.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var r := Rect2(at - Vector2(w * 0.5 + 12.0, 17.0), Vector2(w + 24.0, 34.0))
	r.position = r.position.clamp(Vector2(8, 8), (size - r.size - Vector2(8, 8)).max(Vector2(8, 8)))
	draw_rect(r, Color(UiKit.INK, 0.86 * a))
	draw_rect(r, Color(UiKit.SAFETY, a), false, 2.0)
	draw_string(UiKit.SIGN, r.position + Vector2(12, 24), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UiKit.PAPER, a))
	return r
