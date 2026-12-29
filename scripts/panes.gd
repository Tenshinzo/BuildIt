class_name Panes
extends Node3D
## Zeigt die losen Glasscheiben, Stahlträger und Stahlplatten: abgestellt mit Kollision zum Aufheben, sonst in beiden Händen des Trägers.
## Beim Aufheben und Abstellen wandert die Scheibe sichtbar, die Arme bleiben so lange dran. Zerbricht Glas, fliegen Scherben.

const FRAGILE := Site.FRAGILE  ## fällt man tiefer, zerbricht die Scheibe

var game: Node
var _views := {}               ## Nummer -> StaticBody3D
var _move := {}                ## Nummer -> {from, k, by}: Weg von der letzten Stelle zur neuen, by hat sie dabei in der Hand
var _arms: Array[Arm] = []     ## die eigenen Arme, rechts und links
var _bits: Array[Dictionary] = []
var _stretched := 0.0          ## Sekunden, die der andere schon zu weit weg ist
var _left := 0.0               ## eben losgelassen, der Host weiß es noch nicht
var _ends := {}                ## Spieler -> an welchem Ende er zu zweit trägt
var _kinds := {}               ## Nummer -> Art, auch wenn das Stück gerade verschwindet
var _kind := Site.GLASS        ## was die eigenen Hände zuletzt hielten
var _gone := Transform3D()     ## wo die letzte verschwundene Scheibe war
var _ghost: MeshInstance3D     ## Scheibe auf dem Weg zurück ins Gestell

const MOVE := 0.28             ## Sekunden für Aufheben und Abstellen
## Je Art, in der Reihenfolge GLASS, BEAM, PLATE:
const GRIPS: Array[Vector3] = [Vector3(0.362, 1.02, 0), Vector3(0.30, 0.03, 0), Vector3(0.36, 0.02, 0)]      ## wo die rechte Hand zufasst, links gespiegelt
const AXES: Array[Vector3] = [Vector3.UP, Vector3.RIGHT, Vector3.RIGHT]      ## Richtung des Griffs
const TAKE: Array[String] = ["take_glass", "take_steel", "take_steel"]
const SET: Array[String] = ["set_glass", "set_steel", "set_steel"]
const INSET := 0.10            ## zu zweit: so weit vom Ende fasst man an
const AWAY := 0.44             ## und so weit steht man dahinter
const LIE := 6.0               ## so lange liegen Scherben

static var _meshes := {}
static var _mat: ShaderMaterial


## Maße eines Stücks, wie es im Gestell steht oder liegt
static func dims(kind: int) -> Vector3:
	return [Plan.PANE, Plan.GIRDER, Plan.SHEET][kind]


static func sound(kind: int, take: bool) -> String:
	return (TAKE if take else SET)[maxi(kind, 0)]


## Wie weit das zweite Stück auf dem Stapel verschoben ist
static func pile(kind: int) -> Vector3:
	return Vector3(0, Plan.GIRDER.y, 0) if kind == Site.BEAM else Vector3(0, 0, Plan.SHEET.z + 0.004)


## Unterkante bei y = 0
static func mesh(kind := Site.GLASS) -> Mesh:
	if not _meshes.has(kind):
		var m := MeshKit.new()
		var s := dims(kind)
		m.xf.origin.y = s.y * 0.5
		if kind == Site.BEAM:
			Shapes.girder(m, s)
		elif kind == Site.PLATE:
			Shapes.sheet(m, s)
		else:
			m.box(Vector3.ZERO, s, Basis(), 0.003)
		_meshes[kind] = m.mesh()
	return _meshes[kind]


static func material(kind := Site.GLASS) -> Material:
	return glass() if kind == Site.GLASS else Mats.steel()


static func glass() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/pane.gdshader")
	return _mat


## Fester Boden senkrecht unter dieser Stelle, egal wie tief
static func landing(world: World3D, from: Vector3) -> Vector3:
	var h := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 300.0, 1))
	return h.position if h else Vector3(from.x, 0, from.z)


## So tief fällt eine Scheibe, die jemand mit den Füßen auf dieser Höhe loslässt. Kleine Stufen zählen als Abstellen.
static func drop_height(feet: float, ground: float) -> float:
	var fall := feet + 0.16 - ground
	return fall if fall > 0.35 else 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 5       # nach Kamera, Werkzeug und Mitspielern, vor der eigenen Figur
	game.site.pane_changed.connect(_refresh)
	game.site.pane_broken.connect(_shatter)
	game.site.pane_broken.connect(func(_id: int, at: Transform3D) -> void: _sound("glass_break", at.origin))
	for side in 2:
		var mirror := Node3D.new()
		add_child(mirror)
		var arm := Arm.new()
		mirror.add_child(arm)
		arm.set_shadow(false)
		arm.visible = false
		_arms.append(arm)


