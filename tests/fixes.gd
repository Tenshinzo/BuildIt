extends "res://tests/play.gd"
## Feststecken, Schrauben an jedem Ende, fallendes Glas, freies Nachsägen und der Abbau des Gerüsts.
## godot --headless --path . -- run=fixes        mit only=stuck, screws, glass, saw oder scaffold nur ein Teil


func _ready() -> void:
	game.guide.enabled = false
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 32
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
	await _wait(0.5)
	for what: String in ["saw", "stuck", "screws", "glass", "scaffold"]:
		if only in ["", what]:
			game._start_over()       # der Teil davor hat das Haus vielleicht schon fertig gebaut
			await _wait(0.3)
			await call("_" + what)
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()
	await get_tree().physics_frame


func _build_to(stage: int) -> void:
	var s: Site = game.site
	while s.stage < stage:
		for q in s.plan.parts:
			if q.stage < stage:
				_finish(q.id)
		await get_tree().process_frame


func _named(label: String) -> Array[int]:
	var out: Array[int] = []
	for q in game.plan.parts:
		if q.label == label:
			out.append(q.id)
	return out


## Einen gesetzten Eckstein und den zweiten Schnitt sägt man auch mit leerer Tasche.
func _saw() -> void:
	var s: Site = game.site
	s.players[1].bag = [9, 0, 0]
	s.players[1].left = [0.0, 0.0, 0.0]
	while s.act(0) == Plan.HAMMER:
		s.work(1, 0, Plan.HAMMER, 1.0)
	check(s.act(0) == Plan.SAW and s.supplied(1, Plan.SAW, 0) and not s.supplied(1, Plan.SAW), "Eckstein gesetzt, Tasche ohne Holz")
	await _put(Vector3(-2.475, 0, -4.6))
	await tap(KEY_2)
	await aim(game.views[0].cut_spot(game.player.cam.global_position).pos)
	check(game.worker.target == 0, "Eckstein ist anvisiert")
	await saw(0)
	check(s.is_done(0) and s.players[1].left[1] == 0.0 and s.players[1].bag[1] == 0, "Ohne Holz fertig gesägt")
	var joist := first(Plan.SAW, "Floor joist")
	if joist >= 0:
		check(s.work(1, joist, Plan.SAW, 1.0) == 0.0, "Der erste Schnitt kostet weiter Holz")


## Wer in einem Teil steht, wenn es fertig wird, kommt frei. Der Knopf findet stabilen Boden.
func _stuck() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var space := p.get_world_3d().direct_space_state
	var tried := 0
	for stage in 3:
		while s.stage == stage:
			var id := -1
			for q in s.plan.parts:
				if s.is_open(q.id):
					id = q.id
					break
			var part: Plan.Part = s.plan.parts[id]
			if part.solid and tried % 9 == 0:
				var at := part.xform.origin
				await _put(Vector3(at.x, maxf(0.0, at.y - 0.8), at.z))
				_finish(id)
				await _wait(0.6)
				var free := not Unstuck.inside(space, p.global_position)
				if not free or p.global_position.distance_to(at) > 5.0:
					check(false, "%s %d: steckt noch bei %s, Teil bei %s" % [part.label, id, p.global_position, at])
			else:
				_finish(id)
			tried += 1
		check(true, "Abschnitt %d: niemand bleibt stecken" % (stage + 1))
		for at: Vector3 in [Vector3(0, 0.3, 0), Vector3(2.4, 1.0, 0), Vector3(-2.4, 2.2, 1.0), Vector3(0, 3.4, 2.9), Vector3(1.2, 4.0, 0.5)]:
			p._asked = -100.0
			var to := Unstuck.solid(space, at)
			check(to.is_finite() and Unstuck._firm(space, to), "Stabiler Boden bei %s: %s" % [at, to])
	await _put(Vector3(20, 0, 20))
	p.unstuck()
	await _wait(1.0)
	check(p.global_position.distance_to(Vector3(20, 0, 20)) < 2.0, "Der Knopf bleibt in der Umgebung: %s" % p.global_position)
	p.unstuck()
	await _wait(1.0)
	check(p.global_position.distance_to(World.DEPOT) < 1.5, "Noch einmal gedrückt geht es ans Lager")
	check(game.gadgets.recall == 0.0, "Der Rückruf bleibt unverbraucht")


