extends Node
## Ist jedes Bauteil zu Fuß erreichbar? Baut das Haus der Reihe nach und sucht für jeden Arbeitsgang
## einen Standplatz, von dem aus das Fadenkreuz die Stelle trifft.
## godot --headless --path . -- run=reach        mit kind=birdhouse für die Tutorial-Welt
## Mit kind=station der Bahnhof: Er ist groß und besteht aus gleichen Stücken, deshalb zählt nur jedes dritte Teil
## und nur die Umgebung des Teils. Mit "all" jedes Teil.

var game: Node
var shape := CylinderShape3D.new()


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
	var wide: bool = s.plan.kind == Plan.STATION
	var every := 3 if wide and not "all" in OS.get_cmdline_user_args() else 1
	var share: PackedFloat64Array = [0, 1]
	var labels := PackedStringArray()
	var only := 0                  # from=1100 baut bis dorthin ohne Prüfung
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			only = int(a.trim_prefix("from="))
		if a.begins_with("share="):      # share=0/3: jedes dritte Teil, so laufen mehrere Durchgänge gleichzeitig
			share = a.trim_prefix("share=").split_floats("/")
		if a.begins_with("labels="):     # labels=Door leaf,Fanlight: nur diese Teile
			labels = a.trim_prefix("labels=").split(",")
	var turn := 0
	var was := -1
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
		var mine: bool = id % every == 0 and id >= only and (labels.is_empty() or s.plan.parts[id].label in labels)
		turn += int(mine and id != was)          # alle Arbeitsgänge eines Teils gehören zum selben Durchgang
		was = id
		if not mine or turn % int(share[1]) != int(share[0]):
			while not s.is_done(id):
				s.push(1, id)
			continue
		await get_tree().physics_frame
		await get_tree().physics_frame
		if wide and s.stage in [2, Station.STEEL] and not high:
			high = true
			for i in 20:             # Gerüst steht erst nach dem Abschluss
				await get_tree().physics_frame
			if not _climb():
				bad += 1
		if wide and high and s.stage not in [2, Station.STEEL]:           # das Gerüst ist wieder weg, danach kommen erst die übrigen Gleise
			for i in 20:
				await get_tree().physics_frame
			high = false
			layout = -1
		if wide and s.stage == Interior.STAGE:       # die ganze Halle, vom Platz hinter dem Gebäude aus
			middle = Station.TO * Vector3(-7.5, 0, 17)
			across = Rect2i(-30, -64, 61, 129)
			if layout < 0 or checked % 10 == 0:
				layout = s.stage
				spots = _spots()
		elif wide:
			var c: Vector3 = s.plan.parts[id].xform.origin
			if s.plan.parts[id].label == "Purlin":       # so lang, dass man am Ende arbeitet
				c = s.plan.parts[id].xform * s.plan.parts[id].plates[0][0].origin
			middle = Vector3(c.x, 0, c.z)
			across = Rect2i(-26, -9, 53, 19) if high else Rect2i(-12, -14, 25, 29)
			var canopy: bool = s.plan.parts[id].label.begins_with("Canopy")
			if canopy:                   # vom Bahnsteig über den Treppenturm auf das Dach
				high = false
				across = Rect2i(-72, -11, 145, 23)
			spots = _spots()
			high = high or canopy
		elif layout < 0 or checked % 8 == 0 or s.stage != layout:
			layout = s.stage
			spots = _spots()
		var act := s.act(id)
		var missed := _missed(id, act)
		if missed:
			bad += 1
			print("nicht anzuvisieren: %d %s %s: %s" % [id, s.plan.parts[id].label, (Worker.NAMES + ["Glass", "Weld"])[act], missed])
		var from := _find(id, act, spots)
		checked += 1
		if from == Vector3.INF:
			bad += 1
			var near := INF
			for q in spots:
				near = minf(near, (q + Vector3(0, Player.EYE, 0)).distance_to(game.views[id].screw_spot().origin if act == Plan.SCREW else (game.views[id].cut_spot(q).pos if act == Plan.SAW else game.views[id].global_position)))
			print("unerreichbar: %d %s %s bei %s, nächster Platz %.2f m" % [id, s.plan.parts[id].label, (Worker.NAMES + ["Glass", "Weld"])[act], s.plan.parts[id].xform.origin, near])
		while s.act(id) == act:
			s.push(1, id)
	print("%d Arbeitsgänge geprüft, %d Standplätze zuletzt" % [checked, spots.size()])
	print("OK" if bad == 0 else "FEHLER: %d" % bad)
	get_tree().quit(int(bad > 0))


