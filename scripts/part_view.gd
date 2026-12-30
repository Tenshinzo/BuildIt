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
var _light: Node3D                       ## Licht einer fertigen Lampe
var _stubs: Array[Dictionary] = []       ## Überstand, der erst in einem späteren Gang abgesägt wird: {step, real, holo}
var _layers: Array[Dictionary] = []      ## Lagen, die erst in einem späteren Gang entstehen: {step, cut, layer, real, trim, holo}
var _trim: MeshInstance3D                ## Metall am Teil, siehe Shapes.trim
var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _aim: Array[CollisionShape3D] = []   ## zusätzliche Flächen zum Anvisieren, nur beim Schrauben
var _shown_step := -2
var _was_open := false
var _origin := Vector3.INF


func setup(p: Plan.Part, s: Site) -> void:
	part = p
	site = s
	transform = p.xform
	var mesh := Shapes.body(p)
	var base := -1
	for i in range(1, p.steps.size()):
		if p.cut_of(i).has("layer"):
			base = 0
	_solid.mesh = Shapes.body(p, false, base)
	_solid.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_solid.visible = false
	add_child(_solid)
	if Shapes.trim(p, base):
		_trim = _metal(base)
	_holo.mesh = Shapes.ghost(p, base)
	_holo.material_override = Mats.holo()
	_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_holo.visibility_range_end = 90.0
	if p.shape in [&"stone", &"beam", &"plank", &"panel", &"girder", &"sheet"] and not Craft.part(p):
		_holo.set_instance_shader_parameter("half_size", p.size * 0.5)
	add_child(_holo)
	for i in range(1, p.steps.size()):
		var cut := p.cut_of(i)
		if cut.has("layer"):
			_add_layer(i, cut)
		elif cut:
			_stubs.append({"step": i, "real": _stub(p.cut_of(i)), "holo": _stub(p.cut_of(i), Mats.holo())})

	if p.shape in [&"gable", &"gablewall", &"birdfront", &"birdback", &"ridge", &"ridgesheet"]:
		_shape.shape = mesh.create_convex_shape()
	else:
		var b := BoxShape3D.new()
		b.size = p.size.max(Vector3.ONE * 0.02)
		_shape.shape = b
	_body.add_child(_shape)
	for q in p.steps_at:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = q.size
		c.position = q.get_center()
		_body.add_child(c)
	_body.collision_mask = 0
	_body.set_meta("part", p.id)
	add_child(_body)
	refresh()


## Beim ersten Schlag: von hier aus wird der Stein echt.
func strike_from(world: Vector3) -> void:
	if _origin == Vector3.INF:
		_origin = (to_local(world)).clamp(-part.size * 0.5, part.size * 0.5)
		_fronts()


func _fronts() -> void:
	_set_front(_solid)
	_set_front(_holo)
	if _trim:
		_set_front(_trim)
	for s in _stubs:
		_set_front(s.real)
		_set_front(s.holo)
	for l in _layers:
		for m: MeshInstance3D in [l.real, l.trim, l.holo]:
			if m:
				_set_front(m, l.cut)


## Das Metall einer Lage, -1 für alles
func _metal(layer: int) -> MeshInstance3D:
	var mesh := Shapes.trim(part, layer)
	if mesh == null:
		return null
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if part.shape != &"benchframe":
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _add_layer(step: int, cut: Dictionary) -> void:
	var real := MeshInstance3D.new()
	real.mesh = Shapes.body(part, false, cut.layer)
	real.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(real)
	var ghost := MeshInstance3D.new()
	ghost.mesh = Shapes.ghost(part, cut.layer)
	ghost.material_override = Mats.holo()
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ghost.visibility_range_end = 90.0
	add_child(ghost)
	_layers.append({"step": step, "cut": cut, "real": real, "trim": _metal(cut.layer), "holo": ghost})


## Fertig oder in der Vorschau steckt alles in einem Modell, sonst zeigt jede Lage ihren eigenen Stand.
func _refresh_layers(whole: bool, step: int) -> void:
	if _layers.is_empty():
		return
	var base := -1 if whole else 0
	_solid.mesh = Shapes.body(part, false, base)
	if _trim:
		_trim.mesh = Shapes.trim(part, base)
	for l in _layers:
		var amount := 1.0 if step > l.step else site.step_progress(part.id, l.step)
		for m: MeshInstance3D in [l.real, l.trim, l.holo]:
			if m:
				m.visible = not whole and (amount > 0.0 if m != l.holo else step <= l.step and _shows())
				m.set_instance_shader_parameter("progress", amount)