func refresh_all() -> void:
	for id: int in _views.keys() + game.site.panes.keys():
		_refresh(id)
	_move.clear()
	if _ghost:
		_ghost.queue_free()
		_ghost = null


func _refresh(id: int) -> void:
	if not game.site.panes.has(id):
		if _views.has(id):
			_gone = _views[id].global_transform
			_views[id].queue_free()
			_views.erase(id)
			_move.erase(id)
			var was: int = _kinds.get(id, Site.GLASS)
			_kinds.erase(id)
			if _gone.origin.distance_to(rack(was).origin) < 3.5:
				_send_back(was)
		return
	var pane: Dictionary = game.site.panes[id]
	var fresh := not _views.has(id)
	var kind: int = pane.kind
	if fresh:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		var d := dims(kind)
		s.size = d + Vector3(0, 0, 0.06)
		c.shape = s
		c.position.y = d.y * 0.5
		b.add_child(c)
		b.collision_mask = 0
		b.set_meta("pane", id)
		var m := MeshInstance3D.new()
		m.mesh = mesh(kind)
		m.material_override = material(kind)
		if kind == Site.GLASS:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(m)
		add_child(b)
		_views[id] = b
		_kinds[id] = kind
	var second := _views[id].get_node_or_null("Second") as MeshInstance3D
	if pane.n > 1 and second == null:
		second = MeshInstance3D.new()
		second.name = "Second"
		second.mesh = mesh(kind)
		second.material_override = material(kind)
		second.position = pile(kind)
		_views[id].add_child(second)
	if second:
		second.visible = pane.n > 1
	var from: Transform3D = _views[id].global_transform
	if fresh and pane.by != 0:
		var near := _holder(pane.by)
		from = rack(kind) if near.distance_to(rack(kind).origin) < 5.0 else (_resting(pane) if pane.at != Transform3D() else Transform3D())
	var carrier: int = pane.by if pane.by != 0 else _views[id].get_meta("by", 0)
	if carrier != 0 and from != Transform3D():
		_move[id] = {"from": from, "k": 0.0, "by": carrier}
		if carrier != game.player.pid and pane.fall <= 0.0:      # die eigenen Griffe spielt Worker
			_sound(sound(kind, pane.by != 0), from.origin if pane.by != 0 else pane.at.origin)
	if _views[id].get_meta("fell", false) and pane.fall <= 0.0 and pane.by == 0:      # heil unten angekommen
		_sound(sound(kind, false), pane.at.origin)
	_views[id].set_meta("fell", pane.fall > 0.0)
	_views[id].set_meta("by", pane.by)
	_views[id].collision_layer = Yard.USE_LAYER if pane.by == 0 and pane.fall <= 0.0 else 0
	if pane.by == 0 and not _move.has(id):
		_views[id].global_transform = _resting(pane)


## Wo eine losgelassene Scheibe gerade ist, am Boden oder noch in der Luft
static func _resting(pane: Dictionary) -> Transform3D:
	var at := Transform3D(pane.at.basis, pane.at.origin + Vector3.UP * Site.pane_height(pane))
	return at * FLAT if pane.kind == Site.PLATE else at


## Platten liegen flach, alles andere steht oder liegt schon richtig
static var FLAT := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, Plan.SHEET.z * 0.5, Plan.SHEET.y * 0.5))


## Ton an der Stelle, wo er entsteht
func _sound(key: String, at: Vector3) -> void:
	var p: AudioStreamPlayer3D = game.sounds.in_space(key)
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


## Platz im Gestell, von dem das nächste Stück kommt
static func rack(kind: int) -> Transform3D:
	var turn := Basis(Vector3.UP, PI * 0.5)
	if kind == Site.BEAM:
		return Transform3D(turn, World.DEPOT + Yard.STEEL + Vector3(0, 1.05, 0))
	if kind == Site.PLATE:
		return Transform3D(Basis(Vector3.BACK, 0.12) * turn, World.DEPOT + Yard.STEEL + Vector3(0.23, 0.10, 2.35))
	return Transform3D(Basis(Vector3.BACK, 0.10) * turn, World.DEPOT + Vector3(-2.7, 0.12, 3.0))


