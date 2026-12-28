class_name Gear
extends Node3D
## Zeigt, was in Field steht: Kisten, Schubkarre, Lampen, Seilrutsche, Aufzüge, Robos, Drohnen und Besucher.
## Rechnet keine Spielregeln, nur Bilder, Kollision und Licht.

const BOT_SIZE := 0.55
const LIFT_SPEED := 1.5
const VISITORS := 3

var game: Node
var site: Site
var _views := {}                 ## Nummer -> {node, kind, light, fill, at}
var _bots := {}                  ## Kennung -> {robot, own}
var _drones := {}                ## Nummer -> Node3D
var _lifts: Array[AnimatableBody3D] = []
var _zip: Node3D
var _zip_ends: Array[Vector3] = []
var _marks := {}                 ## Spieler -> Node3D
var _box: Node3D                 ## Spendenbox
var _guests: Array[Dictionary] = []
var _trail: Array[MeshInstance3D] = []
var _trail_left := 0.0
var _hook_line: MeshInstance3D
var _cup: MeshInstance3D
var _dirty := true
var _night := false
var _time := 0.0

static var _m := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 4         # nach Kamera und Mitspielern
	site = game.site
	site.field.changed.connect(func() -> void: _dirty = true)
	site.bought.connect(func(_pid: int, _id: String) -> void: _dirty = true)
	site.stage_done.connect(func(_s: int) -> void: _dirty = true)
	_hook_line = _show(self, _rope_mesh(), Mats.graphite())
	_hook_line.visible = false
	_cup = _show(self, _cup_mesh(), Mats.shell())
	_cup.visible = false


## Nach dem Laden oder Beitreten
func reset() -> void:
	_dirty = true


# --- Modelle ---

static func _show(to: Node3D, mesh: Mesh, mat: Material, at := Transform3D()) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.transform = at
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	to.add_child(i)
	return i


static func _mesh(key: String, make: Callable) -> Mesh:
	if not _m.has(key):
		var k := MeshKit.new()
		make.call(k)
		_m[key] = k.mesh()
	return _m[key]


## 1 m lang entlang -z, Radius 1
static func _rope_mesh() -> Mesh:
	return _mesh("rope", func(k: MeshKit) -> void: k.tube(MeshKit.seg(Vector3(), Vector3(0, 0, -1)), 1.0, 8))


static func _cup_mesh() -> Mesh:
	return _mesh("cup", func(k: MeshKit) -> void:
		k.lathe(Vector3(), [Vector2(0.0, 0.0), Vector2(0.030, 0.0), Vector2(0.036, 0.008), Vector2(0.040, 0.095), Vector2(0.036, 0.095), Vector2(0.032, 0.080), Vector2(0.0, 0.080)], 24)
		k.tube(PackedVector3Array([Vector3(0.036, 0.075, 0), Vector3(0.062, 0.070, 0), Vector3(0.066, 0.045, 0), Vector3(0.037, 0.025, 0)]), 0.006, 8))


static func _crate() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("crate_frame", func(k: MeshKit) -> void:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				k.box(Vector3(x * 0.355, 0.23, z * 0.215), Vector3(0.045, 0.46, 0.045), Basis(), 0.006)
			k.box(Vector3(x * 0.355, 0.44, 0), Vector3(0.040, 0.040, 0.40), Basis(), 0.006)
			k.box(Vector3(x * 0.355, 0.05, 0), Vector3(0.040, 0.040, 0.40), Basis(), 0.006)
		for z: float in [-1.0, 1.0]:
			k.box(Vector3(0, 0.44, z * 0.215), Vector3(0.68, 0.040, 0.040), Basis(), 0.006)
			k.box(Vector3(0, 0.05, z * 0.215), Vector3(0.68, 0.040, 0.040), Basis(), 0.006)), Mats.graphite())
	_show(n, _mesh("crate_wood", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.06, 0), Vector3(0.68, 0.02, 0.40), Basis(), 0.003)
		for h in 3:
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0, 0.125 + h * 0.105, s * 0.212), Vector3(0.665, 0.085, 0.018), Basis(), 0.004, Vector2(h * 0.3, s))
				k.box(Vector3(s * 0.352, 0.125 + h * 0.105, 0), Vector3(0.018, 0.085, 0.385), Basis(), 0.004, Vector2(h * 0.5, s))), Mats.build(&"oak"))
	_show(n, _mesh("crate_grip", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.385, 0.34, 0), Vector3(0.022, 0.030, 0.16), Basis(), 0.006)), Mats.safety())
	return n