## Der Überstand als eigenes Modell, echt oder als Hologramm
func _stub(cut: Dictionary, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Shapes.offcut(part, cut)
	m.position = Shapes.offcut_at(part, cut)
	m.material_override = mat
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if mat:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 90.0
		if cut.mode == &"cross":
			m.set_instance_shader_parameter("half_size", Shapes.offcut_size(part, cut) * 0.5)
	add_child(m)
	return m


func refresh() -> void:
	var step := site.step(part.id)
	var open := site.is_open(part.id)
	visible = (not part.late or part.stage <= site.stage) and (not part.shy or open or step > 0 or preview)
	if preview and step < part.steps.size():
		_solid.visible = true
		_holo.visible = false
		_solid.set_instance_shader_parameter("progress", 1.0)
		if _trim:
			_trim.visible = true
			_trim.set_instance_shader_parameter("progress", 1.0)
		_refresh_layers(true, step)
		for s in _stubs:
			s.real.visible = false
			s.holo.visible = false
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
	if _trim:
		_trim.visible = amount > 0.0
		_trim.set_instance_shader_parameter("progress", amount)
	_refresh_layers(step >= steps, step)
	for s in _stubs:
		s.real.visible = amount > 0.0 and step <= s.step
		s.real.set_instance_shader_parameter("progress", amount)
		s.holo.set_instance_shader_parameter("progress", amount)
	if step < steps and part.steps[step].act == Plan.SCREW and open:
		_refresh_screws()
	if part.seams:
		_refresh_beads()
	_sink(step)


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
	var show := _shows()
	_holo.visible = show and _shown_step == 0
	for l in _layers:
		l.holo.visible = show and _shown_step <= l.step
	for s in _stubs:
		s.holo.visible = _holo.visible
	if _extra:
		_extra.visible = show


func _shows() -> bool:
	return filter < 0 or site.act(part.id) == filter


## Ein einfacher Körper wirft den Schatten für viele Teile gemeinsam.
func hide_shadow() -> void:
	_solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func done() -> bool:
	return _shown_step >= part.steps.size()


func _rebuild(step: int, open: bool) -> void:
	if _extra:
		_extra.queue_free()
		_extra = null
	_veiled = null
	_screws.clear()
	_plates.clear()
	_holo.material_overlay = null
	_solid.material_overlay = null
	var finished := step >= part.steps.size()
	var act: int = -1 if finished else part.steps[step].act
	_body.collision_layer = (1 if part.solid and part.shape not in [&"frame", &"archframe", &"wicket", &"fanlight", &"glass"] else 0) if finished else ((2 << act) if open else 0)      # beim Einsetzen von Glas ist das Yard.USE_LAYER
	_aim_box(step, open)
	if part.shape in [&"glass", &"pane"]:
		_solid.material_override = Mats.glass() if part.shape == &"glass" else Mats.clear()
		_solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif Craft.part(part):
		_solid.material_override = Craft.material(Craft.part(part)[1], step == 0, part.steps[0].act)
	else:
		_solid.material_override = Mats.build(part.material, step == 0, part.steps[0].act)
	if _trim:
		_trim.material_override = Mats.build(&"iron", step == 0, part.steps[0].act)
	for l in _layers:
		l.real.material_override = Mats.build(part.material, step <= l.step, Plan.SAW)
		if l.trim:
			l.trim.material_override = Mats.build(&"iron", step <= l.step, Plan.SAW)
	if finished and part.shape in [&"paving", &"tiles"] and part.cuts.is_empty() and part.label != "Forecourt slab":
		_solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF       # liegt flach zwischen anderen
	_fronts()
	_holo.visible = step == 0
	for s in _stubs:
		s.real.material_override = Mats.build(part.material, step == 0, part.steps[0].act)
		s.holo.visible = step == 0
	_set_tones(open)
	if finished:
		if not part.screws.is_empty() and _hardware == null:
			_hardware = MeshInstance3D.new()
			_hardware.mesh = Shapes.hardware(part)
			_hardware.material_override = Mats.graphite()
			_hardware.visibility_range_end = 25.0
			_hardware.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_hardware)
		if part.shape == &"lamp" and _light == null:
			_light = Interior.glow(part.size)
			add_child(_light)
		elif part.shape == &"lantern" and _light == null:
			_light = Fittings.lantern_light(part.size, World.is_night(site.clock))
			add_child(_light)
		elif _light == null and Fittings.writing(part):
			_light = Fittings.writing(part)
			add_child(_light)
		return
	if _hardware:                 # in der Testwelt fangen fertige Teile wieder von vorn an
		_hardware.queue_free()
		_hardware = null
	if not open:
		return
	_extra = Node3D.new()
	add_child(_extra)
	if act == Plan.SAW:
		_build_cut(step)
	elif act == Plan.SCREW:
		_build_screws()
	elif act == Plan.WELD:
		_build_seams()
	elif act == Plan.HAMMER and step > 0:
		_build_collar()


