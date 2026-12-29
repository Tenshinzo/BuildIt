extends "res://tests/play.gd"
## Glas mit echten Tasten: aus dem Gestell nehmen, abstellen, aufheben, einsetzen, fallen lassen.
## godot --headless --path . -- run=glass        mit "shot" auch Bilder


func _ready() -> void:
	game.guide.enabled = "shot" not in OS.get_cmdline_user_args()
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 32
	var s: Site = game.site
	var p: Player = game.player
	var w: Worker = game.worker
	var table: PartView = game.views.filter(func(v: PartView) -> bool: return v.part.label.to_lower().begins_with("table"))[0]
	check(not table.visible, "Der Tisch ist am Anfang noch nicht zu sehen")
	while s.stage < 3:
		for q in s.plan.parts:
			if q.stage < 3:
				_finish(q.id)
		await get_tree().process_frame
	check(table.visible, "Jetzt ist der Tisch zu sehen")
	for q in s.plan.parts:
		if q.label == "Window frame":
			_finish(q.id)
	var slot := first(Plan.PLACE)
	check(slot >= 0, "Rahmen wartet auf Glas")
	var rack := World.DEPOT + Vector3(-2.7, 0.9, 3.0)
	await _put(World.DEPOT + Vector3(-1.0, 0, 3.0))
	await aim(rack)
	await _shot("glass_rack")
	check(w.use.has("rack"), "Gestell ist anvisiert")
	await tap(KEY_F)
	check(s.carrying(1) >= 0, "Scheibe in den Händen")
	await aim(World.DEPOT + Vector3(0, 0, 0.5))
	await _shot("glass_carry")
	await tap(KEY_F)
	check(s.carrying(1) < 0 and s.panes.size() == 1, "Abgestellt")
	var id: int = s.panes.keys()[0]
	await _wait(0.3)
	await aim(s.panes[id].at.origin + Vector3(0, 0.9, 0))
	await _shot("glass_down")
	check(w.use.get("pane", -1) == id, "Abgestellte Scheibe ist anvisiert")
	await tap(KEY_F)
	check(s.carrying(1) == id, "Wieder aufgehoben")
	check(await walk(Vector3(0, 0, 5.5), 0.35, 20.0) and await walk(Vector3(0.0, 0, -1.0)), "Durch die Tür getragen")
	check(s.carrying(1) == id, "Die Türschwelle hält das Glas aus")
	await aim(game.views[slot].global_position)
	await _shot("glass_slot")
	check(w.use.get("slot", -1) == slot, "Fenster ist anvisiert")
	await tap(KEY_F)
	check(s.act(slot) == Plan.SCREW and s.panes.is_empty(), "Eingesetzt")
	await _shot("glass_in")
	s.pane_take(1)
	await _put(Vector3(7.0, 0.05, 0.0))
	var broken := [0]
	s.pane_broken.connect(func(_i: int, _at: Transform3D) -> void: broken[0] += 1)
	var loud := [0]
	game.panes.child_entered_tree.connect(func(n: Node) -> void: loud[0] += int(n is AudioStreamPlayer3D))
	await _put(Vector3(7.0, 2.0, 0.0))
	await _wait(1.0)
	check(broken[0] == 1 and s.carrying(1) < 0, "Beim Sturz zerbrochen")
	check(loud[0] == 1, "Es klirrt genau einmal")
	check(game.views[slot]._solid.visible, "Eingesetztes Glas ist sichtbar")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


func _shot(name: String) -> void:
	if "shot" not in OS.get_cmdline_user_args():
		return
	await _wait(1.0)
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/%s.jpg" % name, 0.9)


func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()
	await _wait(0.2)
