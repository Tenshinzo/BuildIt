class_name Gear
extends Node3D
## Zeigt, was in Field steht: Kisten, Lampen, Seilrutsche, Aufzüge, Robos, Drohnen und Besucher.
## Rechnet keine Spielregeln, nur Bilder, Kollision und Licht.

const BOT_SIZE := 0.55
const LIFT_SPEED := 1.5
const LIFT_MORE := 0.36           ## so viel tiefer als das Modell ist die Platte, nach hinten vom Gerüst weg
const VISITORS := 3
const CAR_LAYER := 64            ## nur Spieler stoßen an die Draisine. Abgestelltes landet nie darauf, es bliebe sonst in der Luft stehen

var game: Node
var site: Site
var _views := {}                 ## Nummer -> {node, kind, light, fill, at}
var _bots := {}                  ## Kennung -> {robot, own}
var _drones := {}                ## Nummer -> Node3D
var _lifts: Array[AnimatableBody3D] = []
var _frames: Array[Node3D] = []
var _zip: Node3D
var _zip_ends: Array[Vector3] = []
var _marks := {}                 ## Spieler -> Node3D
var _box: Node3D                 ## Spendenbox
var _guests: Array[Dictionary] = []
var _trail: Array[MeshInstance3D] = []
var _trail_left := 0.0
var _dirty := true
var _night := false
var _shine := 0.0                ## Lampen gehen in einer Sekunde an und aus
var _time := 0.0

static var _m := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 11        # nach allen Figuren, sonst hängt eine getragene Kiste ein Bild hinterher
	site = game.site
	site.field.changed.connect(func() -> void: _dirty = true)
	site.bought.connect(func(_pid: int, _id: String) -> void: _dirty = true)
	site.stage_done.connect(func(_s: int) -> void: _dirty = true)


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


static func _crate() -> Node3D:
	var n := Node3D.new()
	Blend.put(Blend.SITE, "Materialkiste", n)
	return n


## Leuchtet nach -z
static func _lamp() -> Node3D:
	var n := Node3D.new()
	Blend.put(Blend.SITE, "Baustrahler", n)
	Blend.put(Blend.SITE, "Baustrahler_Glas", n).name = "Glass"
	return n


static func _mast() -> Node3D:
	var n := Node3D.new()
	Blend.put(Blend.SITE, "Flutlichtmast", n)
	Blend.put(Blend.SITE, "Flutlichtmast_Glas", n).name = "Glass"
	return n


const HANDLE := 1.28              ## so weit hinter der Mitte des Stahlwagens ist sein Griff

## Stahlwagen: links liegen die Träger, rechts stehen die Platten. Der Griff ist bei +z, geschoben wird nach -z.
static func _cart() -> Node3D:
	var n := Node3D.new()
	_show(n, _mesh("cart_frame", func(k: MeshKit) -> void:
		for x: float in [-0.46, 0.46]:
			k.box(Vector3(x, 0.30, 0), Vector3(0.06, 0.08, 2.0), Basis(), 0.01)
		for z: float in [-0.97, -0.32, 0.32, 0.97]:
			k.box(Vector3(0, 0.30, z), Vector3(0.90, 0.07, 0.06), Basis(), 0.01)
		for z: float in [-0.60, 0.60]:                 # Bügel in der Mitte, daran lehnen die Platten
			k.tube(PackedVector3Array([Vector3(-0.06, 0.32, z), Vector3(-0.06, 1.25, z)]), 0.022, 10)
			k.tube(PackedVector3Array([Vector3(-0.48, 0.32, z), Vector3(-0.48, 0.90, z)]), 0.022, 10)
		k.tube(PackedVector3Array([Vector3(-0.06, 1.25, -0.62), Vector3(-0.06, 1.25, 0.62)]), 0.022, 10)
		for x: float in [-0.40, 0.40]:
			k.tube(PackedVector3Array([Vector3(x, 0.32, 0.94), Vector3(x, 0.80, 1.04), Vector3(x, 0.94, HANDLE)]), 0.020, 10)), Mats.safety())
	_show(n, _mesh("cart_dark", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.352, 0), Vector3(0.94, 0.024, 2.0), Basis(), 0.006)
		k.tube(PackedVector3Array([Vector3(-0.46, 0.94, HANDLE), Vector3(0.46, 0.94, HANDLE)]), 0.024, 12)), Mats.graphite())
	for i in 4:
		var w := _show(n, _mesh("cart_wheel", func(k: MeshKit) -> void: k.lathe(Vector3.ZERO, [Vector2(0.0, -0.035), Vector2(0.11, -0.035), Vector2(0.13, -0.022), Vector2(0.13, 0.022), Vector2(0.11, 0.035), Vector2(0.0, 0.035)], 28)), Mats.dark(), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.40 if i % 2 else 0.40, 0.13, -0.72 if i < 2 else 0.72)))
		w.add_to_group("wheel")
	return n


static func _drone() -> Node3D:
	var n := Node3D.new()
	Blend.put(Blend.SITE, "Drohne", n)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.27, 0.27]:
			Blend.put(Blend.SITE, "Drohnenrotor", n, Transform3D(Basis(), Vector3(x, 0.092, z))).add_to_group("rotor")
	Blend.put(Blend.SITE, "Drohnenladung", n).name = "Load"
	return n


static var _lit: StandardMaterial3D
static var _unlit: StandardMaterial3D