## Woran man das Teil anvisieren kann: alles, was man von ihm sieht. Dazu gehören Überstände, die noch
## abgesägt werden, und beim Schrauben die Schraubenköpfe und Winkel neben dem Holz.
func _aim_box(step: int, open: bool) -> void:
	for c in _aim:
		c.queue_free()
	_aim.clear()
	if _shape.shape is BoxShape3D:
		var box := AABB(-part.size * 0.5, part.size)
		for i in range(step, part.steps.size()):
			var cut := part.cut_of(i)
			if cut.get("mode") == &"cross":
				var end: Vector3 = cut.dir * ((part.size * 0.5).dot(cut.dir.abs()) + cut.stub)
				box = box.expand(end)
			elif cut.get("mode") == &"curve":        # der Rohling steht über dem Bogen noch über
				box = box.expand(Vector3(0, part.size.y * 0.5 + Shapes.OVER, 0))
		(_shape.shape as BoxShape3D).size = box.size.max(Vector3.ONE * 0.02)
		_shape.position = box.get_center()
	if open and part.shape == &"gablewall" and part.cut_of(step):        # der ganze Block, solange der Keil noch dran ist
		_add_aim(Transform3D(Basis(), part.size * Vector3(0.5, 0.5, 0)), part.size)
	if open and step < part.steps.size() and part.steps[step].act == Plan.SCREW:
		for x in part.screws:
			_add_aim(x.translated_local(Vector3.UP * 0.03), Vector3(0.07, 0.10, 0.07))
		for q in part.plates:
			_add_aim(q[0], q[1] + Vector3.ONE * 0.02)


