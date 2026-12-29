extends "res://tests/climb.gd"
## Zwischensequenz, bestellen, warten, abholen, tragen und hinstellen, alles über echte Tasten.
## godot --headless --path . -- run=train kind=station


func _raise(want: Callable) -> void:
	var s: Site = game.site
	for p in s.plan.parts:
		if want.call(p):
			s.done[p.id] = p.total()
	s._check_stage()
	for v: PartView in game.views:
		v.refresh()


func _wheel(b: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func _ready() -> void:
	game.guide.enabled = false
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 32
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field.freight
	var arrival: Arrival = game.arrival
	s.money = 100000
	_raise(func(q: Plan.Part) -> bool: return q.stage < 2)
	await _put(Station.TO * Vector3(20, Station.TOP + 0.1, 3))
	await _wait(0.5)
	_raise(func(q: Plan.Part) -> bool: return q.stage < 3)
	await _wait(1.0)
	check(arrival.running and not p.active and not game.hud.visible and arrival._cam.current, "Zwischensequenz läuft")
	check(game.railway._trains.has(-1), "Zug fährt ein")
	await key_tap(KEY_W)
	check(arrival.running, "andere Tasten stören nicht")
	await key_tap(KEY_SPACE)
	await _wait(0.2)
	check(not arrival.running and p.active and game.hud.visible and p.cam.current and game.worker.visible, "übersprungen, alles wie vorher")
	await _wait(3.0)
	arrival.play(&"arrival")
	await _wait(22.5)
	check(not arrival.running and p.active, "endet von selbst")
	await _wait(16.0)
	check(not game.railway._trains.has(-1), "Zug ist wieder weg")

	# Bestellen
	var at := Freight.spot_at(s.plan, 5)
	var front := at.origin + (Station.TO * Vector3(-7, Station.TOP, 17) - at.origin).normalized() * 2.0
	await _put(front)
	await aim(at.origin + Vector3.UP * 0.4)
	await _wait(0.3)
	check(game.worker.use.get("spot", -1) == 5, "Platzhalter angesehen: %s" % game.worker.use)
	check("Order" in game.hud._hint(), "Anzeige: %s" % game.hud._hint())
	var was: int = game.railway.choice(5)
	var tool: int = game.worker.tool
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(game.railway.choice(5) != was and game.worker.tool == tool, "Mausrad blättert")
	await key_tap(KEY_F)
	check(f.at_spot(5) >= 0 and f.trains.has(0), "bestellt, der Zug kommt")
	print(game.hud._hint())

	# Auf dem Gleis stehen
	await _put(Station.TO * Vector3(20, 0.7, 8))
	await _wait(14.0)
	var q := Station.TO.affine_inverse() * p.global_position
	check(q.z < 5.8 and q.y > 0.4 and p.stun <= 0.0, "vom Gleis gestellt: %s" % q)
	await _wait(3.0)
	check(f.trains[0].t == Freight.ARRIVE, "Zug wartet")

	# Abholen
	var id := f.at_spot(5)
	await _put(Freight.beside(0).origin)
	await aim(game.railway._pieces[id].node.global_position + Vector3.UP * 0.4)
	await _wait(0.3)
	check(game.worker.use.get("deco", -1) == id, "Stück auf dem Wagen angesehen: %s" % game.worker.use)
	print(game.hud._hint())
	await key_tap(KEY_F)
	await _wait(0.3)
	check(f.carried(p.pid) == id and p.bearing, "in den Händen")
	await right()
	await _wait(0.2)
	check(f.carried(p.pid) < 0 and f.pieces[id].at.origin.distance_to(p.global_position) < 5.0, "abgestellt")
	await aim(f.pieces[id].at.origin + Vector3.UP * 0.3)
	await click()
	await _wait(0.3)
	check(f.carried(p.pid) == id, "mit der Maus wieder genommen")
	# Zu Fuß in den Saal
	for w: Vector3 in [Vector3(9.6, 0, 4.9), Vector3(4, 0, 4.9), Vector3(4, 0, 17), Vector3(-3.5, 0, 17)]:
		check(await walk(Station.TO * w, 0.5, 20.0), "Weg %s" % w)
	await _put(front)
	await aim(at.origin + Vector3.UP * 0.4)
	await _wait(0.3)
	print(game.hud._hint())
	await key_tap(KEY_F)
	await _wait(0.3)
	check(f.pieces[id].state == Freight.PLACED and not p.bearing, "steht am Platz")
	check(game.railway._pieces[id].solid, "und ist fest")
	await _wait(14.0)
	check(f.trains.is_empty() and game.railway._trains.is_empty(), "Zug ist abgefahren")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


func key_tap(k: Key) -> void:
	await tap(k)
