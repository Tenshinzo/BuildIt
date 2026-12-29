class_name Railway
extends Node3D
## Zeigt, was in Freight steht: Züge, Deko auf dem Wagen, in den Armen und am Platz, dazu die Platzhalter als Hologramm.
## Rechnet keine Regeln, nur Bilder, Klang und Kollision.

const SEE := 16.0                    ## aus dieser Nähe leuchten die Platzhalter

var game: Node
var pick := {}                       ## Platzhalter -> Nummer im Katalog, die hier gerade zur Wahl steht
var _trains := {}                    ## Gleis -> {node, engine, wagon, sound, x, steam, body, hissed}
var _pieces := {}                    ## Nummer -> {node, body, item}
var _ghosts := {}                    ## Platzhalter -> {node, item, body}
var _plan: Plan
var _night := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 11            # nach allen Figuren, wie gear.gd


func _process(delta: float) -> void:
	var site: Site = game.site
	if site.plan != _plan:
		_plan = site.plan
		for all: Dictionary in [_trains, _pieces, _ghosts]:
			for k: int in all:
				all[k].node.queue_free()
			all.clear()
		pick.clear()
	if _plan.kind != Plan.STATION:
		return
	var f := site.field.freight
	var night := World.is_night(site.clock)
	if night != _night:
		_night = night
		RollingStock.light(night)
	for k: int in _trains.keys():
		if not f.trains.has(k) and k >= 0:
			_trains[k].node.queue_free()
			_trains.erase(k)
	for k: int in f.trains:
		run_train(k, f.trains[k].t, delta)
	_show_pieces(f, delta)
	_show_ghosts(f)
	game.player.bearing = f.carried(game.player.pid) >= 0


# --- Züge ---

## Zug auf diesem Gleis zeigen, wo er zu dieser Zeit ist. key -1 ist der Zug der Zwischensequenz.
func run_train(key: int, t: float, delta: float) -> void:
	var track := maxi(key, 0)
	if not _trains.has(key):
		_trains[key] = _build_train(Freight.engine_at(t))
		_trains[key].hissed = t > Freight.ARRIVE
		_trains[key].called = t > 1.0
	var v: Dictionary = _trains[key]
	(v.node as Node3D).global_transform = Freight.train_at(track, t)
	var x := Freight.engine_at(t)
	var step: float = x - v.x
	v.x = x
	var speed := absf(step) / maxf(delta, 0.001)
	v.sound.move(speed / 14.0 if absf(step) < 5.0 else 0.0)
	v.turn = (x - Freight.engine_at(Freight.ARRIVE)) / RollingStock.BIG + PI * 0.75      # im Stand liegt das Gestänge unten und ist gut zu sehen
	RollingStock.pose(v.engine, v.turn)
	RollingStock.pose(v.wagon, v.turn)
	v.steam.amount_ratio = clampf(0.25 + speed * 0.12, 0.0, 1.0)
	if not v.called and t > 1.0:
		v.called = true
		v.whistle.play()
	if not v.hissed and t >= Freight.ARRIVE:
		v.hissed = true
		v.hiss.play()
	if not v.off and t > Freight.LEAVE - 1.0:
		v.off = true
		v.whistle.play()
	var stands := not Freight.rolling(t)
	(v.body as StaticBody3D).collision_layer = 1 if stands and not _beside(v.node, 0.0) else 0
	if not stands:
		_clear_way(v.node, track)


func end_show() -> void:
	if _trains.has(-1):
		_trains[-1].node.queue_free()
		_trains.erase(-1)