## Griffe zeigen nach +z zum Schiebenden
static func _barrow() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("barrow_tub", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.36, -0.08), Vector3(0.44, 0.025, 0.62), Basis(), 0.008)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.275, 0.49, -0.08), Vector3(0.022, 0.30, 0.76), Basis(Vector3.BACK, -s * 0.32), 0.006)
		k.box(Vector3(0, 0.49, -0.46), Vector3(0.58, 0.30, 0.022), Basis(Vector3.RIGHT, -0.40), 0.006)
		k.box(Vector3(0, 0.48, 0.27), Vector3(0.56, 0.27, 0.022), Basis(Vector3.RIGHT, 0.25), 0.006)), Mats.safety())
	_show(n, _mesh("barrow_frame", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 0.07, 0.19, -0.62), Vector3(s * 0.20, 0.32, -0.30), Vector3(s * 0.24, 0.36, 0.25), Vector3(s * 0.27, 0.66, 0.78)]), 0.017, 10)
			k.tube(PackedVector3Array([Vector3(s * 0.23, 0.35, 0.16), Vector3(s * 0.24, 0.02, 0.26), Vector3(s * 0.24, 0.02, 0.34)]), 0.014, 8)), Mats.graphite())
	_show(n, _mesh("barrow_rubber", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.tube(MeshKit.seg(Vector3(s * 0.265, 0.61, 0.69), Vector3(s * 0.275, 0.69, 0.83)), 0.022, 10)), Mats.rubber())
	var wheel := _show(n, _mesh("barrow_wheel", func(k: MeshKit) -> void:
		var p := PackedVector3Array()
		for i in 28:
			p.append(Vector3(0, cos(TAU * i / 28.0), sin(TAU * i / 28.0)) * 0.155)
		k.tube(p, 0.038, 10, true)
		k.tube(MeshKit.seg(Vector3(-0.075, 0, 0), Vector3(0.075, 0, 0)), 0.018, 8)
		for i in 3:
			k.box(Vector3(), Vector3(0.018, 0.29, 0.030), Basis(Vector3.RIGHT, PI * i / 3.0), 0.003)), Mats.rubber(), Transform3D(Basis(), Vector3(0, 0.193, -0.62)))
	wheel.name = "Wheel"
	return n


## Leuchtet nach -z
static func _lamp() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("lamp_legs", func(k: MeshKit) -> void:
		for i in 3:
			var a := TAU * i / 3.0 + PI * 0.5
			k.tube(MeshKit.seg(Vector3(0, 0.75, 0), Vector3(cos(a) * 0.36, 0.012, sin(a) * 0.36)), 0.014, 8)
		k.tube(MeshKit.seg(Vector3(0, 0.60, 0), Vector3(0, 1.62, 0)), 0.016, 10)
		k.box(Vector3(0, 1.62, 0), Vector3(0.50, 0.030, 0.030), Basis(), 0.005)), Mats.graphite())
	_show(n, _mesh("lamp_heads", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.15, 1.74, -0.02), Vector3(0.25, 0.18, 0.055), Basis(Vector3.RIGHT, -0.12), 0.012)), Mats.safety())
	_show(n, _mesh("lamp_glass", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * 0.15, 1.737, -0.051), Vector3(0.21, 0.14, 0.008), Basis(Vector3.RIGHT, -0.12), 0.002)), null).name = "Glass"
	return n


static func _mast() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("mast_frame", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.tube(MeshKit.seg(Vector3(s * 0.75, 0.03, -0.45), Vector3(s * 0.75, 0.03, 0.45)), 0.03, 10)
			k.tube(MeshKit.seg(Vector3(s * 0.75, 0.03, 0), Vector3(0, 1.1, 0)), 0.022, 10)
		k.tube(MeshKit.seg(Vector3(-0.75, 0.03, 0), Vector3(0.75, 0.03, 0)), 0.03, 10)
		k.tube(MeshKit.seg(Vector3(0, 0.03, 0), Vector3(0, 3.2, 0)), 0.055, 14)
		k.tube(MeshKit.seg(Vector3(0, 3.0, 0), Vector3(0, 6.0, 0)), 0.038, 14)
		k.box(Vector3(0, 6.0, 0), Vector3(1.30, 0.06, 0.06), Basis(), 0.01)), Mats.graphite())
	_show(n, _mesh("mast_heads", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.38, 0.0), Vector3(0.62, 0.46, 0.42), Basis(), 0.03)
		for i in 4:
			k.box(Vector3(-0.48 + i * 0.32, 5.86, -0.06), Vector3(0.28, 0.24, 0.09), Basis(Vector3.RIGHT, -0.55), 0.015)), Mats.safety())
	_show(n, _mesh("mast_glass", func(k: MeshKit) -> void:
		for i in 4:
			k.box(Vector3(-0.48 + i * 0.32, 5.834, -0.103), Vector3(0.24, 0.20, 0.008), Basis(Vector3.RIGHT, -0.55), 0.002)), null).name = "Glass"
	return n