static func _glass(on: bool) -> StandardMaterial3D:
	if _lit == null:
		_lit = Mats.glowing(Color(1.0, 0.92, 0.76), 1.6)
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
	l.spot_attenuation = 0.6
	l.spot_angle_attenuation = 0.6
	l.light_specular = 0.3
	l.light_volumetric_fog_energy = 0.35
	l.shadow_enabled = true
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_shadow = 28.0
	l.visible = false
	l.set_meta("full", energy)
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
	f.riding = _ridden
	if not _car.is_empty() and not f.has_car():
		_wave_off()
	for id: int in f.things:
		if f.things[id].kind == Field.CAR:
			if _car.is_empty():
				_build_car(id)
			_fill(_car, f.things[id].bag, f.room(id))
			continue
		if not _views.has(id):
			_views[id] = _build(id, f.things[id])
		var v: Dictionary = _views[id]
		var q: Dictionary = f.things[id]
		if v.has("body"):
			v.body.collision_layer = (Yard.USE_LAYER | (1 if q.kind == Field.CRATE else 0)) if q.by == 0 else 0
		if v.has("load"):
			_stack(v, q)
		if v.has("fill"):
			_fill(v, q.bag, f.room(id))
	if not f.crane.is_empty() and _crane.is_empty() or site.shared.has("wk") and _crane.is_empty():
		_build_crane()
	_refresh_zip()
	if f.lift_ready() and _lifts.is_empty():
		_build_lifts()
	elif not f.lift_ready() and not _lifts.is_empty():
		_sink_lifts()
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
	while site.shared.has("ef") and _guests.size() < VISITORS and site.plan.kind != Plan.BIRDHOUSE:
		_invite(_guests.size())


func _build(id: int, q: Dictionary) -> Dictionary:
	var node: Node3D = {Field.CRATE: _crate, Field.LAMP: _lamp, Field.MAST: _mast, Field.CART: _cart}[q.kind].call()
	add_child(node)
	node.global_transform = q.at
	var v := {"node": node, "kind": q.kind}
	match q.kind:
		Field.CRATE:
			v.body = _body(node, Vector3(0, 0.23, 0), Vector3(0.76, 0.46, 0.48), 1, "thing", id)
			v.fill = _heaps(node, Vector3(0.62, 0.32, 0.36), 0.08)
		Field.CART:
			v.load = []
			for kind: int in [Site.BEAM, Site.PLATE]:
				var row := []
				for i in Field.CART_ROOM:
					var at := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.36 + 0.17 * (i % 2), 0.365 + 0.165 * (i / 2), -0.14))
					if kind == Site.PLATE:
						at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.02 + 0.07 * i, 0.365, 0))
					row.append(_show(node, Panes.mesh(kind), Panes.material(kind), at))
				v.load.append(row)
			v.parts = [_body(node, Vector3(-0.27, 0.60, 0), Vector3(0.44, 0.62, 2.1), 1, "cart", id), _body(node, Vector3(0.21, 0.95, 0), Vector3(0.50, 1.32, 1.4), 1, "cart", id), _body(node, Vector3(0, 0.30, 0), Vector3(1.0, 0.20, 2.0), 1, "cart", id)]
			for i in 3:
				v.parts[i].set_meta("kind", [Site.BEAM, Site.PLATE, Site.BEAM][i])
			v.sound = MoveSound.new()
			node.add_child(v.sound)
			v.sound.setup(game.sounds, "cart_loop")
		Field.LAMP:
			v.light = _spot(node, Vector3(0, 1.74, -0.10), -0.10, 0.8, 58.0, 18.0)
		Field.MAST:
			_body(node, Vector3(0, 0.30, 0), Vector3(0.70, 0.62, 0.50), 1)
			v.light = _spot(node, Vector3(0, 5.8, -0.20), -0.50, 1.9, 58.0, 36.0)
	if v.has("light"):
		_switch(v)
	return v


func _stack(v: Dictionary, q: Dictionary) -> void:
	for k in 2:
		for i in Field.CART_ROOM:
			v.load[k][i].visible = i < q.bag[k]
	for b: StaticBody3D in v.parts:
		b.collision_layer = (Yard.USE_LAYER | 1) if q.by == 0 else 0