## Alle Teile mit Schrauben: an jeder Schraube anfangen, auch zu zweit und mit Mehrfachbits.
func _screws() -> void:
	var s: Site = game.site
	var w: Worker = game.worker
	var p: Player = game.player
	s.join(2)
	var plate := _named("Wall plate")[0]
	while not s.is_open(plate) or s.act(plate) != Plan.SCREW:
		for q in s.plan.parts:
			if q.stage < 2 and q.id != plate:
				_finish(q.id)
		if s.is_open(plate) and s.act(plate) == Plan.SAW:
			s.push(1, plate)
		await get_tree().process_frame
	var n: int = s.plan.parts[plate].screws.size()
	s.players[1].bag = [5, 5, 20]
	s.players[2].bag = [5, 5, 20]
	await tap(KEY_3)
	for i: int in [n - 1, 0]:          # erst das hintere Ende, dann das vordere
		var at := s.screw_at(plate, i)
		p.collision_mask = 0
		p.set_physics_process(false)
		await _wait(0.8)              # Werkzeugwechsel abwarten
		await _put(at + Vector3(1.0, -1.2, 0))
		await aim(at)
		await _wait(0.2)
		check(w.target == plate and w.screw == i and not w.too_far, "Schraube %d ist gemeint (%d)" % [i, w.screw])
		await mouse(true)
		await _wait(0.5)
		check(s.turns(plate)[i] > 0.0, "Und dreht sich")
		await mouse(false)
	var t := s.turns(plate)
	check(t[0] > 0.0 and t[n - 1] > 0.0 and t[1] == 0.0, "Jede Schraube merkt sich ihren Fortschritt")
	var copy := Site.new(s.plan)
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.turns(plate) == t, "Auch im Spielstand")
	s.work(2, plate, Plan.SCREW, 1.0, 0.0, 3)
	check(s.turns(plate)[3] > 0.0 and s.turns(plate)[0] == t[0], "Ein zweiter Spieler dreht an seiner eigenen")
	s._own(1, "dz")
	check(s.block(plate, 1, 5) == Vector2i(4, 2), "Zwei auf einmal: Nachbarn am selben Winkel")
	s.snap_screw(1, plate, 5)
	check(s.turns(plate)[4] == 1.0 and s.turns(plate)[5] == 1.0 and s.turns(plate)[3] < 1.0, "Beide sitzen")
	s._own(1, "dm")
	s.snap_screw(1, plate, 7)
	check(s.is_done(plate), "Magnetfeld: alle auf einmal")
	check(absf(s.done[plate] - s.plan.parts[plate].total()) < 0.001, "Und die Punkte stimmen")
	s.players[1].up.erase("dz")
	s.players[1].up.erase("dm")
	p.collision_mask = 1
	p.set_physics_process(true)
	# Jedes Schraubteil lässt sich an jeder Schraube anfangen und wird fertig
	var bad := 0
	for kind: StringName in [Plan.HOUSE, Plan.BIRDHOUSE]:
		var all := Site.new(Plan.new(kind))
		all.join(1)
		while not all.finished():
			for q in all.plan.parts:
				while all.is_open(q.id) and all.act(q.id) != Plan.SCREW:
					all.push(1, q.id)
				if all.is_open(q.id):
					all.players[1].bag[2] = 20
					for i in range(q.screws.size() - 1, -1, -1):
						for k in 40:
							if all.is_done(q.id) or all.block_done(q.id, 1, i):
								break
							all.work(1, q.id, Plan.SCREW, 0.5, 0.0, i)
					bad += int(not all.is_done(q.id))
	check(bad == 0, "Rückwärts geschraubt wird alles fertig")