var high := false            ## am Empfangsgebäude, mit Gerüst
var stairs := false

## Kommt man vom Boden aus über die Treppe auf alle drei Ebenen?
func _climb() -> bool:
	stairs = true
	middle = Station.TO * Vector3(-6.5, 0, -3.6)
	across = Rect2i(-34, -6, 69, 12)
	var all := _spots()
	stairs = false
	for y in Station.DECKS:
		if not all.any(func(at: Vector3) -> bool: return absf(at.y - y) < 0.03):
			print("Treppe führt nicht auf %.1f m" % y)
			return false
	return true


const CELL := 0.3
var middle := Vector3.INF                        ## um diesen Ort wird gesucht
var across := Rect2i(-20, -20, 56, 45)           ## so viele Zellen, rechts vom Haus steht der Unterstand
const CLIMB := 1.7        ## Sprung und Griff nach der Kante, etwas knapper als in player.gd

## Alle Stellen, an die man ohne Upgrades kommt: zu Fuß, über Treppen und durch Hochziehen an Kanten.
## Von einem Platz vor dem Bau aus breitet sich die Suche aus.
func _spots() -> Array[Vector3]:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	var cells := {}
	if middle == Vector3.INF:
		middle = game.plan.center
	for ix in range(across.position.x, across.end.x):
		for iz in range(across.position.y, across.end.y):
			var a: Vector3 = middle + Vector3(ix * CELL, 16.0 if high else 7.0, iz * CELL)
			var here: Array[Vector3] = []
			while a.y > 0.0 and here.size() < (8 if high else 4):
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, Vector3(a.x, -0.5, a.z), 1))
				if not h:
					break
				var at: Vector3 = h.position
				a.y = at.y - 0.06
				if h.normal.y < 0.7:
					continue
				q.transform = Transform3D(Basis(), at + Vector3.UP * (0.12 + 0.85 + 0.27 * sqrt(1.0 - h.normal.y * h.normal.y) / h.normal.y))
				if space.intersect_shape(q, 1).is_empty():
					here.append(at)
			cells[Vector2i(ix, iz)] = here
	var first := Vector2i(0, 22)
	if across.size.y < 40:           # am Bahnhof ein freier Platz am Boden, der liegt überall am Rand der Bahnsteige
		for k: Vector2i in cells:
			if not cells[k].is_empty() and cells[k][0].y < 0.1:
				first = k
				break
	var out: Array[Vector3] = []
	var seen := {}
	var todo: Array = [[first, 0]]
	if high and not stairs:          # auf jede Ebene des Gerüsts führt die Treppe, das prüft _climb()
		todo.clear()
		for k: Vector2i in cells:
			for i in cells[k].size():
				var at: Vector3 = cells[k][i]
				if at.y < 0.1 or Station.on_scaffold(at) and Station.DECKS.any(func(y: float) -> bool: return absf(at.y - y) < 0.03):
					todo.append([k, i])
	if across.size.y < 40 and not high:           # Boden und Bahnsteige sind über den Vorplatz und die Stufen verbunden
		todo.clear()
		for k: Vector2i in cells:
			for i in cells[k].size():
				if cells[k][i].y < Station.HIGH + 0.03:
					todo.append([k, i])
	for k: Array in todo:
		seen[k] = true
	while not todo.is_empty():
		var now: Array = todo.pop_back()
		var from: Vector3 = cells[now[0]][now[1]]
		out.append(from)
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var c: Vector2i = now[0] + Vector2i(dx, dz)
				if not cells.has(c) or dx * dx + dz * dz > 9:
					continue
				for k in cells[c].size():
					var key := [c, k]
					if seen.has(key):
						continue
					var to: Vector3 = cells[c][k]
					var up := to.y - from.y
					if up > CLIMB or (absi(dx) + absi(dz) > 2 and up < 0.3) or not _free(space, from, to):
						continue
					seen[key] = true
					todo.append(key)
	return out


