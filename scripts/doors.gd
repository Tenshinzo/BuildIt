class_name Doors
extends Node
## Bewegt die Flügel der beiden Bahnhofstore. Gebaut werden sie offen, an der Wand liegend. Ob sie zu sind, steht in Field.doors.

const TIME := 1.3

var game: Node
var _plan: Plan
var _gates: Array[Dictionary] = []      ## {leaves: [PartView, Achse, Richtung], posts, shut: 0 offen bis 1 zu, ready, firm: man stößt an}


func _physics_process(delta: float) -> void:
	if game.site.plan != _plan or not _gates.is_empty() and not is_instance_valid(_gates[0].leaves[0][0]):
		_find()
	for nr in _gates.size():
		var g: Dictionary = _gates[nr]
		if not g.ready:
			g.ready = g.leaves.all(func(q: Array) -> bool: return q[0].done())
			if not g.ready:
				continue
			for q: Array in g.leaves:
				q[0]._body.set_meta("door", nr)
			for v: PartView in g.posts:
				v._body.set_meta("door", nr)
			g.shut = float(game.site.field.doors[nr])
			_turn(g)
		var goal := float(game.site.field.doors[nr])
		if g.shut != goal:
			g.shut = move_toward(g.shut, goal, delta / TIME)
			_turn(g)
		# Solange sich ein Flügel bewegt, stößt man nicht an. Steht noch jemand in der Tür, wird sie erst fest, wenn der Weg frei ist.
		g.firm = g.shut == goal and (g.firm or goal == 0.0 or not _inside(nr))
		for q: Array in g.leaves:
			q[0]._body.collision_layer = 1 if g.firm else Yard.USE_LAYER


func _find() -> void:
	_plan = game.site.plan
	_gates.clear()
	if _plan.kind != Plan.STATION or game.views.size() != _plan.parts.size():
		return
	for nr in 2:
		_gates.append({"leaves": [], "posts": [], "shut": 0.0, "ready": false, "firm": false})
	for p in _plan.parts:
		if p.label in ["Door leaf", "Portal post"]:
			var q := Station.TO.affine_inverse() * p.xform.origin
			var g := _gates[int(q.x < -7.0)]
			if p.label == "Portal post":
				g.posts.append(game.views[p.id])
			else:                    # welche Drehung führt durch den Saal statt durch die Mauer?
				var inward := Station.TO.basis * Vector3(-1.0 if q.x > -7.0 else 1.0, 0, 0)
				g.leaves.append([game.views[p.id], Station.hinge(p), 1.0 if (Basis(Vector3.UP, 0.5) * p.xform.basis.x).dot(inward) > 0.0 else -1.0])


func _turn(g: Dictionary) -> void:
	for q: Array in g.leaves:
		var v: PartView = q[0]
		var turn := Basis(Vector3.UP, q[2] * PI * smoothstep(0.0, 1.0, g.shut))
		v.transform = Transform3D(turn * v.part.xform.basis, q[1] + turn * (v.part.xform.origin - q[1]))


func _inside(nr: int) -> bool:
	var q: Vector3 = Station.TO.affine_inverse() * game.player.global_position
	return absf(q.x - [-0.56, -13.44][nr]) < 0.45 and absf(q.z - 17.0) < 1.9 and q.y < 4.0
