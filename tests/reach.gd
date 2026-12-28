extends Node
## Ist jedes Bauteil zu Fuß erreichbar? Baut das Haus der Reihe nach und sucht für jeden Arbeitsgang
## einen Standplatz, von dem aus das Fadenkreuz die Stelle trifft.
## godot --headless --path . -- run=reach        mit kind=birdhouse für die Tutorial-Welt

var game: Node
var shape := CapsuleShape3D.new()


func _ready() -> void:
	game.guide.enabled = false
	game.player.active = false
	game.player.collision_mask = 0
	game.player.set_physics_process(false)
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 8
	shape.radius = 0.27
	shape.height = 1.70
	var s: Site = game.site
	var bad := 0
	var checked := 0
	var spots: Array[Vector3] = []
	var layout := -1
	while not s.finished():
		var id := -1
		for p in s.plan.parts:
			if s.is_open(p.id):
				id = p.id
				break
		if id < 0:
			print("FEHLER: kein offenes Teil, aber nicht fertig")
			bad += 1
			break
		await get_tree().physics_frame
		await get_tree().physics_frame
		if layout < 0 or checked % 12 == 0 or s.stage != layout:
			layout = s.stage
			spots = _spots()
		var act := s.act(id)
		var from := _find(id, act, spots)
		checked += 1
		if from == Vector3.INF:
			bad += 1
			print("unerreichbar: %d %s %s bei %s" % [id, s.plan.parts[id].label, Worker.NAMES[act], s.plan.parts[id].xform.origin])
		s.players[1].bag[act] = 999
		while s.act(id) == act:
			s.work(1, id, act, 2.0)
	print("%d Arbeitsgänge geprüft, %d Standplätze zuletzt" % [checked, spots.size()])
	print("OK" if bad == 0 else "FEHLER: %d" % bad)
	get_tree().quit(int(bad > 0))


## Alle Stellen, an denen ein Mensch stehen kann, auch drinnen und auf dem Gerüst
func _spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	for ix in range(-13, 14):
		for iz in range(-15, 16):
			for top: float in [2.6, 1.4]:
				var a: Vector3 = game.plan.center + Vector3(ix * 0.4, top, iz * 0.4)
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 3.0, 1))
				if not h or h.normal.y < 0.9:
					continue
				var y: float = h.position.y
				if y > 0.5 and not (y > 1.85 and y < 2.0 and absf(a.x) > 3.1):
					continue          # auf Mauern und Tischen steht niemand
				q.transform = Transform3D(Basis(), Vector3(a.x, y + 0.06 + 0.85, a.z))
				if space.intersect_shape(q, 1).is_empty() and not out.has(Vector3(a.x, y, a.z)):
					out.append(Vector3(a.x, y, a.z))
	return out


func _find(id: int, act: int, spots: Array[Vector3]) -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var v: PartView = game.views[id]
	for s in spots:
		var eye := s + Vector3(0, Player.EYE, 0)
		if eye.distance_to(v.global_position) > Worker.REACH + 2.5:
			continue
		var goals: Array[Vector3] = [v.global_position]
		if v.part.shape == &"gable":
			goals = [v.to_global(Vector3(v.part.size.x * 0.3, v.part.size.y * 0.3, 0))]
		if act == Plan.SAW:
			goals = [v.cut_spot(eye).pos]
		elif act == Plan.SCREW:
			goals = [v.screw_spot().origin]
		for g in goals:
			var dir := (g - eye).normalized()
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * Worker.REACH, 1 | (2 << act)))
			if h and h.collider.has_meta("part") and h.collider.get_meta("part") == id and h.collider.collision_layer == (2 << act):
				return s
	return Vector3.INF