func _add_aim(at: Transform3D, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.transform = at
	_body.add_child(c)
	_aim.append(c)


func _set_tone(m: MeshInstance3D, act: int, open: bool) -> void:
	var c := Mats.TONES[act]
	m.set_instance_shader_parameter("tone", Vector3(c.r, c.g, c.b))
	var glow := 1.0 if open else (0.34 if part.stage == site.stage else 0.20)
	m.set_instance_shader_parameter("glow", glow * (1.6 if highlight and open else 1.0))


func _set_tones(open: bool) -> void:
	_set_tone(_holo, part.steps[0].act, open)
	for s in _stubs:
		_set_tone(s.holo, part.steps[0].act, open)
	for l in _layers:             # die Lage, die gerade dran ist, leuchtet am hellsten
		_set_tone(l.holo, Plan.SAW, open and l.step == _shown_step)


func set_highlight(on: bool) -> void:
	if on != highlight:
		highlight = on
		if _veiled:
			_veiled.visible = on
		if not done():
			_set_tones(site.is_open(part.id))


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


func _set_front(m: MeshInstance3D, cut := {}) -> void:
	var from: Vector3
	var span: Vector2
	var first: Dictionary = cut if cut else part.cut_of(0)
	if first:
		var dir := cut_axis(first)
		var half := (part.size * 0.5).dot(dir.abs())
		from = -dir * FAR
		span = Vector2(FAR - half, FAR + half)
	else:
		from = _origin if _origin != Vector3.INF else Vector3(0, -part.size.y * 0.5, 0)
		var a := part.size * 0.5
		var mid := Vector3(part.size.x * 0.5, part.size.y * 0.5, 0) if part.shape in [&"gable", &"gablewall"] else Vector3()
		span = Vector2(0.0, (((from - mid).abs()) + a).length())
	m.set_instance_shader_parameter("reveal_origin", from - m.position)
	m.set_instance_shader_parameter("reveal_span", span)


# --- Sägen ---

func cut_axis(cut: Dictionary) -> Vector3:
	if cut.mode == &"brace":
		return Vector3.RIGHT
	return cut.dir if cut.mode == &"cross" else (cut.b - cut.a).normalized()


## Punkt der Sägelinie bei einem Schnitt entlang des Teils, t von 0 bis 1
func _on_line(cut: Dictionary, t: float) -> Vector3:
	return (cut.a as Vector3).lerp(cut.b, t) + cut.dir * (float(cut.get("rise", 0.0)) * 4.0 * t * (1.0 - t))


## Der Sägegang, um den es gerade geht: der laufende, sonst der nächste oder letzte
func _saw_step() -> int:
	var last := 0
	for i in part.steps.size():
		if part.steps[i].act == Plan.SAW:
			last = i
			if i >= site.step(part.id):
				break
	return last


## Wo die Säge gerade steht: {pos, normal, along} in Weltkoordinaten
## through: Schnitt entlang des Bretts, along zeigt dann dorthin, wo noch nicht gesägt ist
func cut_spot(eye: Vector3) -> Dictionary:
	var step := _saw_step()
	var cut := part.cut_of(step)
	var t := site.step_progress(part.id, step)
	if cut.mode == &"brace":              # eine Strebe nach der anderen, jede quer am unteren Ende
		var i := mini(int(t * cut.ends.size()), cut.ends.size() - 1)
		var side := Vector3(0, 0, 1.0 if to_local(eye).z >= 0.0 else -1.0)
		var over: Vector3 = side.cross(cut.ends[i][1])
		var w := pingpong((t * cut.ends.size() - i) * 2.0, 1.0) * 2.0 - 1.0
		return {"pos": to_global(cut.ends[i][0] + side * 0.026 + over * w * 0.02), "normal": global_basis * side, "along": global_basis * over, "through": false}
	if cut.mode != &"cross":
		var n: Vector3 = Vector3.BACK if part.shape in [&"arch", &"door", &"frame", &"birdfront", &"birdback"] else cut.get("face", Vector3.UP)
		if n == Vector3.BACK and to_local(eye).z < 0.0 and part.shape != &"stone":
			n = Vector3.FORWARD
		var at := _on_line(cut, t)
		var on := (_on_line(cut, minf(t + 0.01, 1.0)) - _on_line(cut, minf(t, 0.99))).normalized()
		if n == Vector3.FORWARD:
			at.z = -at.z
		return {"pos": to_global(at), "normal": global_basis * n, "along": (global_basis * on).normalized(), "through": true}
	# Quer: auf der Seite des Balkens, die zum Spieler zeigt, dreimal hin und her
	var dir: Vector3 = cut.dir
	var axis := dir.abs().max_axis_index()
	var end := dir * (part.size[axis] * 0.5)
	var to := to_local(eye) - end
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	if absf(to[b]) / part.size[b] > absf(to[a]) / part.size[a]:
		var swap := a
		a = b
		b = swap
	if part.shape == &"railing":          # erst der obere Holm, dann der untere
		var up := t < 0.5
		var face := Vector3(0, 0, signf(to.z) if to.z != 0.0 else 1.0)
		var on := end + face * (0.066 if up else 0.031) + Vector3.UP * (part.size.y * 0.5 - 0.03 if up else 0.16 - part.size.y * 0.5)
		on.y += (pingpong(t * 6.0, 1.0) * 2.0 - 1.0) * 0.022
		return {"pos": to_global(on), "normal": global_basis * face, "along": global_basis * Vector3.UP, "through": false}
	var normal := Vector3()
	normal[a] = signf(to[a]) if to[a] != 0.0 else 1.0
	var along := Vector3()
	along[b] = 1.0
	var w := pingpong(t * 3.0, 1.0) * 2.0 - 1.0
	var pos := end + normal * (part.size[a] * 0.5 + 0.001) + along * (w * part.size[b] * 0.40)
	return {"pos": to_global(pos), "normal": global_basis * normal, "along": global_basis * along, "through": false}


func _build_cut(step: int) -> void:
	var cut := part.cut_of(step)
	var line := MeshInstance3D.new()
	if cut.has("waste"):
		var k := MeshKit.new()
		k.tube(PackedVector3Array([cut.a, cut.b]), 0.005, 6)
		if part.shape == &"gablewall":
			k.tube(PackedVector3Array([cut.a * Vector3(1, 1, -1), cut.b * Vector3(1, 1, -1)]), 0.005, 6)
		line.mesh = k.mesh()
	elif cut.mode == &"long":
		var a: Vector3 = cut.a
		var b: Vector3 = cut.b
		var size := Vector3.ONE * 0.006
		size[(b - a).abs().max_axis_index()] = a.distance_to(b)
		line.mesh = Shapes.box(size, 0.001)
		line.position = (a + b) * 0.5
	elif cut.mode == &"brace":
		var k := MeshKit.new()
		for e: Array in cut.ends:
			k.box(e[0], Vector3(0.006, 0.058, 0.062), Basis(Vector3.BACK, atan2(e[1].y, e[1].x)), 0.001)
		line.mesh = k.mesh()
	elif cut.mode == &"curve":
		var k := MeshKit.new()
		for z: float in [0.0, -2.0 * cut.a.z]:      # vorn und hinten
			var p := PackedVector3Array()
			for i in 29:
				p.append(_on_line(cut, i / 28.0) + Vector3(0, 0, z))
			k.tube(p, 0.004, 6)
		line.mesh = k.mesh()
	else:
		var dir: Vector3 = cut.dir
		var axis := dir.abs().max_axis_index()
		var ring := part.size + Vector3.ONE * 0.010
		ring[axis] = 0.006
		line.mesh = Shapes.box(ring, 0.001)
		if part.shape == &"railing":
			var k := MeshKit.new()
			Shapes.rail_ends(k, part.size, 0.006, 0.010)
			line.mesh = k.mesh()
		line.position = dir * (part.size[axis] * 0.5 + 0.002)
	if step == 0 and cut.mode in [&"cross", &"curve"]:        # in späteren Gängen steht der Überstand schon echt da
		var stub := _stub(cut, Mats.holo())
		stub.reparent(_extra, false)
		stub.set_instance_shader_parameter("progress", 0.0)
		stub.set_instance_shader_parameter("tone", Vector3(1.0, 0.24, 0.06))
		stub.set_instance_shader_parameter("glow", 0.7)
	line.material_override = _line_material()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_extra.add_child(line)
	# Dieselbe Linie noch einmal, schwächer und durch alles hindurch: So sieht man sie auch, wenn ein anderes Teil davor sitzt.
	_veiled = line.duplicate()
	_veiled.material_override = _veil_material()
	_veiled.visible = highlight
	_extra.add_child(_veiled)


var _veiled: MeshInstance3D
static var _veil_mat: StandardMaterial3D

static func _veil_material() -> StandardMaterial3D:
	if _veil_mat == null:
		_veil_mat = Mats.glowing(Color(1.0, 0.36, 0.04), 1.6)
		_veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_veil_mat.albedo_color.a = 0.55
		_veil_mat.no_depth_test = true
		_veil_mat.render_priority = 90
	return _veil_mat


static var _line_mat: StandardMaterial3D

static func _line_material() -> StandardMaterial3D:
	if _line_mat == null:
		_line_mat = Mats.glowing(Color(1.0, 0.36, 0.04), 2.4)
		_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_line_mat.albedo_color.a = 0.8
	return _line_mat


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


# --- Stützen ---

var _depth: Tween
var _raised := 0.0

## Eine Stütze steckt erst nur mit der Spitze im Loch und geht mit jedem Schlag tiefer hinein.
func _sink(step: int) -> void:
	if part.steps.size() < 2 or part.steps[0].act != Plan.PLACE or part.steps[1].act != Plan.HAMMER:
		return
	var goal := Plan.DEEP * 0.8 * (1.0 - site.step_progress(part.id, 1)) if step == 1 else 0.0
	if is_equal_approx(goal, _raised):
		return
	var fresh := goal > _raised
	_raised = goal
	if _depth:
		_depth.kill()
	var to := part.xform.origin + Vector3(0, goal, 0)
	if fresh or not is_inside_tree():       # gerade hingestellt
		position = to
		return
	_depth = create_tween()
	_depth.tween_property(self, "position", to, 0.07)


## Leuchtender Ring um die Stütze: hier ist der Hammer dran
func _build_collar() -> void:
	var m := MeshInstance3D.new()
	var k := MeshKit.new()
	var s := part.size if part.label != "Lamp post" else Vector3(part.size.x, 0.095, 0.095)
	for y: float in [-1.0, 1.0]:
		k.box(Vector3(0.25, y * (s.y * 0.5 + 0.006), 0), Vector3(0.05, 0.010, s.z + 0.022), Basis(), 0.002)
		k.box(Vector3(0.25, 0, y * (s.z * 0.5 + 0.006)), Vector3(0.05, s.y + 0.022, 0.010), Basis(), 0.002)
	m.mesh = k.mesh()
	m.material_override = Mats.glowing(Mats.TONES[Plan.HAMMER], 2.6)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_extra.add_child(m)


# --- Schweißnähte ---

const COOL := 3.0         ## Sekunden, bis eine Naht nicht mehr glüht
var _beads: Array[MeshInstance3D] = []
var _hot: Array[Tween] = []
var _lines: Array[MeshInstance3D] = []
var _kit: Node3D

static var _seam_mat: StandardMaterial3D


## Eine Naht als Transform: y läuft an ihr entlang, z zeigt von der Fläche weg
func _seam_frame(i: int) -> Transform3D:
	var s: Dictionary = part.seams[i]
	var y: Vector3 = (s.b - s.a).normalized()
	return Transform3D(Basis(y.cross(s.n), y, s.n), s.a)


func _refresh_beads() -> void:
	var t := site.turns(part.id) if _shown_step > 0 else PackedFloat32Array()
	if t.is_empty() and _beads.is_empty():
		return
	if _beads.is_empty():
		for i in part.seams.size():
			var m := MeshInstance3D.new()
			m.mesh = Shapes.bead(site.seam_length(part.id, i))
			m.material_override = Mats.bead()
			m.transform = _seam_frame(i)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.visibility_range_end = 45.0
			m.set_meta("at", t[i])
			add_child(m)
			_beads.append(m)
			_hot.append(null)
	for i in _beads.size():
		var now := t[i] if i < t.size() else 0.0
		var m := _beads[i]
		m.visible = now > 0.0
		m.set_instance_shader_parameter("front", now * site.seam_length(part.id, i) + (0.001 if now >= 1.0 else 0.0))
		if now > m.get_meta("at"):
			if _hot[i]:
				_hot[i].kill()
			_hot[i] = create_tween()
			_hot[i].tween_method(func(k: float) -> void: m.set_instance_shader_parameter("live", k), 1.0, 0.0, COOL)
		m.set_meta("at", now)
		if i < _lines.size() and is_instance_valid(_lines[i]):
			_lines[i].visible = now < 1.0


## Leuchtende Linien, wo geschweißt werden muss, und daneben das Schweiß-Set
func _build_seams() -> void:
	if _seam_mat == null:
		_seam_mat = Mats.glowing(Mats.TONES[Plan.WELD], 3.0)
	_lines.clear()
	for i in part.seams.size():
		var m := MeshInstance3D.new()
		var far := site.seam_length(part.id, i)
		m.mesh = Shapes.box(Vector3(0.008, far, 0.006), 0.001)
		m.transform = _seam_frame(i) * Transform3D(Basis(), Vector3(0, far * 0.5, 0))
		m.material_override = _seam_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_extra.add_child(m)
		_lines.append(m)
	_kit = Weld.kit()
	_kit.top_level = true
	_kit.visible = false
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.30, 0.40, 0.44)
	c.shape = s
	c.position.y = 0.20
	b.add_child(c)
	b.collision_layer = Yard.USE_LAYER
	b.collision_mask = 0
	b.set_meta("weldkit", part.id)
	_kit.add_child(b)
	_extra.add_child(_kit)
	_stand_kit(_kit)