static func _drone() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("drone_body", func(k: MeshKit) -> void:
		k.box(Vector3(), Vector3(0.24, 0.09, 0.30), Basis(), 0.03)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				k.tube(MeshKit.seg(Vector3(x * 0.08, 0.01, z * 0.10), Vector3(x * 0.27, 0.05, z * 0.27)), 0.014, 8)
				k.lathe(Vector3(x * 0.27, 0.03, z * 0.27), [Vector2(0.0, 0.0), Vector2(0.026, 0.0), Vector2(0.026, 0.05), Vector2(0.0, 0.055)], 16)), Mats.graphite())
	_show(n, _mesh("drone_cover", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.055, 0), Vector3(0.17, 0.035, 0.22), Basis(), 0.012)), Mats.safety())
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var r := _show(n, _mesh("drone_rotor", func(k: MeshKit) -> void:
				k.box(Vector3(), Vector3(0.30, 0.004, 0.022), Basis(), 0.001)), Mats.rubber(), Transform3D(Basis(), Vector3(x * 0.27, 0.092, z * 0.27)))
			r.add_to_group("rotor")
	var load := _show(n, _mesh("drone_load", func(k: MeshKit) -> void:
		k.box(Vector3(0, -0.23, 0), Vector3(0.26, 0.20, 0.26), Basis(), 0.012)), Mats.build(&"oak"))
	load.name = "Load"
	return n


static var _lit: StandardMaterial3D
static var _unlit: StandardMaterial3D

static func _glass(on: bool) -> StandardMaterial3D:
	if _lit == null:
		_lit = Mats.glowing(Color(1.0, 0.92, 0.76), 5.0)
		_unlit = Mats.paint(Color(0.55, 0.56, 0.54), 0.15)
	return _lit if on else _unlit


func _body(to: Node3D, at: Vector3, size: Vector3, layer: int, key := "", value: Variant = 0) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	b.collision_layer = layer
	b.collision_mask = 0
	if key:
		b.set_meta(key, value)
	to.add_child(b)
	return b


