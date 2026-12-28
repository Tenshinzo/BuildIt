class_name PartView
extends Node3D
## Zeigt ein Bauteil: Hologramm, wachsender echter Teil, Sägelinie, Schrauben und Kollision.
## Liest nur aus Site, ändert dort nichts.

const FAR := 20.0      ## Mittelpunkt der Baufront weit weg, dann läuft sie als Ebene durchs Teil

var part: Plan.Part
var site: Site
var highlight := false

var _solid := MeshInstance3D.new()
var _holo := MeshInstance3D.new()
var _extra: Node3D                       ## Sägelinie, Verschnitt, einzelne Schrauben
var _screws: Array = []                  ## [Schraube, Hologramm] je Schraube
var _plates: Array = []
var _hardware: MeshInstance3D
var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _shown_step := -2
var _was_open := false
var _origin := Vector3.INF


func setup(p: Plan.Part, s: Site) -> void:
	part = p
	site = s
	transform = p.xform
	var mesh := Shapes.body(p)
	_solid.mesh = mesh
	_solid.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_solid.visible = false
	add_child(_solid)
	_holo.mesh = Shapes.body(p, true)
	_holo.material_override = Mats.holo()
	_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_holo.visibility_range_end = 90.0
	if p.shape in [&"stone", &"beam", &"plank", &"panel"]:
		_holo.set_instance_shader_parameter("half_size", p.size * 0.5)
	add_child(_holo)

	if p.shape in [&"gable", &"birdfront", &"birdback"]:
		_shape.shape = mesh.create_convex_shape()
	else:
		var b := BoxShape3D.new()
		b.size = p.size.max(Vector3.ONE * 0.02)
		_shape.shape = b
	_body.add_child(_shape)
	_body.collision_mask = 0
	_body.set_meta("part", p.id)
	add_child(_body)
	refresh()


## Beim ersten Schlag: von hier aus wird der Stein echt.
func strike_from(world: Vector3) -> void:
	if _origin == Vector3.INF:
		_origin = (to_local(world)).clamp(-part.size * 0.5, part.size * 0.5)
		_set_front(_solid)
		_set_front(_holo)


func refresh() -> void:
	var step := site.step(part.id)
	var open := site.is_open(part.id)
	visible = not part.late or part.stage <= site.stage
	if preview and step < part.steps.size():
		_solid.visible = true
		_holo.visible = false
		_solid.set_instance_shader_parameter("progress", 1.0)
		if _extra:
			_extra.visible = false
		return
	if step != _shown_step or open != _was_open:
		_was_open = open
		_shown_step = step
		_rebuild(step, open)
		refilter()
	var steps := part.steps.size()
	var body_done := step > 0
	var amount := 1.0 if body_done else site.step_progress(part.id, 0)
	_solid.visible = amount > 0.0
	_solid.set_instance_shader_parameter("progress", amount)
	_holo.set_instance_shader_parameter("progress", amount)
	if step < steps and part.steps[step].act == Plan.SCREW and open:
		_refresh_screws(step)


## Vorschau des fertigen Zustands an- oder abschalten
func set_preview(on: bool) -> void:
	if on == preview or done():
		return
	preview = on
	refresh()
	refilter()


func refilter() -> void:
	if preview or done():
		return
	var show := filter < 0 or site.act(part.id) == filter
	_holo.visible = show and _shown_step == 0
	if _extra:
		_extra.visible = show


func done() -> bool:
	return _shown_step >= part.steps.size()


func _rebuild(step: int, open: bool) -> void:
	if _extra:
		_extra.queue_free()
		_extra = null
	_screws.clear()
	_plates.clear()
	_holo.material_overlay = null
	_solid.material_overlay = null
	var finished := step >= part.steps.size()
	var act: int = -1 if finished else part.steps[step].act
	_body.collision_layer = (1 if part.solid and part.shape != &"frame" and part.shape != &"glass" else 0) if finished else ((2 << act) if open else 0)      # beim Einsetzen von Glas ist das Yard.USE_LAYER
	_aim_box(act)
	if part.shape == &"glass":
		_solid.material_override = Mats.glass()
		_solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_solid.material_override = Mats.build(part.material, step == 0, part.steps[0].act)
	_set_front(_solid)
	_set_front(_holo)
	_holo.visible = step == 0
	_set_tone(_holo, part.steps[0].act, open)
	if finished:
		if not part.screws.is_empty() and _hardware == null:
			_hardware = MeshInstance3D.new()
			_hardware.mesh = Shapes.hardware(part)
			_hardware.material_override = Mats.graphite()
			_hardware.visibility_range_end = 25.0
			_hardware.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_hardware)
		return
	if _hardware:                 # in der Testwelt fangen fertige Teile wieder von vorn an
		_hardware.queue_free()
		_hardware = null
	if not open:
		return
	_extra = Node3D.new()
	add_child(_extra)
	if act == Plan.SAW:
		_build_cut()
	elif act == Plan.SCREW:
		_build_screws()