## Das Set steht am Boden neben dem Teil, auf der Seite zum Lager hin.
func _stand_kit(kit: Node3D) -> void:
	for i in 2:              # erst dann kennt die Physik den Boden darunter
		await get_tree().physics_frame
	if not is_instance_valid(kit) or not is_inside_tree():
		return
	var x := part.xform
	if part.stage == Station.STEEL and site.plan.kind == Plan.STATION:       # auf dem Dach steht es mitten auf der Platte
		var up := x.basis.z if part.shape == &"sheet" else x.basis.y
		var on := x.origin + up * part.size.z * 0.5 if part.shape == &"sheet" else x * Vector3(0, 0.042, 0)
		kit.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, 0.6), on)
		kit.visible = _kit_out
		kit.reset_physics_interpolation()
		return
	var wide := (x.basis.x * part.size.x).abs() * 0.5 + (x.basis.y * part.size.y).abs() * 0.5 + (x.basis.z * part.size.z).abs() * 0.5
	var at := x.origin
	if wide.y > 0.1 or at.y < 1.0:       # steht oder liegt am Boden, sonst direkt darunter
		var axis := Vector3.RIGHT if wide.x < wide.z else Vector3.BACK
		var side := signf((World.DEPOT - at).dot(axis))
		at += axis * (side if side != 0.0 else 1.0) * (wide.dot(axis) + 0.42) + (Vector3.ONE - axis) * Vector3(0.35, 0, 0.35) * Vector3(signf(at.x + 0.01) * -1.0, 0, 1)
	kit.global_transform = Transform3D(Basis(Vector3.UP, 0.6), Panes.landing(get_world_3d(), at + Vector3(0, 0.0 if x.origin.y > 1.0 else 0.6, 0)))
	kit.visible = _kit_out
	kit.reset_physics_interpolation()