func _spot(to: Node3D, at: Vector3, tilt: float, energy: float, angle: float, reach: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = at
	l.rotation.x = tilt
	l.light_color = Color(1.0, 0.91, 0.76)
	l.light_energy = energy
	l.spot_angle = angle
	l.spot_range = reach
	l.spot_attenuation = 0.8
	l.light_specular = 0.3
	l.light_volumetric_fog_energy = 0.35
	l.shadow_enabled = true
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_shadow = 28.0
	l.visible = false
	to.add_child(l)
	return l


# --- Aufstellen ---

func _refresh() -> void:
	_dirty = false
	var f := site.field
	for id: int in _views.keys():
		if not f.things.has(id) or f.things[id].kind != _views[id].kind:
			_views[id].node.queue_free()
			_views.erase(id)
	for id: int in f.things:
		if not _views.has(id):
			_views[id] = _build(id, f.things[id])
		var v: Dictionary = _views[id]
		var q: Dictionary = f.things[id]
		if v.has("body"):
			v.body.collision_layer = (Yard.USE_LAYER | (1 if q.kind == Field.CRATE else 0)) if q.by == 0 else 0
		if v.has("fill"):
			_fill(v, q.bag, f.room(id))
	_refresh_zip()
	if f.lift_ready() and _lifts.is_empty():
		_build_lifts()
	if site.shared.has("es") and _box == null:
		_build_box()
	for pid: int in _marks.keys():
		if not f.orders.has(pid):
			_marks[pid].queue_free()
			_marks.erase(pid)
	for pid: int in f.orders:
		if pid != game.player.pid:
			continue
		if not _marks.has(pid):
			_marks[pid] = _build_mark()
		_marks[pid].position = f.orders[pid]
	while site.shared.has("ef") and _guests.size() < VISITORS and site.plan.kind == Plan.HOUSE:
		_invite(_guests.size())


func _build(id: int, q: Dictionary) -> Dictionary:
	var node: Node3D = [_crate, _barrow, _lamp, _mast][q.kind].call()
	add_child(node)
	node.global_transform = q.at
	var v := {"node": node, "kind": q.kind}
	match q.kind:
		Field.CRATE:
			v.body = _body(node, Vector3(0, 0.23, 0), Vector3(0.76, 0.46, 0.48), 1, "thing", id)
			v.fill = _heaps(node, Vector3(0.62, 0.32, 0.36), 0.08)
		Field.BARROW:
			v.body = _body(node, Vector3(0, 0.42, 0.05), Vector3(0.72, 0.60, 1.50), Yard.USE_LAYER, "thing", id)
			v.fill = _heaps(node, Vector3(0.46, 0.26, 0.60), 0.38, -0.08)
		Field.LAMP:
			v.light = _spot(node, Vector3(0, 1.74, -0.10), -0.10, 5.0, 58.0, 15.0)
		Field.MAST:
			_body(node, Vector3(0, 0.30, 0), Vector3(0.70, 0.62, 0.50), 1)
			v.light = _spot(node, Vector3(0, 5.8, -0.20), -0.42, 14.0, 52.0, 32.0)
	if v.has("light"):
		_switch(v)
	return v


## Je Material ein Haufen, der mit der Menge wächst
func _heaps(to: Node3D, size: Vector3, floor_at: float, z := 0.0) -> Array:
	var out := []
	for m in 3:
		var n := Node3D.new()
		n.position = Vector3((m - 1) * size.x / 3.0, floor_at, z)
		to.add_child(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + m
		for i in 9:
			var turn := Basis(Vector3.UP, rng.randf_range(-0.25, 0.25))
			var at := Vector3(rng.randf_range(-0.02, 0.02), size.y * (i / 3 + 0.4) / 3.0, (i % 3 - 1) * size.z / 3.1)
			var s := 1.0
			if m == 2:
				turn = Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.3, 0.3)) * turn
				s = 1.6
			elif m == 1:
				at.z = rng.randf_range(-0.01, 0.01)
				at.x += (i % 3 - 1) * 0.065
			_show(n, Flow._look[m][0], Flow._look[m][1], Transform3D(turn.scaled(Vector3.ONE * s), at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(n)
	return out


func _fill(v: Dictionary, bag: Array, room: int) -> void:
	for m in 3:
		var n: Node3D = v.fill[m]
		var show := ceili(9.0 * bag[m] / (room * 0.5))
		for i in n.get_child_count():
			n.get_child(i).visible = i < show


func _switch(v: Dictionary) -> void:
	v.light.visible = _night
	(v.node.get_node("Glass") as MeshInstance3D).material_override = _glass(_night)


# --- Seilrutsche, Aufzug, Marke, Spendenbox ---

func _refresh_zip() -> void:
	if site.field.zip == _zip_ends:
		return
	_zip_ends = site.field.zip.duplicate()
	if _zip:
		_zip.queue_free()
		_zip = null
	if _zip_ends.is_empty():
		return
	_zip = Node3D.new()
	add_child(_zip)
	for i in 2:
		_post(_zip, _zip_ends[i])
		_body(_zip, _zip_ends[i] + Vector3(0, 1.1, 0), Vector3(0.45, 2.2, 0.45), Yard.USE_LAYER, "zip", i)
	var rope := MeshKit.new()
	var a := _zip_ends[0] + Vector3(0, Player.ROPE, 0)
	var b := _zip_ends[1] + Vector3(0, Player.ROPE, 0)
	var p := PackedVector3Array()
	for i in 21:
		var k := i / 20.0
		p.append(a.lerp(b, k) - Vector3(0, 0.35 * sin(k * PI) * clampf(a.distance_to(b) / 30.0, 0.0, 1.0), 0))
	rope.tube(p, 0.014, 8)
	_show(_zip, rope.mesh(), Mats.graphite())


func _post(to: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	to.add_child(n)
	_show(n, _mesh("post", func(k: MeshKit) -> void:
		k.lathe(Vector3(), [Vector2(0.0, 0.0), Vector2(0.20, 0.0), Vector2(0.20, 0.025), Vector2(0.05, 0.05), Vector2(0.032, 0.06), Vector2(0.032, 2.27), Vector2(0.0, 2.27)], 24)), Mats.graphite())
	_show(n, _mesh("post_cap", func(k: MeshKit) -> void:
		k.lathe(Vector3(0, 2.12, 0), [Vector2(0.033, 0.0), Vector2(0.060, 0.02), Vector2(0.060, 0.14), Vector2(0.0, 0.18)], 24)
		k.lathe(Vector3(0, 0.9, 0), [Vector2(0.033, 0.0), Vector2(0.038, 0.01), Vector2(0.038, 0.24), Vector2(0.033, 0.25)], 24)), Mats.safety())
	return n


func _build_lifts() -> void:
	game.yard.open_ends()
	for i in 2:
		var s := i * 2.0 - 1.0
		var at := Vector3(s * Field.LIFT_X, 0, Field.LIFT_Z)
		var frame := Node3D.new()
		frame.position = at
		add_child(frame)
		_show(frame, _mesh("lift_frame", func(k: MeshKit) -> void:
			for x: float in [-1.0, 1.0]:
				k.box(Vector3(x * 0.60, 1.55, -0.42), Vector3(0.07, 3.10, 0.10), Basis(), 0.01)
			k.box(Vector3(0, 3.06, -0.42), Vector3(1.27, 0.08, 0.10), Basis(), 0.01)
			k.box(Vector3(0, 0.02, 0), Vector3(1.20, 0.04, 1.14), Basis(), 0.01)), Mats.graphite())
		_show(frame, _mesh("lift_panel", func(k: MeshKit) -> void:
			for h: float in [1.15, 2.75]:
				k.box(Vector3(0.60, h, -0.35), Vector3(0.13, 0.22, 0.07), Basis(), 0.015)), Mats.safety())
		_body(frame, Vector3(0, 1.6, -0.46), Vector3(1.30, 3.2, 0.12), Yard.USE_LAYER | 1, "lift", i)
		var deck := AnimatableBody3D.new()
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.10, 0.08, 0.98)
		c.shape = b
		deck.add_child(c)
		_show(deck, _mesh("lift_deck", func(k: MeshKit) -> void:
			k.box(Vector3(), Vector3(1.10, 0.06, 0.98), Basis(), 0.008)), Mats.bright())
		_show(deck, _mesh("lift_edge", func(k: MeshKit) -> void:
			for x: float in [-1.0, 1.0]:
				k.box(Vector3(x * 0.535, 0.045, 0), Vector3(0.035, 0.035, 0.98), Basis(), 0.006)), Mats.safety())
		deck.collision_layer = 1
		deck.collision_mask = 0
		deck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		add_child(deck)
		deck.position = at + Vector3(0, Field.DECK - 0.04 if site.field.lifts[i] else 0.08, 0)
		_lifts.append(deck)


func _physics_process(delta: float) -> void:
	for i in _lifts.size():
		var goal := Field.DECK - 0.04 if site.field.lifts[i] else 0.08
		if absf(_lifts[i].position.y - goal) > 0.001:
			_lifts[i].position.y = move_toward(_lifts[i].position.y, goal, LIFT_SPEED * delta)


func _build_mark() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var glow := Mats.glowing(Mats.TONES[1], 1.8)
	_show(n, _mesh("mark", func(k: MeshKit) -> void:
		k.ring(Vector3(0, 0.02, 0), 0.42, 0.018, 40)
		k.lathe(Vector3(0, 1.0, 0), [Vector2(0.0, -0.22), Vector2(0.11, 0.0), Vector2(0.0, 0.14)], 4)), glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _build_box() -> void:
	_box = Node3D.new()
	_box.position = World.DEPOT + Vector3(-1.9, 0, -3.4)
	add_child(_box)
	_show(_box, _mesh("donation", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.45, 0), Vector3(0.10, 0.90, 0.10), Basis(), 0.01)
		k.box(Vector3(0, 0.02, 0), Vector3(0.40, 0.04, 0.40), Basis(), 0.01)
		k.box(Vector3(0, 1.06, 0), Vector3(0.40, 0.34, 0.28), Basis(), 0.02)), Mats.graphite())
	_show(_box, _mesh("donation_lid", func(k: MeshKit) -> void:
		k.box(Vector3(0, 1.245, 0), Vector3(0.44, 0.04, 0.32), Basis(), 0.012)), Mats.safety())
	for side in 2:
		var l := Label3D.new()
		l.text = "Donations"
		l.font = UiKit.SIGN
		l.font_size = 64
		l.pixel_size = 0.0011
		l.outline_size = 0
		l.modulate = Color(1.0, 0.86, 0.45)
		l.transform = Transform3D(Basis(Vector3.UP, PI * side), Vector3(0, 1.07, 0.142 * (1.0 - side * 2.0)))
		_box.add_child(l)
	_body(_box, Vector3(0, 0.65, 0), Vector3(0.42, 1.3, 0.32), 1)


# --- Lichtspur ---

## Der Weg zum nächsten Teil für dieses Werkzeug
func lead(act: int, seconds: float) -> bool:
	for m in _trail:
		m.queue_free()
	_trail.clear()
	var here: Vector3 = game.player.global_position
	var best := -1
	var least := INF
	for p in site.plan.parts:
		if site.is_open(p.id) and site.act(p.id) == act and p.xform.origin.distance_to(here) < least:
			least = p.xform.origin.distance_to(here)
			best = p.id
	if best < 0:
		return false
	var part := site.plan.parts[best]
	var path := site.field.route(here, site.field.spot(part))
	path.append(part.xform.origin)
	var far := Field.length(path)
	var mat := Mats.glowing(Mats.TONES[act], 2.4)
	var n := clampi(int(far / 0.7), 2, 60)
	for i in range(1, n + 1):
		var at := Field.along(path, far * i / n)[0]
		_trail.append(_show(self, _mesh("dot", func(k: MeshKit) -> void: k.lathe(Vector3(), [Vector2(0.0, -0.045), Vector2(0.032, -0.032), Vector2(0.045, 0.0), Vector2(0.032, 0.032), Vector2(0.0, 0.045)], 12)), mat, Transform3D(Basis(), at + Vector3(0, 0.25 if i < n else 0.0, 0))))
		_trail[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_left = seconds
	return true


# --- Jedes Bild ---

func _process(delta: float) -> void:
	_time += delta
	if _dirty:
		_refresh()
	if not game.playing:
		return
	var night := World.is_night(site.clock)
	if night != _night:
		_night = night
		for v: Dictionary in _views.values():
			if v.has("light"):
				_switch(v)
	_move_things(delta)
	_move_bots(delta)
	_move_drones(delta)
	_move_guests(delta)
	_own(delta)
	for pid: int in _marks:
		_marks[pid].rotation.y = _time * 1.2
	if not _trail.is_empty():
		_trail_left -= delta
		for i in _trail.size():
			var wave := 0.55 + 0.75 * maxf(0.0, sin(_time * 5.0 - i * 0.6))
			_trail[i].scale = Vector3.ONE * maxf(0.01, wave * clampf(_trail_left, 0.0, 1.0))
		if _trail_left <= 0.0:
			for m in _trail:
				m.queue_free()
			_trail.clear()


func _move_things(delta: float) -> void:
	for id: int in _views:
		if not site.field.things.has(id):
			continue
		var q: Dictionary = site.field.things[id]
		var n: Node3D = _views[id].node
		var goal: Transform3D = q.at
		if q.by != 0:
			var holder := _holder(q.by)
			if holder == Transform3D():
				continue
			goal = holder * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 0.05, -0.86))
		var far := n.global_position.distance_to(goal.origin)
		if far < 0.001 and n.global_transform.is_equal_approx(goal):
			continue
		if q.kind == Field.BARROW:
			var wheel: Node3D = n.get_node("Wheel")
			wheel.rotation.x -= (goal.origin - n.global_position).dot(-goal.basis.z) / 0.19
			n.global_transform = goal if q.by == game.player.pid else n.global_transform.interpolate_with(goal, 1.0 - exp(-delta * 18.0))
		elif q.kind == Field.CRATE and far > 0.02 and far < 6.0:       # der Kistenaufzug fährt erst hoch, dann hinein
			var at := n.global_position
			if at.y < goal.origin.y - 0.02:
				at.y = move_toward(at.y, goal.origin.y, delta * 1.2)
			else:
				at = at.move_toward(goal.origin, delta * 1.2)
			n.global_transform = Transform3D(n.global_basis.slerp(goal.basis, 1.0 - exp(-delta * 4.0)), at)
		else:
			n.global_transform = goal


