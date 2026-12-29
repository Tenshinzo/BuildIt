extends "res://tests/gadgets.gd"
## Die Testwelt: Upgrades freischalten, Bogen und Stein sägen, alles fertig und wieder von vorn, Karte.
## Nur aus dem Projektordner: godot --headless --path . -- run=sandbox kind=test


func _ready() -> void:
	var s: Site = game.site
	var p: Player = game.player
	game.guide.enabled = false
	await _wait(0.5)
	check(s.plan.kind == Plan.TEST and s.money >= 100000.0, "Testwelt geladen, %d Teile, %.0f Euro" % [s.plan.parts.size(), s.money])
	var cost := 0.0
	for u in Upgrades.LIST:
		cost += u.price
	check(s.money > cost, "Das Geld reicht für alle Upgrades (%.0f)" % cost)
	await tap(KEY_T)
	check(s.skip > 0.0, "T spult in der Testwelt vor")
	s.skip = 0.0
	await look("testwelt", Vector3(26, 13, 27), Vector3(0, 1, 4))
	await look("testwelt_stahl", Vector3(17, 8.0, 34), Vector3(17, 0.5, 21))
	await look("testwelt_teile", Vector3(13, 4.5, 20), Vector3(13, 0.5, 6))
	# Stein: erst setzen, der Überstand steht dabei schon da
	for q in s.plan.parts:
		if q.material == &"stone" and q.steps.size() == 2:
			check(first(Plan.SAW, q.label) < 0 or s.act(q.id) == Plan.HAMMER, "%s will erst den Hammer" % q.label)
			if q.label == "Stone slab":
				s.done[q.id] = q.steps[0].pts * 0.99
				game.views[q.id].refresh()
	await look("stein_gesetzt", Vector3(10.5, 1.9, 5.2), Vector3(10.5, 0.6, 2.8))
	for q in s.plan.parts:
		if q.material == &"stone" and q.steps.size() == 2:
			s.done[q.id] = q.steps[0].pts
			game.views[q.id].refresh()
	# Bogen sägen
	s._own(1, "s4")
	s._own(1, "s3")
	for id: String in ["Arch", "Stone arch"]:
		var a := first(Plan.SAW, id)
		await _put(s.plan.parts[a].xform.origin * Vector3(1, 0, 1) + Vector3(0, 0, 1.5))
		s.players[1].bag[Plan.SAW] = 9
		await tap(KEY_2)
		await _wait(0.8)
		await aim(game.views[a].cut_spot(p.cam.global_position).pos)
		check(game.worker.target == a, "%s ist anvisiert" % id)
		await mouse(true)
		for i in 40:
			game.player.face(game.worker.cut.pos if game.worker.cut else game.views[a].global_position)
			await get_tree().process_frame
		await shot("bogen" if id == "Arch" else "steinbogen")
		await mouse(false)
		await saw(a)
		check(s.is_done(a), "%s gesägt" % id)
		for i in 3:
			await look("gegenstueck_%s_%d" % [id.right(5).strip_edges(), i], s.plan.parts[a].xform.origin + Vector3(1.6, 0.9, 2.0), s.plan.parts[a].xform.origin)
			await _wait(0.25)
	# Schwerer Balken: der zweite Schnitt braucht einen neuen Druck
	var heavy := first(Plan.SAW, "Beam")
	var hv: PartView = game.views[heavy]
	s.done[heavy] = s.plan.parts[heavy].steps[0].pts * 0.9
	hv.refresh()
	await _put(s.plan.parts[heavy].xform.origin * Vector3(1, 0, 1) + Vector3(0, 0, 1.4))
	s.players[1].bag[Plan.SAW] = 30
	await aim(hv.cut_spot(p.cam.global_position).pos)
	await mouse(true)
	for i in 400:
		if s.step(heavy) == 1:
			break
		game.player.face(hv.cut_spot(p.cam.global_position).pos)
		await get_tree().process_frame
	check(s.step(heavy) == 1, "Erster Schnitt am schweren Balken")
	await aim(hv.cut_spot(p.cam.global_position).pos)
	var stand: float = s.done[heavy]
	await _wait(0.4)
	check(s.done[heavy] == stand and game.worker.target == heavy, "Zweiter Schnitt läuft nicht von allein weiter")
	await shot("zweiter_schnitt")
	await mouse(false)
	await saw(heavy)
	check(s.step(heavy) == 2, "Nach dem zweiten Schnitt kommen die Schrauben")
	# Sägeblätter
	var arch := first(Plan.SAW, "Arch")
	var slab := first(Plan.SAW, "Stone slab")
	var stone_arch := first(Plan.SAW, "Stone arch")
	var beam := first(Plan.SAW, "Beam")
	check(is_equal_approx(s._blade(1, arch), 1.0) and is_equal_approx(s._blade(1, slab), 1.0), "Ohne Sägeblatt normales Tempo")
	await own("sb sd")
	check(is_equal_approx(s._blade(1, arch), 1.4) and is_equal_approx(s._blade(1, slab), 2.5) and is_equal_approx(s._blade(1, stone_arch), 3.5) and is_equal_approx(s._blade(1, beam), 1.0), "Kurvenblatt und Diamantblatt wirken")
	await _karte()
	# Alle Upgrades auf einmal, dazu Aufzug und Robos
	game.menu.unlock.emit()
	await _wait(1.0)
	check(Upgrades.LIST.all(func(u: Dictionary) -> bool: return s.has(1, u.id)), "Alle Upgrades freigeschaltet")
	check(s.field.lift_ready() and s.field.bots.size() > 0, "Aufzug und Robos sind da")
	for i in 40:
		if s.field.bots.values().any(func(b: Dictionary) -> bool: return b.state == Field.WORK):
			break
		await _wait(1.0)
	check(s.field.bots.values().any(func(b: Dictionary) -> bool: return b.state == Field.WORK), "Robos finden Arbeit")
	check(s.field.set_crane(1, Transform3D(Basis(), Vector3(25, 3.0, 20))), "Kran reicht bis zur hohen Plattform")
	await look("testwelt_voll", Vector3(24, 10, 26), Vector3(4, 1, 6))
	await _jumps()
	# Alles fertig, dann von vorn
	for i in 6:
		for q in s.plan.parts:
			_finish(q.id)
		await get_tree().process_frame
	check(s.finished(), "Alles lässt sich fertig bauen")
	await _wait(12.0)
	check(game.board.visible and s.finished(), "Die Tafel wartet, bis man sie schließt")
	game.board.closed.emit()
	await _wait(1.0)
	check(not s.finished() and s.stage == 0 and s.has(1, "sb"), "Danach fängt es von vorn an, Upgrades bleiben")
	var again := first(Plan.SAW, "Arch")
	check(again >= 0 and game.views[again]._extra != null, "Bogen ist wieder offen")
	check(game.net.world_id == "" , "Die Testwelt wird nicht gespeichert")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