var _kit_out := true

## Hat der eigene Spieler das Set in der Hand, steht es nicht mehr da.
func show_kit(on: bool) -> void:
	_kit_out = on
	if is_instance_valid(_kit) and _kit.global_position != Vector3.ZERO:
		_kit.visible = on


## Spitze der Naht in der Welt: y an der Naht entlang, z von der Fläche weg
func weld_spot(i: int) -> Transform3D:
	var x := (global_transform * _seam_frame(i)).orthonormalized()
	return x.translated_local(Vector3(0, site.turns(part.id)[i] * site.seam_length(part.id, i), 0))


## Die offene Naht, auf die man schaut: {seam, pos, normal, along, lead, miss}. lead: so weit ist der Blick vor der Spitze der
## Naht, in Metern. seam ist -1, wenn keine nah genug ist. Nur Nähte auf der Seite des Betrachters zählen.
func aim_seam(eye: Vector3, dir: Vector3, only := -1) -> Dictionary:
	var t := site.turns(part.id)
	var best := {"seam": -1}
	var least := 0.40
	for i in part.seams.size():
		if t[i] >= 1.0 or only >= 0 and i != only:
			continue
		var s: Dictionary = part.seams[i]
		var a := to_global(s.a)
		var b := to_global(s.b)
		var n: Vector3 = (global_basis * s.n).normalized()
		var tip := a.lerp(b, t[i])
		if n.dot(eye - tip) < 0.02:
			continue
		var q := Geometry3D.get_closest_points_between_segments(a, b, eye, eye + dir * 6.0)
		var miss := q[0].distance_to(q[1])
		var along := (b - a).normalized()
		if miss < least or only >= 0:
			least = miss
			best = {"seam": i, "pos": tip, "normal": n, "along": along, "lead": (q[0] - tip).dot(along), "miss": miss, "at": t[i], "long": a.distance_to(b)}
	return best


