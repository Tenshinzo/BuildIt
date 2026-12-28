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
	await look("testwelt", Vector3(26, 13, 27), Vector3(0, 1, 4))
	await look("testwelt_teile", Vector3(13, 4.5, 20), Vector3(13, 0.5, 6))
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
	# Sägeblätter
	var arch := first(Plan.SAW, "Arch")
	var slab := first(Plan.SAW, "Stone slab")
	var stone_arch := first(Plan.SAW, "Stone arch")
	var beam := first(Plan.SAW, "Beam")
	check(is_equal_approx(s._blade(1, arch), 1.0) and is_equal_approx(s._blade(1, slab), 1.0), "Ohne Sägeblatt normales Tempo")
	await own("sb sd")
	check(is_equal_approx(s._blade(1, arch), 1.4) and is_equal_approx(s._blade(1, slab), 1.5) and is_equal_approx(s._blade(1, stone_arch), 2.1) and is_equal_approx(s._blade(1, beam), 1.0), "Kurvenblatt und Diamantblatt wirken")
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
	await look("testwelt_voll", Vector3(24, 10, 26), Vector3(4, 1, 6))
	# Alles fertig, dann von vorn
	for i in 6:
		for q in s.plan.parts:
			_finish(q.id)
		await get_tree().process_frame
	check(s.finished(), "Alles lässt sich fertig bauen")
	await _wait(12.0)
	check(not s.finished() and s.stage == 0 and s.has(1, "sb"), "Nach zehn Sekunden fängt es von vorn an, Upgrades bleiben")
	var again := first(Plan.SAW, "Arch")
	check(again >= 0 and game.views[again]._extra != null, "Bogen ist wieder offen")
	check(game.net.world_id == "" , "Die Testwelt wird nicht gespeichert")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))