## Wo ein Spieler steht, mit Blickrichtung
func _holder(pid: int) -> Transform3D:
	var p: Player = game.player
	if pid == p.pid:
		return Transform3D(Basis(Vector3.UP, p.yaw), p.get_global_transform_interpolated().origin)
	return game.net.mates[pid].robot.global_transform.orthonormalized() if game.net.mates.has(pid) else Transform3D()


func _own(delta: float) -> void:
	var p: Player = game.player
	p.pushing = site.field.pushing(p.pid) >= 0
	_hook_line.visible = p.hook != Vector3.INF
	if _hook_line.visible:
		var from := p.cam.global_transform * Vector3(0.25, -0.30, -0.4)
		var to := p.hook - from
		_hook_line.global_transform = Transform3D(Basis.looking_at(to, Vector3.UP if absf(to.normalized().y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(0.010, 0.010, to.length())), from)
	_cup.visible = p.sip > 0.0
	if _cup.visible:
		var k := 1.0 - p.sip / Player.SIP
		var up := smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.8, 1.0, k))
		_cup.global_transform = p.cam.global_transform * Transform3D(Basis(Vector3.RIGHT, 1.1 * smoothstep(0.3, 0.5, k) * up), Vector3(0.06, -0.42 + 0.27 * up, -0.34))