func _build_train(x: float) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var engine := RollingStock.engine()
	for l in engine.find_children("*", "SpotLight3D", true, false):
		l.visible = _night
	n.add_child(engine)
	var wagon := RollingStock.wagon()
	wagon.position.z = Freight.WAGON
	n.add_child(wagon)
	var body := StaticBody3D.new()
	for q: Array in [[Vector3(0, 1.4, 0), Vector3(2.3, 2.8, 5.8)], [Vector3(0, 0.45, Freight.WAGON), Vector3(2.4, 0.86, 6.3)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = q[1]
		c.shape = s
		c.position = q[0]
		body.add_child(c)
	body.collision_mask = 0
	n.add_child(body)
	var sound := MoveSound.new()
	n.add_child(sound)
	sound.setup(game.sounds, "train_loop")
	var steam := _steam()
	steam.position = Vector3(0, 2.75, -2.20)
	n.add_child(steam)
	var out := {"node": n, "sound": sound, "x": x, "turn": 0.0, "body": body, "steam": steam, "off": false, "called": false, "hissed": false,
		"engine": engine, "wagon": wagon}
	for key: String in ["whistle", "hiss"]:
		var p: AudioStreamPlayer3D = game.sounds.in_space("train_" + key)
		p.unit_size = 22.0
		p.max_distance = 260.0
		p.max_db = Sounds.LIST["train_" + key][1]        # sonst wäre er aus der Nähe viel lauter als jeder Hammer
		p.position = Vector3(0, 2.0, -1.5)
		n.add_child(p)
		out[key] = p
	return out


static var _puff: ShaderMaterial


## Dampf aus vielen ungleichen Wolken, die drehen, zerfasern und verwehen
func _steam() -> GPUParticles3D:
	if _puff == null:
		_puff = ShaderMaterial.new()
		_puff.shader = load("res://shaders/steam.gdshader")
		var nz := FastNoiseLite.new()
		nz.frequency = 0.013
		nz.fractal_octaves = 5
		nz.seed = 8
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.generate_mipmaps = true
		t.noise = nz
		_puff.set_shader_parameter("noise", t)
	var p: GPUParticles3D = Cigarette._smoke(56, 3.0, 0.30, 2.1, Vector2(1.3, 2.7), 13.0)
	p.local_coords = false
	p.emitting = true
	p.randomness = 0.6
	p.lifetime = 3.0
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.visibility_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 16, 40))
	(p.draw_pass_1 as QuadMesh).material = _puff
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.gravity = Vector3(0.45, 0.35, 0.2)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -22.0
	m.angular_velocity_max = 22.0
	m.scale_min = 0.6
	m.scale_max = 1.5
	(m.scale_curve as CurveTexture).curve.set_point_value(0, 0.24)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.07
	return p


## Steht die eigene Figur auf dem Gleis neben oder im Zug?
func _beside(node: Node3D, more: float) -> bool:
	var q: Vector3 = node.global_transform.affine_inverse() * game.player.global_position
	return absf(q.x) < 1.62 and q.y < 2.6 and q.y > -1.0 and q.z > -3.2 - more and q.z < Freight.WAGON + 3.6 + more


## Wer auf dem Gleis steht, wird sanft auf den Bahnsteig gestellt, bevor der Zug da ist.
func _clear_way(node: Node3D, track: int) -> void:
	if _beside(node, 5.0):
		var q: Vector3 = Station.TO.affine_inverse() * game.player.global_position
		game.player.global_position = Station.TO * Vector3(clampf(q.x, Station.FROM + 1.0, Station.FROM + Station.LONG - 1.0), Station.TOP + 0.03, Freight.TRACKS[track].y + 0.4)
		game.player.velocity = Vector3.ZERO
		game.player.reset_physics_interpolation()


# --- Deko ---