## Wo Stahl vor dem Körper hängt: der Träger quer, die Platte flach wie ein Tablett. grip: Mitte zwischen den Händen
static func before(kind: int, grip: Vector3) -> Transform3D:
	var b := Basis(Vector3.RIGHT, -1.35) if kind == Site.PLATE else Basis()
	return Transform3D(b, grip - b * (GRIPS[kind] * Vector3(0, 1, 1)))


## Wo ein Stück gehalten wird: [rechte Hand, linke Hand, Richtung des Griffs] im Raum des Stücks.
## side: 0 allein, sonst das Ende, an dem man steht (-1 der erste, 1 der zweite)
static func hands(kind: int, side := 0) -> Array:
	if side == 0:
		return [GRIPS[kind], GRIPS[kind] * Vector3(-1, 1, 1), AXES[kind]]
	var x := side * (dims(kind).x * 0.5 - INSET)
	if kind == Site.PLATE:
		var y := Plan.SHEET.y * 0.5
		return [Vector3(x, y + side * 0.30, 0), Vector3(x, y - side * 0.30, 0), Vector3(0, side, 0)]
	return [Vector3(x, 0.03, -side * 0.05), Vector3(x, 0.03, side * 0.05), Vector3(0, 0, -side)]


## So weit stehen zwei Träger auseinander
static func apart(kind: int) -> float:
	return dims(kind).x - 2.0 * INSET + 2.0 * AWAY


## Zwischen zwei Trägern, von den Händen des einen zu denen des anderen
static func between(kind: int, a: Vector3, b: Vector3) -> Transform3D:
	var x := (b - a).normalized()
	if absf(x.y) > 0.95 or a.distance_to(b) < 0.05:
		x = Vector3.RIGHT
	var z := x.cross(Vector3.UP).normalized()
	var level := Basis(x, z.cross(x), z)
	if kind == Site.PLATE:
		level = level * Basis(Vector3.RIGHT, -PI * 0.5)
		return Transform3D(level, (a + b) * 0.5 - level.y * Plan.SHEET.y * 0.5)
	return Transform3D(level, (a + b) * 0.5 - level.y * 0.03)


## Wie weit der andere mit dem Loslassen warten darf: Reißt der Abstand ab, trägt einer allein weiter.
func _tie(delta: float) -> void:
	var p: Player = game.player
	var site: Site = game.site
	var other := site.partner(p.pid)
	p.tied = Vector3.INF
	if other == 0 or not game.net.mates.has(other):
		_stretched = 0.0
		return
	var at := _holder(other)
	p.tied = at
	p.tie = apart(site.holds(p.pid))
	var gap := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() - p.tie
	_stretched = _stretched + delta if gap > 1.6 or absf(at.y - p.global_position.y) > 2.4 else 0.0
	if p.stun > 0.0 or _stretched > 0.4:
		if _left <= 0.0 and site.pane_leave(p.pid):
			_left = 1.0
			game.hud.toast("You lost your end")


## Füße des Trägers
func _holder(pid: int) -> Vector3:
	if pid == game.player.pid:
		return game.player.global_position
	return game.net.mates[pid].global_position if game.net.mates.has(pid) else Vector3.INF


## Wo die Scheibe beim Tragen hingehört
func _held(pid: int) -> Transform3D:
	if pid == game.player.pid:
		var p: Player = game.player
		var bob := Vector3(cos(p._bob) * 0.008, sin(p._bob * 2.0) * 0.010 - 0.35 * p.lying, 0)
		var hold := Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -0.05), Vector3(0.15, -1.50, -0.60) + bob)
		var kind: int = game.site.holds(pid)
		if kind > Site.GLASS:
			hold = before(kind, Vector3(0, -0.52 if kind == Site.BEAM else -0.60, -0.52 if kind == Site.BEAM else -0.42) + bob)
		return Transform3D(Basis(Vector3.UP, p.yaw), p.cam.global_position) * hold
	var m: Mate = game.net.mates[pid]
	return m.robot.global_transform * m.robot.hold


## Das Stück in den Händen von einem oder zweien
func _carried(pane: Dictionary) -> Transform3D:
	if pane.with == 0 or not _known(pane.by) or not _known(pane.with):
		return _held(pane.by if _known(pane.by) else pane.with)
	var a := _holder(pane.by) + Vector3.UP * 1.02
	var b := _holder(pane.with) + Vector3.UP * 1.02
	var to := Vector3(b.x - a.x, 0, b.z - a.z).normalized() * AWAY
	return between(pane.kind, a + to, b - to)