## Beim Sägen zählt das überstehende Stück mit, sonst trifft das Fadenkreuz die Linie am Ende nicht.
func _aim_box(act: int) -> void:
	if not _shape.shape is BoxShape3D:
		return
	var size := part.size.max(Vector3.ONE * 0.02)
	var at := Vector3()
	if act == Plan.SAW and part.cut.mode == &"cross":
		size += part.cut.dir.abs() * part.cut.stub
		at = part.cut.dir * part.cut.stub * 0.5
	(_shape.shape as BoxShape3D).size = size
	_shape.position = at


func _set_tone(m: MeshInstance3D, act: int, open: bool) -> void:
	var c := Mats.TONES[act]
	m.set_instance_shader_parameter("tone", Vector3(c.r, c.g, c.b))
	var glow := 1.0 if open else (0.34 if part.stage == site.stage else 0.20)
	m.set_instance_shader_parameter("glow", glow * (1.6 if highlight and open else 1.0))


func set_highlight(on: bool) -> void:
	if on != highlight:
		highlight = on
		if not done():
			_set_tone(_holo, part.steps[0].act, site.is_open(part.id))


## Scanner: Umriss durch Wände hindurch
func set_scan(on: bool) -> void:
	var m: Material = null
	if on:
		if _scan_mats.is_empty():
			for c in Mats.TONES:
				var g := StandardMaterial3D.new()
				g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				g.no_depth_test = true
				g.albedo_color = c * 0.35
				_scan_mats.append(g)
		m = _scan_mats[site.act(part.id)]
	_holo.material_overlay = m if _holo.visible else null
	_solid.material_overlay = m if not _holo.visible else null


static var _scan_mats: Array[StandardMaterial3D] = []
static var filter := -1  ## Farbfilter: nur Hologramme dieser Tätigkeit zeigen, -1 zeigt alle
var preview := false     ## zeigt sich schon fertig


func _set_front(m: MeshInstance3D) -> void:
	var from: Vector3
	var span: Vector2
	if not part.cut.is_empty():
		var dir := cut_axis()
		var half := (part.size * 0.5).dot(dir.abs())
		from = -dir * FAR
		span = Vector2(FAR - half, FAR + half)
	else:
		from = _origin if _origin != Vector3.INF else Vector3(0, -part.size.y * 0.5, 0)
		var a := part.size * 0.5
		var mid := Vector3(part.size.x * 0.5, part.size.y * 0.5, 0) if part.shape == &"gable" else Vector3()
		span = Vector2(0.0, (((from - mid).abs()) + a).length())
	m.set_instance_shader_parameter("reveal_origin", from)
	m.set_instance_shader_parameter("reveal_span", span)


# --- Sägen ---

func cut_axis() -> Vector3:
	return part.cut.dir if part.cut.mode == &"cross" else (part.cut.b - part.cut.a).normalized()


## Punkt der Sägelinie bei einem Schnitt entlang des Teils, t von 0 bis 1
func _on_line(t: float) -> Vector3:
	return (part.cut.a as Vector3).lerp(part.cut.b, t) + part.cut.dir * (float(part.cut.get("rise", 0.0)) * 4.0 * t * (1.0 - t))


## Wo die Säge gerade steht: {pos, normal, along} in Weltkoordinaten
## through: Schnitt entlang des Bretts, along zeigt dann dorthin, wo noch nicht gesägt ist
func cut_spot(eye: Vector3) -> Dictionary:
	var t := site.step_progress(part.id, 0)
	if part.cut.mode != &"cross":
		var n := Vector3.BACK if part.shape in [&"arch", &"door", &"frame", &"birdfront", &"birdback"] else Vector3.UP
		if n == Vector3.BACK and to_local(eye).z < 0.0:
			n = Vector3.FORWARD
		var at := _on_line(t)
		var on := (_on_line(minf(t + 0.01, 1.0)) - _on_line(minf(t, 0.99))).normalized()
		if n == Vector3.FORWARD:
			at.z = -at.z
		return {"pos": to_global(at), "normal": global_basis * n, "along": (global_basis * on).normalized(), "through": true}
	# Quer: auf der Seite des Balkens, die zum Spieler zeigt, dreimal hin und her
	var dir: Vector3 = part.cut.dir
	var axis := dir.abs().max_axis_index()
	var end := dir * (part.size[axis] * 0.5)
	var to := to_local(eye) - end
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	if absf(to[b]) / part.size[b] > absf(to[a]) / part.size[a]:
		var swap := a
		a = b
		b = swap
	var normal := Vector3()
	normal[a] = signf(to[a]) if to[a] != 0.0 else 1.0
	var along := Vector3()
	along[b] = 1.0
	var w := pingpong(t * 3.0, 1.0) * 2.0 - 1.0
	var pos := end + normal * (part.size[a] * 0.5 + 0.001) + along * (w * part.size[b] * 0.40)
	return {"pos": to_global(pos), "normal": global_basis * normal, "along": global_basis * along, "through": false}