func _show_pieces(f: Freight, delta: float) -> void:
	var raised := []                 # gerade ausgepackt: wird vor aller Augen hochgezogen
	for id: int in _pieces.keys():
		if not f.pieces.has(id) or f.pieces[id].state == Freight.WAITING or f.pieces[id].item != _pieces[id].item or f.hangs(id) != _pieces[id].hangs:
			_pieces[id].node.queue_free()
			_pieces.erase(id)
			raised.append(id)
	for id: int in f.pieces:
		var q: Dictionary = f.pieces[id]
		if q.state == Freight.WAITING:
			continue
		if not _pieces.has(id):
			var made := Decor.make(q.item, not f.hangs(id))
			add_child(made)
			for g: GeometryInstance3D in made.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_end = 70.0
			_pieces[id] = {"node": made, "item": q.item, "hangs": f.hangs(id), "up": 0.0 if id in raised else 1.0, "body": _body(made, Decor.LIST[q.item].size, "deco", id), "solid": false}
		var v: Dictionary = _pieces[id]
		var node: Node3D = v.node
		var goal: Transform3D = q.at
		var seen := true
		if q.state == Freight.RIDING:
			var k := f._track_of(id)
			seen = _trains.has(k)
			if seen:
				goal = (_trains[k].node as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.45, RollingStock.FLOOR, Freight.WAGON))
		elif q.by != 0:
			var holder: Transform3D = game.gear._holder(q.by)
			seen = holder != Transform3D()
			goal = holder * Decor.held(q.item)
		if v.hangs:
			_hoist(v, delta)
			continue
		node.visible = seen
		if not node.global_transform.is_equal_approx(goal):
			node.global_transform = goal
		# Am Platz stößt man daran, aber erst, wenn niemand mehr darin steht.
		var body: StaticBody3D = v.body
		if q.by != 0:
			body.collision_layer = 0
			v.solid = false
		elif q.state != Freight.PLACED:
			body.collision_layer = Yard.USE_LAYER
			v.solid = false
		else:
			var size: Vector3 = Decor.LIST[q.item].size
			var p: Vector3 = goal.affine_inverse() * game.player.global_position
			v.solid = v.solid or absf(p.x) > size.x * 0.5 + 0.40 or absf(p.z) > size.z * 0.5 + 0.40
			body.collision_layer = Yard.USE_LAYER | int(v.solid)


## Der Kronleuchter steigt an seiner Kette bis unter die Balken und fährt dann über die Uhr.
func _hoist(v: Dictionary, delta: float) -> void:
	v.body.collision_layer = 0
	if v.up > 1.0:
		return
	var from: Vector3 = Freight.SPOTS.filter(func(s: Dictionary) -> bool: return s.kind == Decor.HANGING)[0].at
	v.up = v.up + delta / 7.0 if v.up < 1.0 else 2.0
	var u := minf(v.up, 1.0)
	var at := Vector3(lerpf(from.x, Decor.HANGS.x, smoothstep(0.62, 1.0, u)), lerpf(Station.TOP + 0.1, Decor.HANGS.y, smoothstep(0.0, 0.66, u)), Decor.HANGS.z)
	var node: Node3D = v.node
	node.global_transform = Station.TO * Transform3D(Basis(), at)
	node.get_node("Chain").scale.y = Fittings.BEAMS - at.y - Decor.CHAIN
	node.get_node("Light").visible = u >= 1.0