# --- Robos ---

func _move_bots(delta: float) -> void:
	var f := site.field
	for key: String in _bots.keys():
		if not f.bots.has(key):
			_bots[key].robot.queue_free()
			_bots.erase(key)
	for key: String in f.bots:
		var b: Dictionary = f.bots[key]
		if not site.players.has(b.own):
			continue
		if not _bots.has(key):
			var color: int = game.net.people[b.own].color if game.net.people.has(b.own) else 0
			var robot := Robot.new(Robot.COLORS[color])
			robot.scale = Vector3.ONE * BOT_SIZE
			add_child(robot)
			robot.global_position = b.path[0]
			_bots[key] = {"robot": robot, "worn": "", "yaw": 0.0, "beat": 0.0}
		_move_bot(b, _bots[key], delta)


func _move_bot(b: Dictionary, v: Dictionary, delta: float) -> void:
	var r: Robot = v.robot
	var worn := "%d%s%s" % [site.tier(b.own, b.act), site.has(b.own, "rk"), site.has(b.own, "rh")]
	if worn != v.worn:
		v.worn = worn
		var on := {}
		for u in Robot.VISIBLE:
			on[u] = u in ["rk", "rh"] and site.has(b.own, u)
		on.v0 = true
		var tiers := [0, 0, 0]
		tiers[b.act] = site.tier(b.own, b.act)
		r.equip(on, tiers)
		for i in 3:                    # jeder Robo hat nur sein eigenes Werkzeug
			if i != b.act and r._belt[i]:
				r._belt[i].queue_free()
				r._belt[i] = null
	var walking: bool = b.state in [Field.FETCH, Field.GO]
	var now: Array[Vector3] = Field.along(b.path, b.t * Field.BOT_SPEED) if walking else ([b.path[-1], Vector3.ZERO] as Array[Vector3])
	var at := now[0]
	var dir := now[1]
	if walking and dir != Vector3.ZERO:
		at.y += _hop(b.path, b.t * Field.BOT_SPEED)
	var before := r.global_position
	r.global_position = at if before.distance_to(at) > 3.0 else before.lerp(at, 1.0 - exp(-delta * 14.0))
	var moved := (r.global_position - before) / maxf(delta, 0.001)
	var working: bool = b.state == Field.WORK and b.part >= 0 and b.part < game.views.size()
	r.spot = []
	r.action = -1
	var look := dir
	if working:
		var view: PartView = game.views[b.part]
		var eye := r.global_position + Vector3(0, 0.9, 0)
		var act := site.act(b.part)
		if act == b.act:
			r.action = act
			if act == Plan.SAW:
				var c := view.cut_spot(eye)
				r.spot = [c.pos, c.normal, c.along]
				r.through = c.through
			elif act == Plan.SCREW:
				var s := view.screw_spot()
				r.spot = [s.origin, s.basis.y, s.basis.x]
			else:
				var part := view.part
				var to := part.xform.affine_inverse() * eye
				var half := part.size * 0.5
				var hit := to.clamp(-half, half)
				var n := Vector3()
				var axis := ((to - hit).abs() / maxf((to - hit).length(), 0.001)).max_axis_index()
				n[axis] = signf(to[axis])
				hit[axis] = half[axis] * n[axis]
				var x := part.xform * hit
				var normal := (part.xform.basis * n).normalized()
				r.spot = [x, normal, Worker._up_basis(normal).x]
				v.beat += delta
				if v.beat > Worker.BEAT * 1.4:
					v.beat = 0.0
					r.swing = 0.0
			look = r.spot[0] - r.global_position
	if Vector2(look.x, look.z).length() > 0.05:
		v.yaw = lerp_angle(v.yaw, atan2(-look.x, -look.z), 1.0 - exp(-delta * 9.0))
	r.rotation.y = v.yaw
	r.swing += delta
	r.tool = b.act
	r.tier = site.tier(b.own, b.act)
	r.pitch = clampf(atan2(look.y - 0.9, Vector2(look.x, look.z).length()), -1.1, 0.8) if working else 0.0
	r.velocity = Basis(Vector3.UP, -v.yaw) * Vector3(moved.x, 0, moved.z) / BOT_SIZE
	var high: bool = working and Field.height(site.plan.parts[b.part]) > 0
	r.grounded = not high and absf(moved.y) < 1.2
	r.set("hover", working and Field.height(site.plan.parts[b.part]) == 2)
	r.climbing = high and Field.height(site.plan.parts[b.part]) == 1
	r.animate(delta)