var screw := -1          ## an dieser Schraube arbeitet der Spieler gerade oder würde es tun, setzt worker.gd


## Die Schraube, um die es hier gerade geht: die angeschaute, sonst die erste offene. -1, wenn das Teil fertig ist.
func screw_index() -> int:
	if site.step(part.id) >= part.steps.size():
		return -1
	if screw >= 0 and screw < part.screws.size() and site.turns(part.id)[screw] < 1.0:
		return screw
	return maxi(site.open_screw(part.id), 0)


## Kopf dieser oder der aktuellen Schraube in Weltkoordinaten
func screw_spot(i := -1) -> Transform3D:
	if i < 0:
		i = maxi(screw_index(), 0)
	var lift := 0.045 * (1.0 - site.turns(part.id)[i])
	return (global_transform * part.screws[i].translated_local(Vector3.UP * lift)).orthonormalized()


func _refresh_screws() -> void:
	var t := site.turns(part.id)
	for i in _screws.size():
		var f := t[i]
		_screws[i][0].visible = f > 0.001
		_screws[i][1].visible = f <= 0.001
		if f > 0.0:
			_screws[i][0].transform = part.screws[i].translated_local(Vector3.UP * 0.045 * (1.0 - f)) * Transform3D(Basis(Vector3.UP, -f * TAU * 5.0), Vector3())