## Je Material ein Haufen, der mit der Menge wächst
func _heaps(to: Node3D, size: Vector3, floor_at: float) -> Array:
	var out := []
	for m in 3:
		var n := Node3D.new()
		n.position = Vector3((m - 1) * size.x / 3.0, floor_at, 0.0)
		to.add_child(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + m
		for i in 9:
			var turn := Basis(Vector3.UP, rng.randf_range(-0.25, 0.25))
			var at := Vector3(rng.randf_range(-0.02, 0.02), size.y * (i / 3 + 0.4) / 3.0, (i % 3 - 1) * size.z / 3.1)
			var s := 1.4
			if m == 2:
				turn = Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.3, 0.3)) * turn
				s = 2.2
			elif m == 1:
				at.z = rng.randf_range(-0.01, 0.01)
				at.x += (i % 3 - 1) * 0.065
			_show(n, Flow._look[m][0], Flow._look[m][1], Transform3D(turn.scaled(Vector3.ONE * s), at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(n)
	return out


func _fill(v: Dictionary, bag: Array, room: int) -> void:
	for m in 3:
		var n: Node3D = v.fill[m]
		var show := ceili(9.0 * bag[m] / (room * 0.3))
		for i in n.get_child_count():
			n.get_child(i).visible = i < show


func _switch(v: Dictionary) -> void:
	v.light.visible = _shine > 0.0
	v.light.light_energy = v.light.get_meta("full") * _shine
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
		p.append(a.lerp(b, k) - Vector3(0, Player.sag(a.distance_to(b)) * sin(k * PI), 0))
	rope.tube(p, 0.014, 8)
	_show(_zip, rope.mesh(), Mats.graphite())


func _post(to: Node3D, at: Vector3) -> void:
	Blend.put(Blend.SITE, "Seilpfosten", to, Transform3D(Basis(), at))


func _build_lifts() -> void:
	game.yard.open_ends()
	if site.plan.kind == Plan.STATION:         # einer, der zu allen Ebenen fährt, deshalb vier Rahmen übereinander
		var x := Station.TO * Transform3D(Basis(Vector3.UP, -PI * 0.5), Station.LIFT)
		for i in 4:
			_lift_frame(x.translated_local(Vector3(0, i * 3.2, 0)), i + 1, i > 0, i < 3)
		_lift_deck(x, 1)
		return
	for i in 2:
		var x := Transform3D(Basis(), Vector3((i * 2.0 - 1.0) * Field.LIFT_X, 0, Field.LIFT_Z))
		_lift_frame(x, i)
		_lift_deck(x, i)


## Übereinander gestellt fehlt den oberen Rahmen die Bodenplatte und den unteren der Motor, sonst fährt die Plattform mitten hindurch.
func _lift_frame(x: Transform3D, value: int, no_foot := false, no_motor := false) -> void:
	var frame := Node3D.new()
	_frames.append(frame)
	frame.transform = x
	add_child(frame)
	var model := Blend.put(Blend.SITE, "Aufzug_Rahmen", frame, Transform3D(Basis(), Vector3(0, 0, -LIFT_MORE)))
	if no_foot or no_motor:
		model.mesh = Blend.without(model.mesh, func(a: Vector3, b: Vector3, c: Vector3) -> bool:
			var foot := maxf(a.y, maxf(b.y, c.y)) < 0.045
			var motor := minf(a.y, minf(b.y, c.y)) > 2.79 and maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) < 0.16
			return no_foot and foot or no_motor and motor)
	# Gitter zwischen den Pfosten, genau da, wo man auch anstößt
	_show(frame, _mesh("lift_grid", func(k: MeshKit) -> void:
		for i in 12:
			var at := -0.55 + i * 0.1
			k.tube(MeshKit.seg(Vector3(at, 0.05, 0), Vector3(at, 3.19, 0)), 0.0045, 6)
		for i in 32:
			var y := 0.07 + i * 0.1
			k.tube(MeshKit.seg(Vector3(-0.59, y, 0.007), Vector3(0.59, y, 0.007)), 0.0045, 6)), Mats.bright(), Transform3D(Basis(), Vector3(0, 0, -0.42 - LIFT_MORE)))
	_body(frame, Vector3(0, 1.6, -0.43 - LIFT_MORE), Vector3(1.26, 3.2, 0.08), Yard.USE_LAYER | 1, "lift", value)


## Auf welcher Platte diese Füße stehen, als Wert für call_lift, sonst -1. Dort fährt man, ohne etwas anvisieren zu müssen.
func lift_under(feet: Vector3) -> int:
	for i in _lifts.size():
		var at := _lifts[i].global_transform.affine_inverse() * feet
		if absf(at.x) < 0.62 and at.z > -0.55 - LIFT_MORE and at.z < 0.55 and at.y > -0.1 and at.y < 1.3:
			return 1 + int(site.field.lifts[1]) if site.plan.kind == Plan.STATION else i
	return -1


func _lift_deck(x: Transform3D, i: int) -> void:
	var deck := AnimatableBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.10, 0.08, 0.98 + LIFT_MORE)
	c.shape = b
	c.position.z = -LIFT_MORE * 0.5
	deck.add_child(c)
	Blend.put(Blend.SITE, "Aufzug_Plattform", deck, Transform3D(Basis().scaled(Vector3(1, 1, 1.0 + LIFT_MORE / 0.98)), Vector3(0, 0, -LIFT_MORE * 0.5)))
	deck.collision_layer = 1
	deck.collision_mask = 0
	deck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	deck.sync_to_physics = false     # sonst springt die Platte beim Aufstellen zurück
	deck.transform = x.translated_local(Vector3(0, _lift_goal(i), 0))
	add_child(deck)
	_lifts.append(deck)


## Höhe, auf der diese Platte stehen soll
func _lift_goal(i: int) -> float:
	if site.plan.kind == Plan.STATION:
		var level := int(site.field.lifts[1])
		return 0.08 if level == 0 else Station.DECKS[level - 1] - 0.04
	return Field.DECK - 0.04 if site.field.lifts[i] else 0.08


## Mit dem Gerüst verschwinden auch die Aufzüge. Wer noch daraufsteht, fährt mit nach unten.
func _sink_lifts() -> void:
	var tall := site.plan.kind == Plan.STATION
	for n: Node3D in _frames + _lifts:
		var t := n.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		t.tween_property(n, "position:y", n.position.y - (13.0 if tall else 3.3) if n in _frames else -0.1, Yard.TALL_SINK if tall else Yard.SINK)
		t.tween_callback(n.queue_free)
	_frames.clear()
	_lifts.clear()


# --- Draisine ---

var _car := {}                   ## {deck, lever, wheels, fill, sound, x}, x: Weg ab dem Anfang des Gleises, track: das Gleis