## Höhenunterschiede überspringt ein Robo in einem Bogen
func _hop(path: PackedVector3Array, far: float) -> float:
	for i in range(1, path.size()):
		var d := path[i - 1].distance_to(path[i])
		if far <= d:
			return sin(far / d * PI) * 0.35 if absf(path[i].y - path[i - 1].y) > 0.15 else 0.0
		far -= d
	return 0.0


# --- Drohnen ---

func _move_drones(delta: float) -> void:
	var f := site.field
	for id: int in _drones.keys():
		if not f.drones.has(id):
			_drones[id].queue_free()
			_drones.erase(id)
	for id: int in f.drones:
		var d: Dictionary = f.drones[id]
		if not _drones.has(id):
			_drones[id] = _drone()
			add_child(_drones[id])
		var n: Node3D = _drones[id]
		var goal := World.DEPOT
		if d.thing >= 0:
			goal = f.things[d.thing].at.origin + Vector3(0, 1.1, 0) if f.things.has(d.thing) else goal
		else:
			var h := _holder(d.to)
			goal = h * Vector3(0, 2.15, -0.9) if h != Transform3D() else goal
		var k: float = d.t / Field.DRONE_OUT
		var home := World.DEPOT + Vector3(2.4, 1.0, -0.8)
		var u := smoothstep(0.0, 1.0, clampf(k * 1.12, 0.0, 1.0) if k < 1.0 else clampf(2.0 - k, 0.0, 1.0))
		var at := home.lerp(goal, u) + Vector3(0, 5.5 * sin(u * PI) * minf(1.0, home.distance_to(goal) / 12.0) + sin(_time * 2.6 + id) * 0.04, 0)
		var v := at - n.global_position
		n.global_position = at
		if Vector2(v.x, v.z).length() > 0.01:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), 1.0 - exp(-delta * 5.0))
		n.rotation.x = lerpf(n.rotation.x, -0.22 if Vector2(v.x, v.z).length() > delta * 2.0 else 0.0, 1.0 - exp(-delta * 4.0))
		(n.get_node("Load") as Node3D).visible = k < 1.0
		for c in n.get_children():
			if c.is_in_group("rotor"):
				c.rotation.y += delta * 60.0