func _glass() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var broken := [0]
	s.pane_broken.connect(func(_i: int, _at: Transform3D) -> void: broken[0] += 1)
	for q: Array in [[0.0, 0], [0.8, 0], [6.0, 1], [25.0, 2]]:
		for old: int in s.panes.keys():
			s.panes.erase(old)
			s.pane_changed.emit(old)
		await _put(Vector3(12, q[0], 12))
		p.set_physics_process(false)
		s.pane_take(1)
		await _wait(0.1)
		p.face(p.global_position + Vector3(0, 3, -3))
		await tap(KEY_F)
		check(s.carrying(1) < 0, "Aus %.1f m losgelassen" % q[0])
		if q[0] > 1.0:
			var id: int = s.panes.keys()[0]
			var high: float = game.panes._views[id].global_position.y
			await _wait(0.25)
			var now: float = game.panes._views[id].global_position.y
			check(now < high and s.panes[id].fall > 1.0 and not s.pane_lift(1, id), "Sie fällt sichtbar, von %.2f auf %.2f" % [high, now])
		await _wait(3.0)
		check(broken[0] == q[1], "Zerbrochen: %d" % broken[0])
		if q[1] == 0:
			var pane: Dictionary = s.panes.values()[0]
			check(absf(pane.at.origin.y) < 0.02 and pane.fall == 0.0, "Steht heil am Boden")
		p.set_physics_process(true)
	# Schwebende Scheibe aus einem alten Spielstand
	var d := s.to_dict()
	d.panes = [[1, 0, 14.0, 5.0, 12.0, 0.0]]
	check(s.from_dict(d), "Alter Spielstand mit schwebender Scheibe")
	game._enter(Vector3(12, 0, 14))
	await _wait(3.0)
	check(broken[0] == 2 and s.panes.size() == 1 and s.panes[1].at.origin.y < 0.02 and s.panes[1].fall == 0.0, "Sie ist heil zu Boden gesunken")


func _scaffold() -> void:
	var s: Site = game.site
	var p: Player = game.player
	for old: int in s.panes.keys():      # Scheiben aus dem Teil davor
		s.panes.erase(old)
		s.pane_changed.emit(old)
	await _build_to(2)
	await _wait(0.3)
	check(game.yard._scaffold != null, "Beim Dach steht das Gerüst")
	for id: String in ["ma", "vk", "mz", "ms", "mk"]:
		s._own(1, id)
	await _wait(0.3)
	check(game.gear._lifts.size() == 2, "Mit Aufzügen")
	s.field.place(1, Field.CRATE, Transform3D(Basis(), Vector3(3.67, Field.DECK, 1.0)))
	s.field.set_zip(1, Vector3(-3.67, Field.DECK, 0), Vector3(-12, 0, 0))
	s.pane_take(1)
	s.pane_drop(1, Transform3D(Basis(), Vector3(3.67, Field.DECK, -1.0)))
	await _put(Vector3(-3.67, Field.DECK + 0.02, 1.0))
	await _wait(0.3)
	check(p.global_position.y > 1.8, "Spieler steht auf dem Gerüst")
	s.pane_take(1)
	s.join(2)              # mit Glas in den Händen baut der erste nicht, das macht ein Mitspieler
	for i in 2000:
		for q in s.plan.parts:
			if s.stage < 3 and s.is_open(q.id):
				s.push(2, q.id)
		if s.stage >= 3:
			break
	await _wait(6.0)
	check(game.yard._scaffold == null and game.yard.find_children("*", "StaticBody3D", true, false).all(func(b: Node) -> bool: return not b.has_meta("railing")), "Gerüst ist weg")
	check(game.gear._lifts.is_empty() and s.field.zip.is_empty(), "Aufzüge und Seilrutsche auch")
	check(p.is_on_floor() and p.global_position.y < 0.05 and p.stun <= 0.0 and s.carrying(1) >= 0, "Spieler steht heil unten, das Glas in der Hand: %s" % p.global_position)
	check(s.field.things.values()[0].at.origin.y == 0.0 and s.panes.size() == 2 and s.panes.values()[0].at.origin.y == 0.0, "Kiste und Scheibe stehen am Boden")
	var copy := Site.new(s.plan)
	var d := s.to_dict()
	d.field[0][0][4] = Field.DECK
	check(copy.from_dict(d) and copy.field.things.values()[0].at.origin.y == 0.0, "Auch bei älteren Spielständen")