## Einen Robo beim Sprung auf eine Plattform beobachten
func _jumps() -> void:
	var f: Field = game.site.field
	var key: String = f.bots.keys()[0]
	var b: Dictionary = f.bots[key]
	f.tick(0.0)
	b.act = 0
	b.load = 100.0
	for q in game.site.plan.parts:
		if q.label == "Stone" and q.high == 1 and game.site.is_open(q.id):
			b.part = q.id
	var goal := f.spot(game.site.plan.parts[b.part])
	b.path = f.route(Vector3(goal.x + 3.0, 0, goal.z + 5.0), goal)
	b.state = Field.GO
	b.t = 0.0
	var air := 0.0
	var low := 0.0
	var worst := 0.0
	var shown := 0
	var r: Robot = game.gear._bots[key].robot
	r.global_position = b.path[0]
	while b.state == Field.GO:
		await get_tree().process_frame
		var d := get_process_delta_time()
		if r.grounded:
			low += d
		else:
			air += d
			if shown < 2 and air > 0.25 + shown * 0.5:
				shown += 1
				await look("sprung_%d" % shown, Vector3(goal.x + 6.0, 2.5, goal.z + 6.0), Vector3(goal.x, 2.0, goal.z + 2.0))
		worst = maxf(worst, r.global_position.distance_to(Field.along(b.path, b.t * Field.BOT_SPEED)[0]))
	check(air > 0.4 and air < 3.0 and low > 0.8, "Robo läuft %.1f s und springt %.1f s" % [low, air])
	await _wait(0.3)
	check(r.grounded and absf(r.global_position.y - goal.y) < 0.1, "Und steht oben auf der Plattform")