func _build_car(id: int) -> void:
	var deck := AnimatableBody3D.new()
	deck.collision_layer = CAR_LAYER
	deck.collision_mask = 0
	deck.sync_to_physics = false
	deck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3.4, 0.30, 2.7)
	c.shape = b
	c.position.y = Station.CAR_DECK - 0.15
	deck.add_child(c)
	_show(deck, _mesh("car_wood", func(k: MeshKit) -> void:
		for i in 9:
			k.box(Vector3(-1.51 + i * 0.3775, Station.CAR_DECK - 0.03, 0), Vector3(0.366, 0.06, 2.7), Basis(), 0.006, Vector2(i * 0.4, i * 0.9))
		for z: float in [-0.62, 0.62]:
			k.box(Vector3(0, Station.CAR_DECK - 0.15, z), Vector3(3.2, 0.18, 0.14), Basis(), 0.01)
		for x: float in [0.75, 1.55]:              # Ladekasten
			k.box(Vector3(x, Station.CAR_DECK + 0.19, 0), Vector3(0.04, 0.38, 1.5), Basis(), 0.006)
		for z: float in [-0.75, 0.75]:
			k.box(Vector3(1.15, Station.CAR_DECK + 0.19, z), Vector3(0.84, 0.38, 0.04), Basis(), 0.006)), Mats.build(&"offcut"))
	_show(deck, _mesh("car_steel", func(k: MeshKit) -> void:
		for x: float in [-1.05, 1.05]:
			k.tube(PackedVector3Array([Vector3(x, 0.70, -0.78), Vector3(x, 0.70, 0.78)]), 0.035, 10)
			for z: float in [-0.62, 0.62]:
				k.box(Vector3(x, 0.70, z), Vector3(0.20, 0.16, 0.16), Basis(), 0.01)
		for z: float in [-0.16, 0.16]:             # Bock für den Pumphebel
			k.box(Vector3(-0.45, Station.CAR_DECK + 0.42, z), Vector3(0.10, 0.84, 0.05), Basis(), 0.008)
		k.box(Vector3(-0.45, Station.CAR_DECK + 0.02, 0), Vector3(0.50, 0.04, 0.50), Basis(), 0.006)), Mats.graphite())
	var wheels := []
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.74, 0.74]:
			wheels.append(_show(deck, _mesh("car_wheel", func(k: MeshKit) -> void:
				k.lathe(Vector3.ZERO, [Vector2(0.0, -0.05), Vector2(0.155, -0.05), Vector2(0.17, -0.04), Vector2(0.17, 0.03), Vector2(0.0, 0.03)], 28)
				for i in 5:
					k.box(Basis(Vector3.UP, TAU * i / 5.0) * Vector3(0.09, 0.035, 0), Vector3(0.11, 0.02, 0.035), Basis(Vector3.UP, TAU * i / 5.0), 0.004)), Mats.dark(), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * signf(z)), Vector3(x, 0.70, z))))
	var lever := Node3D.new()
	lever.position = Vector3(-0.45, Station.CAR_DECK + 0.80, 0)
	deck.add_child(lever)
	_show(lever, _mesh("car_lever", func(k: MeshKit) -> void:
		k.tube(PackedVector3Array([Vector3(-0.80, 0.04, 0), Vector3(0, 0.0, 0), Vector3(0.80, 0.04, 0)]), 0.032, 10)
		for x: float in [-0.80, 0.80]:
			k.tube(PackedVector3Array([Vector3(x, 0.04, -0.42), Vector3(x, 0.04, 0.42)]), 0.024, 10)), Mats.safety())
	_body(deck, Vector3(-0.45, Station.CAR_DECK + 0.45, 0), Vector3(1.7, 0.95, 0.9), Yard.USE_LAYER, "lift", 0)
	_body(deck, Vector3(1.15, Station.CAR_DECK + 0.20, 0), Vector3(0.84, 0.42, 1.54), Yard.USE_LAYER | CAR_LAYER, "thing", id)
	_car = {"deck": deck, "lever": lever, "wheels": wheels, "x": 1.0 if site.field.lifts[0] else 0.0, "track": site.field.car_track()}
	var box := Node3D.new()
	box.position = Vector3(1.15, Station.CAR_DECK, 0)
	box.rotation.y = PI * 0.5
	deck.add_child(box)
	_car.fill = _heaps(box, Vector3(1.40, 0.40, 0.70), 0.02)
	_car.sound = MoveSound.new()
	deck.add_child(_car.sound)
	_car.sound.setup(game.sounds, "cart_loop")
	deck.position = Station.car_at(false, _car.track).lerp(Station.car_at(true, _car.track), _car.x)
	add_child(deck)


func _ridden() -> bool:
	return on_car(game.player.global_position) or game.net.mates.keys().any(func(pid: int) -> bool: return on_car(game.net.mates[pid].global_position))


## Steht jemand auf der Draisine?
func on_car(at: Vector3) -> bool:
	if _car.is_empty():
		return false
	var q: Vector3 = at - (_car.deck as Node3D).position
	return absf(q.x) < 2.0 and absf(q.z) < 1.2 and q.y > 0.5 and q.y < 3.5