func _free(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var top := maxf(from.y, to.y)
	for h: float in [0.35, 0.9, 1.6]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(from.x, top + h, from.z), Vector3(to.x, top + h, to.z), 1)):
			return false
	return true


## Was man vom Arbeitsgang sieht, muss auch als Ziel zählen: Schrauben, Beschläge, Schnittlinie und Überstand,
## auch wenn sie über das Teil hinausragen. Gibt die Stellen zurück, an denen der Blick ins Leere geht.
func _missed(id: int, act: int) -> String:
	var v: PartView = game.views[id]
	var goals := {}             # Name -> [Ort, Blickseite] in lokalen Koordinaten
	var step: int = game.site.step(id)
	if act == Plan.SCREW:
		for i in v.part.screws.size():
			var x: Transform3D = v.part.screws[i]
			for d: Vector3 in [Vector3.ZERO, Vector3(0.011, 0, 0), Vector3(-0.011, 0, 0), Vector3(0, 0, 0.011), Vector3(0, 0, -0.011)]:
				goals["Schraube %d %s" % [i, d]] = [x * (d + Vector3(0, 0.034, 0)), x.basis.y, x.basis.x]
		for q in v.part.plates:
			for e: float in [-0.48, 0.48]:
				goals["Beschlag %s" % e] = [q[0] * Vector3(q[1].x * e, 0, 0), q[0].basis.y, q[0].basis.x]
	elif act == Plan.SAW and v.part.cut_of(step).mode != &"cross":
		for i in 11:
			var z := v._on_line(v.part.cut_of(step), i / 10.0)
			var n: Vector3 = Vector3.BACK if v.part.shape in [&"arch", &"door", &"frame", &"birdfront", &"birdback"] else v.part.cut_of(step).get("face", Vector3.UP)
			goals["Linie %d" % i] = [z, n, n.cross(v.cut_axis(v.part.cut_of(step)))]
	for i in range(step, v.part.steps.size()):
		var cut := v.part.cut_of(i)
		if cut and cut.mode == &"cross":
			var side: Vector3 = Vector3.UP if absf(cut.dir.y) < 0.5 else Vector3.BACK
			var end: Vector3 = cut.dir * (v.part.size * 0.5).dot(cut.dir.abs())
			for e: float in [0.0, 0.5, 0.95]:
				goals["Überstand %d %s" % [i, e]] = [end + cut.dir * cut.stub * e, side, side.cross(cut.dir)]
	var out := PackedStringArray()
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for g: String in goals:
		var at := v.to_global(goals[g][0])
		for lean: float in [-0.6, 0.0, 0.6]:
			var way: Vector3 = (v.global_basis * (goals[g][1] + goals[g][2] * lean)).normalized()
			var ray := PhysicsRayQueryParameters3D.create(at + way * 0.25, at - way * 0.05, 2 << act)
			ray.hit_from_inside = true         # die Bank hat eine Lehne, der Zielkasten reicht über die Sitzfläche hinaus
			var h := space.intersect_ray(ray)
			if not h:
				out.append(g)
				break
	return ", ".join(out)


func _find(id: int, act: int, spots: Array[Vector3]) -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var v: PartView = game.views[id]
	if act == Plan.WELD:            # jede Naht braucht einen Platz, der nah genug und auf der richtigen Seite ist
		var found := Vector3.INF
		for i in v.part.seams.size():
			found = Vector3.INF
			for s in spots:
				var eye := s + Vector3(0, Player.EYE, 0)
				var a := v.to_global(v.part.seams[i].a)
				var b := v.to_global(v.part.seams[i].b)
				if maxf(eye.distance_to(a), eye.distance_to(b)) < Worker.HOLD and v.aim_seam(eye, (a - eye).normalized(), i).seam == i:
					found = s
					break
			if found == Vector3.INF:
				print("Naht %d" % i)
				return found
		return found
	for s in spots:
		var eye := s + Vector3(0, Player.EYE, 0)
		if eye.distance_to(v.global_position) > Worker.REACH + maxf(2.5, v.part.size.length() * 0.5):
			continue
		var goals: Array[Vector3] = [v.global_position]
		if v.part.shape in [&"gable", &"gablewall"]:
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