func _known(pid: int) -> bool:
	return pid != 0 and (pid == game.player.pid or game.net.mates.has(pid))


func _process(delta: float) -> void:
	_left -= delta
	_tie(delta)
	var busy := {}                 # Träger -> Ort der Scheibe
	_ends.clear()
	for id: int in _views:
		var pane: Dictionary = game.site.panes[id]
		if pane.by != 0 and not _known(pane.by) and not _known(pane.with):
			continue
		var goal: Transform3D = _resting(pane) if pane.by == 0 else _carried(pane)
		if _move.has(id):
			var m: Dictionary = _move[id]
			m.k = minf(m.k + delta / MOVE, 1.0)
			var u := smoothstep(0.0, 1.0, m.k)
			goal = (m.from as Transform3D).interpolate_with(goal, u)
			goal.origin.y += sin(u * PI) * 0.06
			if pane.fall <= 0.0:       # beim Fallen lassen die Hände gleich los
				busy[m.by] = goal
			if m.k >= 1.0:
				_move.erase(id)
		if pane.by != 0:
			busy[pane.by] = goal
		if pane.with != 0:
			busy[pane.with] = goal
			_ends[pane.by] = -1
			_ends[pane.with] = 1
		if pane.by != 0 or busy.values().has(goal) or not _views[id].global_transform.is_equal_approx(goal):
			_views[id].global_transform = goal
	for pid: int in game.net.mates:
		var robot: Robot = game.net.mates[pid].robot
		robot.carry = busy.has(pid)
		if robot.carry:
			robot.load_kind = maxi(game.site.holds(pid), 0)
			robot.load_hands = hands(robot.load_kind, _ends.get(pid, 0))
			robot.pane = robot.global_transform.affine_inverse() * busy[pid]
	_own(busy.get(game.player.pid))
	_fall(delta)


## Beide Arme in der eigenen Ansicht
func _own(at: Variant) -> void:
	var p: Player = game.player
	p.loaded = at != null
	p.shade.robot.carry = p.loaded
	if game.site.carrying(p.pid) >= 0:
		_kind = game.site.holds(p.pid)
	p.shade.robot.load_kind = _kind
	var held := hands(_kind, _ends.get(p.pid, 0))
	p.shade.robot.load_hands = held
	for side in 2:
		_arms[side].visible = p.loaded
		if not p.loaded:
			continue
		var s := 1.0 - side * 2.0
		var cam := p.cam.global_transform
		var body := Transform3D(Basis(Vector3.UP, p.yaw), cam.origin)
		var to := body.affine_inverse() * (at as Transform3D)
		var grip := to * (held[side] as Vector3)
		var mirror: Node3D = _arms[side].get_parent()
		mirror.global_transform = body * Transform3D(Basis().scaled(Vector3(s, 1, 1)), Vector3.ZERO)
		var flip := Vector3(s, 1, 1)
		_arms[side].gloves(game.site.has(p.pid, "t0"))
		_arms[side].pose(Vector3(0.24, -0.36, 0.06), grip * flip, to.basis * (held[2] as Vector3) * flip, Vector3(0.8, -1.0, 0.1))
		if side == 0:
			p.hand = (at as Transform3D) * (held[0] as Vector3)
		else:
			p.shade.robot.pane = p.shade.robot.global_transform.affine_inverse() * (at as Transform3D)


## Zurück ins Gestell: das Stück gibt es nicht mehr, man sieht es aber noch hineingleiten
func _send_back(kind: int) -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = MeshInstance3D.new()
	_ghost.mesh = mesh(kind)
	_ghost.material_override = material(kind)
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	_ghost.global_transform = _gone
	var g := _ghost
	var from := _gone
	var t := g.create_tween()
	t.tween_method(func(u: float) -> void: g.global_transform = from.interpolate_with(rack(kind), smoothstep(0.0, 1.0, u)), 0.0, 1.0, MOVE)
	t.tween_callback(g.queue_free)


# --- Scherben ---

static var _pieces := []       ## [Netz, Mitte in der Scheibe]