## Der Bahnsteig ist fertig: Sie rollt leer in die Ferne und verschwindet dort.
func _wave_off() -> void:
	var deck: Node3D = _car.deck
	if not Station.platform_done(site, Station.SERVED[_car.track]):          # anderer Spielstand
		deck.queue_free()
		_car = {}
		return
	deck.collision_layer = 0
	for b in deck.find_children("*", "StaticBody3D", true, false):
		b.collision_layer = 0
	for n: Node3D in _car.fill:
		n.visible = false
	var t := create_tween()
	t.tween_property(deck, "position", Station.car_at(true, _car.track) + Station.TO.basis * Vector3(90, 0, 0), 14.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(deck.queue_free)
	game.hud.toast("Platform %d is finished. The handcar rolls off and leaves the track to the trains" % (Station.SERVED[_car.track] + 1))
	_car = {}


## Fährt mit sanftem Anfahren und Bremsen zum anderen Ende. Bei jedem Mitspieler rechnet das eigene Bild, das Ziel kommt vom Host.
func _roll(delta: float) -> void:
	var from := Station.car_at(false, _car.track)
	var to := Station.car_at(true, _car.track)
	var far := from.distance_to(to)
	var at: float = _car.x * float(_car.get("far", far))          # das Gleis kann inzwischen länger sein
	_car.far = far
	var goal := far if site.field.lifts[0] else 0.0
	var speed: float = _car.get("speed", 0.0)
	var left := goal - at
	var most := minf(Station.CAR_SPEED, sqrt(2.0 * 5.0 * absf(left))) * signf(left)
	speed = move_toward(speed, most, 5.0 * delta) if absf(left) > 0.02 else 0.0
	if absf(left) <= 0.02:
		at = goal
	at = clampf(at + speed * delta, 0.0, far)
	_car.speed = speed
	_car.x = at / far
	(_car.deck as Node3D).position = from.lerp(to, _car.x)
	_car.sound.move(absf(speed) / Station.CAR_SPEED)
	for w: Node3D in _car.wheels:
		w.global_rotate(Vector3.BACK, speed * delta / 0.17 * (1.0 if to.x < from.x else -1.0))
	(_car.lever as Node3D).rotation.z = 0.28 * sin(at * 1.4)


func _physics_process(delta: float) -> void:
	if not _car.is_empty():
		_roll(delta)
	for i in _lifts.size():
		var goal := _lift_goal(1 if site.plan.kind == Plan.STATION else i)
		if absf(_lifts[i].position.y - goal) > 0.001:
			_lifts[i].position.y = move_toward(_lifts[i].position.y, goal, LIFT_SPEED * delta)
	game.player.on_lift = lift_under(game.player.global_position)


func _build_mark() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	Blend.put(Blend.SITE, "Auftragsmarke", n)
	return n


func _build_box() -> void:
	_box = Node3D.new()
	_box.position = World.DEPOT + Vector3(-1.9, 0, -3.4)
	add_child(_box)
	Blend.put(Blend.SITE, "Spendenbox", _box)
	for side in 2:
		var l := Label3D.new()
		l.text = "Donations"
		l.font = UiKit.SIGN
		l.font_size = 64
		l.pixel_size = 0.0011
		l.outline_size = 0
		l.modulate = Color(1.0, 0.86, 0.45)
		l.transform = Transform3D(Basis(Vector3.UP, PI * side), Vector3(0, 1.07, 0.1435 * (1.0 - side * 2.0)))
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
	var far := Field.length(path, false)
	var mat := Mats.glowing(Mats.TONES[act], 2.4)
	var n := clampi(int(far / 0.7), 2, 60)
	for i in range(1, n + 1):
		var at := Field.along(path, far * i / n, false)[0]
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
	if night != _night or _shine != float(night):
		if night != _night:
			get_tree().call_group("night", "set_visible", night)
		_night = night
		_shine = move_toward(_shine, float(night), delta)
		for v: Dictionary in _views.values():
			if v.has("light"):
				_switch(v)
	_move_things(delta)
	_move_bots(delta)
	_move_drones(delta)
	_move_guests(delta)
	_own()
	_move_crane(delta)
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
			goal = holder * Transform3D(Basis(), Robot.HAUL if q.kind == Field.CRATE else Vector3(0, 0, -0.42 - HANDLE))
		var far := n.global_position.distance_to(goal.origin)
		if q.kind == Field.CART:
			_views[id].sound.move(far / maxf(delta, 0.001) / 2.5 if q.by != 0 and far < 1.0 else 0.0)
			for w in n.get_children():
				if w.is_in_group("wheel"):
					w.rotate_object_local(Vector3.UP, (goal.origin - n.global_position).dot(goal.basis.z) / 0.13)
		if q.by == 0 and n.global_transform.is_equal_approx(goal):
			continue
		if q.kind == Field.CRATE and q.by == 0 and far > 0.02 and far < 6.0:       # der Kistenaufzug fährt erst hoch, dann hinein
			var at := n.global_position
			if at.y < goal.origin.y - 0.02:
				at.y = move_toward(at.y, goal.origin.y, delta * 1.2)
			else:
				at = at.move_toward(goal.origin, delta * 1.2)
			n.global_transform = Transform3D(n.global_basis.slerp(goal.basis, 1.0 - exp(-delta * 4.0)), at)
		else:
			n.global_transform = goal


## Wo ein Ding gerade zu sehen ist, aufrecht und am Boden
func where(id: int) -> Transform3D:
	var x: Transform3D = _views[id].node.global_transform if _views.has(id) else site.field.things[id].at
	var land := Panes.landing(get_world_3d(), x.origin + Vector3.UP * 0.9)
	return Transform3D(Basis(Vector3.UP, x.basis.get_euler().y), land)


## Wo ein Spieler steht, mit Blickrichtung
func _holder(pid: int) -> Transform3D:
	var p: Player = game.player
	if pid == p.pid:
		return p.shade.robot.global_transform
	return game.net.mates[pid].robot.global_transform.orthonormalized() if game.net.mates.has(pid) else Transform3D()


func _own() -> void:
	var p: Player = game.player
	p.hauling = site.field.hauling(p.pid) >= 0
	p.pushing = site.field.pushing(p.pid) >= 0
	if p.pushing and _grips.is_empty():
		for side in 2:
			var arm := Arm.new()
			var mirror := Node3D.new()
			add_child(mirror)
			mirror.add_child(arm)
			arm.set_shadow(false)
			_grips.append(arm)
	for side in _grips.size():         # die eigenen Hände am Griff
		var arm := _grips[side]
		arm.visible = p.pushing
		if not p.pushing:
			continue
		var s := 1.0 - side * 2.0
		var flip := Vector3(s, 1, 1)
		var body := Transform3D(Basis(Vector3.UP, p.yaw), p.cam.global_position)
		(arm.get_parent() as Node3D).global_transform = body * Transform3D(Basis().scaled(flip), Vector3.ZERO)
		var at: Vector3 = body.affine_inverse() * (_views[site.field.pushing(p.pid)].node.global_transform * Vector3(s * 0.34, 0.94, HANDLE))
		arm.gloves(site.has(p.pid, "t0"))
		arm.pose(Vector3(0.24, -0.36, 0.06), at * flip, Vector3.RIGHT, Vector3(0.8, -1.0, 0.1))


var _grips: Array[Arm] = []


# --- Kran ---

const TOWER := 17.0                ## so hoch ist er mindestens, über hohen Gebäuden höher
const HANG := 3.2                  ## so tief unter dem Ausleger hängt die Last beim Schwenken
var _tower := TOWER
var _crane := {}                   ## {jib, trolley, rope, hook, load, mark, sound, angle, far, drop}


func _build_crane() -> void:
	_tower = TOWER
	for p in site.plan.parts:          # die Last schwenkt über alles hinweg
		_tower = maxf(_tower, ceilf(p.xform.origin.y + 1.5 + HANG))
	var root := Node3D.new()
	root.position = Field.CRANE
	add_child(root)
	var mast := MeshKit.new()
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.45, 0.45]:
			mast.box(Vector3(x, _tower * 0.5, z), Vector3(0.10, _tower, 0.10), Basis(), 0.01)
	var n := roundi(_tower / 1.2)
	for i in n:
		var y := _tower * i / n
		var up := _tower / n
		for k in 4:
			var turn := Basis(Vector3.UP, k * PI * 0.5)
			mast.tube(PackedVector3Array([turn * Vector3(-0.45, y, 0.45), turn * Vector3(0.45, y + up, 0.45)]), 0.022, 6)
			mast.tube(PackedVector3Array([turn * Vector3(-0.45, y + up, 0.45), turn * Vector3(0.45, y + up, 0.45)]), 0.022, 6)
	_show(root, mast.mesh(), Mats.safety())
	var base := MeshKit.new()
	base.box(Vector3(0, 0.20, 0), Vector3(2.4, 0.40, 2.4), Basis(), 0.03)
	_show(root, base.mesh(), Mats.graphite())
	_body(root, Vector3(0, 0.20, 0), Vector3(2.4, 0.40, 2.4), 1)
	_body(root, Vector3(0, _tower * 0.5, 0), Vector3(1.0, _tower, 1.0), 1)
	var jib := Node3D.new()                 # zeigt nach -z
	jib.position.y = _tower
	root.add_child(jib)
	var arm := MeshKit.new()
	var long := site.field.crane_far() + 1.0
	var bays := roundi(long / 1.5)
	for x: float in [-0.40, 0.40]:
		arm.box(Vector3(x, 0.10, -long * 0.5), Vector3(0.09, 0.09, long), Basis(), 0.01)
		arm.box(Vector3(x, 0.10, 4.0), Vector3(0.09, 0.09, 8.0), Basis(), 0.01)
	arm.box(Vector3(0, 0.95, -long * 0.5), Vector3(0.09, 0.09, long), Basis(), 0.01)
	for i in bays:
		var a := -long * i / bays
		var b := -long * (i + 0.5) / bays
		var c := -long * (i + 1) / bays
		for x: float in [-0.40, 0.40]:
			arm.tube(PackedVector3Array([Vector3(x, 0.10, a), Vector3(0, 0.95, b), Vector3(x, 0.10, c)]), 0.020, 6)
	arm.tube(PackedVector3Array([Vector3(0, 0.1, 0), Vector3(0, 3.4, 0)]), 0.10, 8)
	for z: float in [-long * 0.62, 7.6]:
		arm.tube(PackedVector3Array([Vector3(0, 3.4, 0), Vector3(0, 0.95 if z < 0.0 else 0.12, z)]), 0.025, 6)
	_show(jib, arm.mesh(), Mats.safety())
	var dark := MeshKit.new()
	dark.box(Vector3(0, -0.35, 6.9), Vector3(1.1, 1.1, 1.5), Basis(), 0.03)
	dark.box(Vector3(0, 0.0, 0), Vector3(1.2, 0.16, 1.2), Basis(), 0.02)
	_show(jib, dark.mesh(), Mats.graphite())
	var cabin := MeshKit.new()
	cabin.box(Vector3(0.95, -0.35, -0.6), Vector3(0.95, 1.25, 1.2), Basis(), 0.04)
	_show(jib, cabin.mesh(), Mats.shell())
	var trolley := _show(jib, _mesh("crane_trolley", func(k: MeshKit) -> void: k.box(Vector3.ZERO, Vector3(0.95, 0.16, 0.7), Basis(), 0.02)), Mats.graphite())
	var rope := _show(self, _mesh("crane_rope", func(k: MeshKit) -> void: k.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, -1, 0)]), 0.022, 6)), Mats.graphite())
	var hook := Node3D.new()
	add_child(hook)
	_show(hook, _mesh("crane_hook", func(k: MeshKit) -> void:
		k.box(Vector3(0, 0.62, 0), Vector3(0.22, 0.28, 0.16), Basis(), 0.03)
		k.box(Vector3(0, 0.30, 0), Vector3(0.9, 0.06, 0.10), Basis(), 0.01)
		k.tube(PackedVector3Array([Vector3(0, 0.5, 0), Vector3(0, 0.30, 0)]), 0.025, 8)
		for x: float in [-0.42, 0.42]:
			k.tube(PackedVector3Array([Vector3(x, 0.30, 0), Vector3(x, 0.0, 0)]), 0.016, 6)), Mats.dark())
	var load := _show(hook, Panes.mesh(Site.BEAM), Panes.material(Site.BEAM))
	load.visible = false
	var mark := Node3D.new()
	add_child(mark)
	_show(mark, _mesh("crane_mark", func(k: MeshKit) -> void:
		for x: float in [-1.0, 1.0]:
			k.box(Vector3(x * 1.45, 0.012, 0), Vector3(0.07, 0.014, 1.5), Basis(), 0.002)
			k.box(Vector3(0, 0.012, x * 0.72), Vector3(2.97, 0.014, 0.07), Basis(), 0.002)
			k.box(Vector3(0, 0.012, 0), Vector3(0.07, 0.014, 0.6), Basis(Vector3.UP, x * PI * 0.25), 0.002)), Mats.glowing(UiKit.BRASS, 1.6)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sound := MoveSound.new()
	hook.add_child(sound)
	sound.setup(game.sounds, "crane_loop")
	_crane = {"jib": jib, "trolley": trolley, "rope": rope, "hook": hook, "load": load, "mark": mark, "sound": sound, "angle": 0.6, "far": 8.0, "high": _tower - HANG, "kind": -1}


## Wo der Haken gerade hingehört, in der Welt: beim Regal am Lager warten, heben, schwenken, ablassen und wieder zurück
func _hook_goal(c: Dictionary) -> Vector3:
	var f := site.field
	var pick := World.DEPOT + Yard.STEEL + Vector3(0, 1.9, 0)
	var goal := f.drop_spot().origin + Vector3(0, [Plan.PANE.y, Plan.GIRDER.y, 0.05][maxi(c.kind, 0)], 0)
	var work := f.crane_work()
	var idle := f.crane_every() - work
	var a := pick
	var b := goal
	var k: float = (c.t - idle) / work
	if c.t < idle:
		a = goal
		b = pick
		k = c.t / idle
	k = clampf(k, 0.0, 1.0)
	var turn := smoothstep(0.18, 0.68, k)
	var high := maxf(a.lerp(b, turn).y, lerpf(a.y, _tower - HANG, smoothstep(0.0, 0.22, k)) if k < 0.5 else lerpf(_tower - HANG, b.y, smoothstep(0.62, 0.98, k)))
	var from := Vector2(a.x - Field.CRANE.x, a.z - Field.CRANE.z)
	var to := Vector2(b.x - Field.CRANE.x, b.z - Field.CRANE.z)
	var way := Vector2.from_angle(lerp_angle(from.angle(), to.angle(), turn)) * maxf(2.0, lerpf(from.length(), to.length(), turn))
	return Vector3(Field.CRANE.x + way.x, high, Field.CRANE.z + way.y)


func _move_crane(delta: float) -> void:
	if _crane.is_empty():
		return
	var c := site.field.crane
	_crane.mark.visible = not c.is_empty()
	var goal := Vector3(Field.CRANE.x + 2.0, _tower - HANG, Field.CRANE.z - 9.0)
	if not c.is_empty():
		_crane.mark.global_transform = c.at
		goal = _hook_goal(c)
	var flat := Vector2(goal.x - Field.CRANE.x, goal.z - Field.CRANE.z)
	var soft := 1.0 - exp(-delta * 7.0)
	var before := Vector3(_crane.angle * 9.0, _crane.high, _crane.far)
	_crane.angle = lerp_angle(_crane.angle, atan2(-flat.x, -flat.y), soft)
	_crane.far = lerpf(_crane.far, flat.length(), soft)
	_crane.high = lerpf(_crane.high, goal.y, soft)
	_crane.sound.move(before.distance_to(Vector3(_crane.angle * 9.0, _crane.high, _crane.far)) / maxf(delta, 0.001) / 5.0)
	_crane.jib.rotation.y = _crane.angle
	_crane.trolley.position = Vector3(0, 0.02, -_crane.far)
	var top: Vector3 = _crane.trolley.global_position
	_crane.hook.global_position = Vector3(top.x, _crane.high, top.z)
	_crane.rope.global_transform = Transform3D(Basis.from_scale(Vector3(1, top.y - _crane.high - 0.7, 1)), top)
	var kind: int = c.get("kind", -1)
	if kind != _crane.kind:
		if _crane.kind >= 0 and kind < 0 and not c.is_empty():
			_set_down(top)
		_crane.kind = kind
		if kind >= 0:
			_crane.load.mesh = Panes.mesh(kind)
			_crane.load.material_override = Panes.material(kind)
	_crane.load.visible = kind >= 0
	if kind >= 0:
		var turn: Basis = Basis((c.at as Transform3D).basis)
		_crane.hook.global_basis = turn
		_crane.load.transform = Transform3D(Basis(), Vector3(0, -Panes.dims(kind).y, 0)) if kind != Site.PLATE else Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -0.02, 0.65))