func _body(to: Node3D, size: Vector3, key: String, value: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position.y = size.y * 0.5
	b.collision_layer = Yard.USE_LAYER
	b.collision_mask = 0
	b.set_meta(key, value)
	to.add_child(b)
	return b


# --- Platzhalter ---

## Was an diesem Platzhalter zur Wahl steht
func choice(spot: int) -> int:
	if not pick.has(spot):
		var all := Freight.choices(spot)
		pick[spot] = all[spot % all.size()]
	return pick[spot]


func turn_choice(spot: int, by: int) -> void:
	var all := Freight.choices(spot)
	pick[spot] = all[posmod(all.find(choice(spot)) + by, all.size())]
	game.sounds.play("swap")


func _show_ghosts(f: Freight) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	var mine := f.carried(game.player.pid)
	var looked: int = game.worker.use.get("spot", -1)
	for k in Freight.SPOTS.size():
		var other := f.at_spot(k)
		var free: bool = f.ready(k) and (other < 0 or f.pieces[other].state != Freight.PLACED)
		if mine >= 0:
			free = free and f.takes(k, mine)
		var at := Freight.spot_at(_plan, k) if free else Transform3D()
		free = free and at.origin.distance_to(eye) < SEE
		if not free:
			if _ghosts.has(k):
				_ghosts[k].node.queue_free()
				_ghosts.erase(k)
			continue
		# In den Händen: Umriss des eigenen Stücks. Bestellt: das bestellte. Sonst, was zur Wahl steht.
		var item: int = f.pieces[mine].item if mine >= 0 else (f.pieces[other].item if other >= 0 else choice(k))
		if not _ghosts.has(k) or _ghosts[k].item != item:
			if _ghosts.has(k):
				_ghosts[k].node.queue_free()
			var made := Decor.make(item, true)
			add_child(made)
			made.global_transform = at
			for g: GeometryInstance3D in made.find_children("*", "GeometryInstance3D", true, false):
				g.material_override = Mats.holo()
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghosts[k] = {"node": made, "item": item, "glow": -1.0, "body": _body(made, Decor.LIST[item].size.max(Vector3(0.5, 0.5, 0.5)), "spot", k)}
		var glow := 1.5 if looked == k else (0.45 if other >= 0 and mine < 0 else 0.8)
		if _ghosts[k].glow != glow:
			_ghosts[k].glow = glow
			for g: GeometryInstance3D in _ghosts[k].node.find_children("*", "GeometryInstance3D", true, false):
				g.set_instance_shader_parameter("glow", glow)
				g.set_instance_shader_parameter("tone", Color(1.0, 0.72, 0.25) if other >= 0 and mine < 0 else Color(0.25, 1.0, 0.55))
				g.set_instance_shader_parameter("progress", 0.0)


## Text für die Anzeige
func hint(use: Dictionary) -> String:
	var f: Freight = game.site.field.freight
	var mine := f.carried(game.player.pid)
	if mine >= 0:
		var name_: String = Decor.LIST[f.pieces[mine].item].name
		if use.has("spot") and f.takes(use.spot, mine):
			return "[{use}]  Put the %s here" % name_.to_lower()
		return "%s\nCarry it to a green placeholder in the station     [Right mouse]  Set it down" % name_
	if use.has("deco") and f.pieces.has(use.deco):
		var q: Dictionary = f.pieces[use.deco]
		if q.state == Freight.RIDING:
			var k := f._track_of(use.deco)
			if k < 0 or f.trains[k].t < Freight.ARRIVE:
				return ""
		return "%s\n[{use}]  %s" % [Decor.LIST[q.item].name, "Take it from the wagon" if q.state == Freight.RIDING else "Pick it up"]
	if use.has("spot"):
		var id := f.at_spot(use.spot)
		if id >= 0:
			var q: Dictionary = f.pieces[id]
			var name_: String = Decor.LIST[q.item].name
			match int(q.state):
				Freight.WAITING: return "%s ordered\nIt comes with the next free train" % name_
				Freight.RIDING:
					var k := f._track_of(id)
					return "%s ordered\n%s" % [name_, "The train is waiting on track %d" % (k + 1) if k >= 0 and f.trains[k].t >= Freight.ARRIVE else "The train is on its way"]
			return "%s ordered\n%s" % [name_, "Somebody is carrying it" if q.by != 0 else "It was unloaded, bring it here"]
		var item: Dictionary = Decor.LIST[choice(use.spot)]
		return "%s   %d Nuts\n%s     %s" % [item.name, item.price, "[{use}]  Order it by train" if game.site.money >= item.price else "Not enough Nuts yet", "[Mouse wheel]  Choose something else" if Freight.choices(use.spot).size() > 1 else ""]
	return ""


## F oder linke Maustaste. true, wenn es hier etwas zu tun gab
func act(use: Dictionary) -> bool:
	var f: Freight = game.site.field.freight
	var pid: int = game.player.pid
	var mine := f.carried(pid)
	if mine >= 0:
		if use.has("spot"):
			var ok := f.put_deco(pid, use.spot)
			game.sounds.play("done" if ok else "deny")
		elif not (use.has("door") or use.has("lift")):
			set_down()
		else:
			return false
		return true
	if use.has("deco"):
		game.sounds.play("take_wood" if f.take_deco(pid, use.deco) else "deny")
		return true
	if use.has("spot"):
		if f.at_spot(use.spot) < 0:
			game.sounds.play("buy" if f.order_deco(pid, use.spot, choice(use.spot)) else "deny")
		return true
	return false


func set_down() -> void:
	var at: Transform3D = game.gadgets._floor()
	if not at.origin.is_finite():
		var land := Panes.landing(get_world_3d(), game.player.global_position + Vector3.UP)
		at = Transform3D(Basis(Vector3.UP, game.player.yaw), land)
	at.basis = at.basis * Basis(Vector3.UP, PI)
	game.sounds.play("take_wood" if game.site.field.freight.drop_deco(game.player.pid, at) else "deny")