## Die Scheibe ist immer gleich in Dreiecke zerlegt. Jede Scherbe hat Vorder-, Rückseite und Kanten.
static func _cut() -> Array:
	if not _pieces.is_empty():
		return _pieces
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var grid := {}
	for x in 5:
		for y in 9:
			var q := Vector2((x / 4.0 - 0.5) * Plan.PANE.x, y / 8.0 * Plan.PANE.y)
			if x > 0 and x < 4:
				q.x += rng.randf_range(-0.07, 0.07)
			if y > 0 and y < 8:
				q.y += rng.randf_range(-0.08, 0.08)
			grid[Vector2i(x, y)] = q
	for x in 4:
		for y in 8:
			var c := [grid[Vector2i(x, y)], grid[Vector2i(x + 1, y)], grid[Vector2i(x + 1, y + 1)], grid[Vector2i(x, y + 1)]]
			var cuts := [[0, 1, 2], [0, 2, 3]] if rng.randf() < 0.5 else [[0, 1, 3], [1, 2, 3]]
			for t: Array in cuts:
				var mid: Vector2 = (c[t[0]] + c[t[1]] + c[t[2]]) / 3.0
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var v := []
				for i: int in t:
					v.append(c[i] - mid)
				var h := Plan.PANE.z * 0.35
				for z: float in [h, -h]:
					st.set_normal(Vector3(0, 0, signf(z)))
					for i in 3:
						st.add_vertex(Vector3(v[i].x, v[i].y, z))
				for i in 3:
					var a: Vector2 = v[i]
					var b: Vector2 = v[(i + 1) % 3]
					var n := Vector2(b.y - a.y, a.x - b.x).normalized()
					st.set_normal(Vector3(n.x, n.y, 0))
					for w: Vector3 in [Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, -h)]:
						st.add_vertex(w)
				_pieces.append([st.commit(), Vector3(mid.x, mid.y, 0)])
	return _pieces


static var _sharp: ShaderMaterial

static func _splinter() -> ShaderMaterial:
	if _sharp == null:
		_sharp = glass().duplicate()
		_sharp.set_shader_parameter("body", 0.34)
		_sharp.set_shader_parameter("streaks", 0.0)
	return _sharp


func _shatter(_id: int, at: Transform3D) -> void:
	if _ghost and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	var from := _gone if _gone.origin.distance_to(at.origin) < 3.0 else at
	for b in _bits.slice(0, maxi(0, _bits.size() - 64)):       # höchstens zwei zerbrochene Scheiben liegen herum
		b.node.queue_free()
		_bits.erase(b)
	var space := get_world_3d().direct_space_state
	for q: Array in _cut():
		var i := MeshInstance3D.new()
		i.mesh = q[0]
		i.material_override = _splinter()
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(i)
		i.global_transform = from * Transform3D(Basis(), q[1])
		var out := from.basis * Vector3(q[1].x * 2.2 + randf_range(-0.5, 0.5), randf_range(0.2, 1.4), randf_range(-1.5, 0.9))
		var land := i.global_position + Vector3(out.x, 0, out.z) * 0.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(land.x, at.origin.y + 1.0, land.z), Vector3(land.x, at.origin.y - 5.0, land.z), 1))
		_bits.append({"node": i, "v": out, "axis": Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(), "rate": randf_range(3.0, 11.0),
			"floor": (hit.position.y if hit else at.origin.y) + randf_range(0.008, 0.020), "hops": 0, "age": randf_range(-0.8, 0.0),
			"flat": Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + randf_range(-0.06, 0.06))})


func _fall(delta: float) -> void:
	for b: Dictionary in _bits.duplicate():
		var n: MeshInstance3D = b.node
		b.age += delta
		if b.hops < 2:
			b.v.y -= 9.8 * delta
			n.global_position += b.v * delta
			n.global_basis = Basis(b.axis, b.rate * delta) * n.global_basis
			if n.global_position.y < b.floor and b.v.y < 0.0:
				n.global_position.y = b.floor
				b.hops += 1
				b.v = Vector3(b.v.x * 0.45, -b.v.y * 0.22, b.v.z * 0.45)
				b.rate *= 0.6
		else:
			n.global_basis = Basis(n.global_basis.orthonormalized().get_rotation_quaternion().slerp(b.flat.get_rotation_quaternion(), 1.0 - exp(-delta * 18.0)))
			if b.age > LIE:
				n.scale = Vector3.ONE * maxf(0.01, 1.0 - (b.age - LIE) / 0.6)
				if b.age > LIE + 0.6:
					n.queue_free()
					_bits.erase(b)