## Last abgesetzt
func _set_down(at: Vector3) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load("res://sounds/crane_set_%d.wav" % (randi() % 2))
	s.bus = &"Work"
	s.unit_size = 6.0
	s.max_distance = 50.0
	s.volume_db = -8.0
	add_child(s)
	s.global_position = Vector3(at.x, _crane.high, at.z)
	s.play()
	s.finished.connect(s.queue_free)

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
			robot.boots = true
			var jet := JetSound.new()
			jet.spatial = true
			robot.add_child(jet)
			_bots[key] = {"robot": robot, "jet": jet, "worn": "", "yaw": 0.0, "beat": 0.0}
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
		if b.act < 3:
			tiers[b.act] = site.tier(b.own, b.act)
		r.equip(on, tiers)
		for i in 3:                    # jeder Robo hat nur sein eigenes Werkzeug
			if i != b.act and r._belt[i]:
				r._belt[i].queue_free()
				r._belt[i] = null
	var walking: bool = b.state in [Field.FETCH, Field.GO]
	var now: Array[Vector3] = Field.along(b.path, b.t * Field.BOT_SPEED) if walking else ([b.path[-1], Vector3.ZERO, Vector3.ZERO] as Array[Vector3])
	var at := now[0]
	var dir := now[1]
	var before := r.global_position
	r.global_position = at if before.distance_to(at) > 3.0 else before.lerp(at, 1.0 - exp(-delta * 14.0))
	var moved := (r.global_position - before) / maxf(delta, 0.001)
	var working: bool = b.state == Field.WORK and b.part >= 0 and b.part < game.views.size()
	r.spot = []
	r.action = -1
	r.welding = b.act == Plan.WELD
	r.arc = false
	var look := dir
	if working:
		var view: PartView = game.views[b.part]
		var eye := r.global_position + Vector3(0, 0.9, 0)
		var act := site.act(b.part)
		if act == Plan.WELD and b.act == act:
			var s := view.weld_spot(maxi(site.open_screw(b.part), 0))
			r.spot = [s.origin, s.basis.z, s.basis.y] as Array[Vector3]
			r.arc = true
			look = s.origin - r.global_position
		elif act == b.act:
			r.action = act
			if act == Plan.SAW:
				var c := view.cut_spot(eye)
				r.spot = [c.pos, c.normal, c.along]
				r.through = c.through
			elif act == Plan.SCREW:
				var s := view.screw_spot(site.field.bot_screw(b))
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
	r.tool = b.act if b.act < 3 else 0
	r.tier = site.tier(b.own, b.act) if b.act < 3 else 0
	r.pitch = clampf(atan2(look.y - 0.9, Vector2(look.x, look.z).length()), -1.1, 0.8) if working else 0.0
	r.velocity = Basis(Vector3.UP, -v.yaw) * Vector3(moved.x, 0, moved.z) / BOT_SIZE + Vector3(0, moved.y, 0)
	var part: Plan.Part = site.plan.parts[b.part] if working else null
	var floats := working and not Field.stands(part)
	r.climbing = working and Field.hangs(part, site.plan.kind, b.act)
	r.grounded = not (floats or r.climbing or now[2].x > 0.0)
	r.hover = floats
	r.thrust = 0.35 if floats else now[2].y
	r.ledge = now.slice(3)
	v.jet.fly(floats or now[2].x > 0.0 and r.thrust > 0.05, r.thrust)
	r.animate(delta)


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
			goal = _views[d.thing].node.global_position + Vector3(0, 1.1, 0) if _views.has(d.thing) else goal      # auch wenn sie gerade getragen wird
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
	var start: int = [2, 4, 3][nr % 3]            # am Bahnhof hinter dem Gebäude, sonst hinter dem Lager
	r.global_position = _path_point(start) if site.plan.kind == Plan.STATION else Vector3(3.0 + nr, 0, 30.0)
	_guests.append({"robot": r, "node": start, "last": -1, "path": PackedVector3Array(), "far": 0.0, "rest": 0.5 + nr * 4.0, "yaw": 0.0})
	var on := {}
	for u in Robot.VISIBLE:
		on[u] = false
	r.equip(on, [0, 0, 0])