func _build_cut() -> void:
	var line := MeshInstance3D.new()
	var stub := MeshInstance3D.new()
	if part.cut.mode == &"long":
		var a: Vector3 = part.cut.a
		var b: Vector3 = part.cut.b
		var size := Vector3.ONE * 0.006
		size[(b - a).abs().max_axis_index()] = a.distance_to(b)
		line.mesh = Shapes.box(size, 0.001)
		line.position = (a + b) * 0.5
	elif part.cut.mode == &"curve":
		var k := MeshKit.new()
		for z: float in [0.0, -2.0 * part.cut.a.z]:      # vorn und hinten
			var p := PackedVector3Array()
			for i in 29:
				p.append(_on_line(i / 28.0) + Vector3(0, 0, z))
			k.tube(p, 0.004, 6)
		line.mesh = k.mesh()
	else:
		var dir: Vector3 = part.cut.dir
		var axis := dir.abs().max_axis_index()
		var ring := part.size + Vector3.ONE * 0.010
		ring[axis] = 0.006
		line.mesh = Shapes.box(ring, 0.001)
		line.position = dir * (part.size[axis] * 0.5 + 0.002)
		stub.mesh = Shapes.box(stub_size())
		stub.position = stub_center()
		stub.material_override = Mats.holo()
		stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stub.set_instance_shader_parameter("progress", 0.0)
		stub.set_instance_shader_parameter("tone", Vector3(1.0, 0.24, 0.06))
		stub.set_instance_shader_parameter("glow", 0.7)
		stub.set_instance_shader_parameter("half_size", stub_size() * 0.5)
	line.material_override = _line_material()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_extra.add_child(line)
	_extra.add_child(stub)


static var _line_mat: StandardMaterial3D

static func _line_material() -> StandardMaterial3D:
	if _line_mat == null:
		_line_mat = Mats.glowing(Color(1.0, 0.36, 0.04), 2.4)
		_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_line_mat.albedo_color.a = 0.8
	return _line_mat


func stub_size() -> Vector3:
	if part.cut.mode != &"cross":
		var s := Vector3.ONE * 0.04
		var axis := cut_axis().abs().max_axis_index()
		s[axis] = part.size[axis] * 0.9
		return s
	var axis: int = part.cut.dir.abs().max_axis_index()
	var size := part.size - Vector3.ONE * 0.004
	size[axis] = part.cut.stub
	return size


func stub_center() -> Vector3:
	if part.cut.mode != &"cross":
		return (part.cut.a + part.cut.b) * 0.5 + part.cut.dir * 0.08 + Vector3.UP * 0.03
	var axis: int = part.cut.dir.abs().max_axis_index()
	return part.cut.dir * (part.size[axis] * 0.5 + part.cut.stub * 0.5 + 0.004)


# --- Schrauben ---

func _build_screws() -> void:
	for x in part.screws:
		var real := MeshInstance3D.new()
		real.mesh = Shapes.screw()
		real.material_override = Mats.brass()
		real.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		real.visible = false
		var ghost := MeshInstance3D.new()
		ghost.mesh = Shapes.screw()
		ghost.material_override = _screw_glow()
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_extra.add_child(real)
		_extra.add_child(ghost)
		ghost.transform = x.translated_local(Vector3.UP * 0.03)
		_screws.append([real, ghost])
	for q in part.plates:
		var m := MeshInstance3D.new()
		m.mesh = Shapes.plate(q[1])
		m.transform = q[0]
		m.material_override = Mats.graphite()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_extra.add_child(m)


static var _glow_mat: StandardMaterial3D

static func _screw_glow() -> StandardMaterial3D:
	if _glow_mat == null:
		_glow_mat = Mats.glowing(Mats.TONES[2], 2.2)
	return _glow_mat


static var me := 0       ## Nummer des Spielers an diesem Bildschirm. Er sieht so viele Schrauben gleichzeitig, wie er eindreht.


func _bundle() -> int:
	return site.bundle(me, part.id) if site.players.has(me) else 1


func screw_index() -> int:
	var s := site.step(part.id)
	if s >= part.steps.size():
		return -1
	var b := _bundle()
	return mini(int(site.step_progress(part.id, s) * part.screws.size() / b + 0.0001) * b, part.screws.size() - 1)


## Kopf der aktuellen Schraube in Weltkoordinaten
func screw_spot() -> Transform3D:
	var i := maxi(screw_index(), 0)
	var lift := 0.045 * (1.0 - site.screw_fraction(part.id, me if site.players.has(me) else 0))
	return (global_transform * part.screws[i].translated_local(Vector3.UP * lift)).orthonormalized()


func _refresh_screws(step: int) -> void:
	var now := site.step_progress(part.id, step) * part.screws.size() + 0.0001
	var b := _bundle()
	for i in _screws.size():
		var from := floori(i / float(b)) * b
		var f := clampf((now - from) / minf(b, _screws.size() - from), 0.0, 1.0)
		_screws[i][0].visible = f > 0.001
		_screws[i][1].visible = f <= 0.001
		if f > 0.0:
			_screws[i][0].transform = part.screws[i].translated_local(Vector3.UP * 0.045 * (1.0 - f)) * Transform3D(Basis(Vector3.UP, -f * TAU * 5.0), Vector3())