# --- Besucher ---

func _invite(nr: int) -> void:
	var r := Robot.new(Robot.COLORS[[4, 5, 7][nr % 3]])
	r.scale = Vector3.ONE * [0.95, 0.88, 0.78][nr % 3]
	add_child(r)
	r.global_position = Vector3(3.0 + nr, 0, 30.0)
	_guests.append({"robot": r, "goal": 0, "path": PackedVector3Array(), "far": 0.0, "rest": nr * 4.0, "yaw": 0.0})
	var on := {}
	for u in Robot.VISIBLE:
		on[u] = false
	r.equip(on, [0, 0, 0])


## Sie schlendern ums Haus, bleiben stehen und schauen. In fertigen Räumen gehen sie auch hinein.
func _move_guests(delta: float) -> void:
	for g: Dictionary in _guests:
		var r: Robot = g.robot
		var before := r.global_position
		var look := Vector3(0, 1.8, 0) - before
		if g.rest > 0.0:
			g.rest -= delta
			if g.rest <= 0.0:
				var spots := [Vector3(-4.9, 0, 6.2), Vector3(4.9, 0, 6.2), Vector3(5.0, 0, -5.2), Vector3(-5.0, 0, -5.2), Vector3(1.5, 0, 18.0), Vector3(-0.6, 0, 19.0)]
				if site.stage >= 3:
					spots.append_array([Vector3(0.0, Plan.FLOOR, 0.8), Vector3(-1.2, Plan.FLOOR, -1.6)])
				g.path = site.field.route(before, spots[randi() % spots.size()] + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
				g.far = 0.0
		else:
			g.far += delta * 1.25
			var now := Field.along(g.path, g.far)
			r.global_position = now[0]
			look = now[1]
			if now[1] == Vector3.ZERO:
				g.rest = randf_range(5.0, 12.0)
		var v := (r.global_position - before) / maxf(delta, 0.001)
		if Vector2(look.x, look.z).length() > 0.05:
			g.yaw = lerp_angle(g.yaw, atan2(-look.x, -look.z), 1.0 - exp(-delta * 4.0))
		r.rotation.y = g.yaw
		r.velocity = Basis(Vector3.UP, -g.yaw) * Vector3(v.x, 0, v.z)
		r.pitch = 0.18 if g.rest > 0.0 else 0.0
		r.animate(delta)
		if r._tool:                    # Besucher arbeiten nicht
			r._tool.visible = false
		for t in r._belt:
			if t:
				t.visible = false