func _path_point(nr: int) -> Vector3:
	var at := Station.TO * Vector3(Station.WALKS[nr].x, 0, Station.WALKS[nr].y)
	at.y = Station.deck(site, at)
	return at


## Sie schlendern ums Haus, bleiben stehen und schauen. In fertigen Räumen gehen sie auch hinein.
func _move_guests(delta: float) -> void:
	for g: Dictionary in _guests:
		var r: Robot = g.robot
		var before := r.global_position
		var look := (site.plan.center if site.plan.kind == Plan.STATION else Vector3.ZERO) + Vector3(0, 1.8, 0) - before
		if g.rest > 0.0:
			g.rest -= delta
			if g.rest <= 0.0:
				var spots := [Vector3(-4.9, 0, 6.2), Vector3(4.9, 0, 6.2), Vector3(5.0, 0, -5.2), Vector3(-5.0, 0, -5.2), Vector3(1.5, 0, 18.0), Vector3(-0.6, 0, 19.0)]
				if site.stage >= 3 and site.plan.kind == Plan.HOUSE:
					spots.append_array([Vector3(0.0, Plan.FLOOR, 0.8), Vector3(-1.2, Plan.FLOOR, -1.6)])
				if site.plan.kind == Plan.STATION:         # nur auf festem Boden, immer von Punkt zu Punkt
					var to := Station.stroll(site, g.node, g.last)
					g.last = g.node
					g.node = to
					g.path = PackedVector3Array([before, _path_point(to)])
				else:
					g.path = site.field.route(before, spots[randi() % spots.size()] + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
				g.far = 0.0
		else:
			g.far += delta * 1.25
			var now := Field.along(g.path, g.far, false)
			r.global_position = now[0]
			look = now[1]
			if now[1] == Vector3.ZERO:
				g.rest = randf_range(5.0, 12.0)
				if site.plan.kind == Plan.STATION and randf() < 0.6:
					g.rest = 0.05            # meist schlendern sie gleich weiter
		if site.plan.kind == Plan.STATION:           # Auch wer steht, kommt auf neuen Boden hinauf, statt darin zu stecken.
			var y := Station.deck(site, r.global_position)
			r.global_position.y = move_toward(before.y, y, delta * 1.6) if absf(y - before.y) < 0.3 else y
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
