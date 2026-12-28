extends "res://tests/play.gd"
## Klettern mit echter Bewegung: auf die Mauer, übers Gerüst auf Balken und Dach, übers Geländer.
## godot --headless --path . -- run=climb


func _ready() -> void:
	game.guide.enabled = false
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 32
	var s: Site = game.site
	var p: Player = game.player
	await _put(Vector3(0.0, 0, 4.6))
	await tap(KEY_2)
	await _wait(2.0)
	await aim(Vector3(0, 0.15, 2.975))
	await _wait(0.3)
	check(game.worker.tool == Plan.SAW, "Ohne Upgrade bleibt die Säge in der Hand")
	s.players[1].up["ta"] = true
	await _wait(0.3)
	check(game.worker.tool == Plan.HAMMER and game.worker.target >= 0, "Auto grip nimmt den Hammer")
	await tap(KEY_3)
	await _wait(0.3)
	check(game.worker.tool == Plan.SCREW, "Selbst gewähltes Werkzeug bleibt kurz")
	await _put(Vector3(0.0, 0, 7.0))
	await aim(Vector3(0, 0.15, 2.975))
	check(game.worker.target < 0 and game.worker.other < 0, "Aus 4 m ist nichts anzuvisieren")
	for q in s.plan.parts:
		if q.stage == 0 or q.label == "Foundation stone":
			_finish(q.id)
	for q in s.plan.parts:
		if q.label == "Wall stone":
			_finish(q.id)
	await _wait(0.3)
	await _put(Vector3(0, 0.0, -5.0))
	await _leap(Vector3(0, 0, -2.9), 1.2)
	check(p.global_position.y > 1.0, "Von außen auf die Mauer, Höhe %.2f" % p.global_position.y)
	await _put(Vector3(-0.8, 0.31, -1.2))
	await _leap(Vector3(-2.4, 0, -1.2), 1.2)
	check(p.global_position.y > 1.4, "Von innen auf die Mauer, Höhe %.2f" % p.global_position.y)
	while s.stage < 2:
		for q in s.plan.parts:
			if q.stage <= 1:
				_finish(q.id)
		await get_tree().process_frame
	await _wait(0.3)
	await _put(Vector3(3.7, 1.95, 0.5))
	await _leap(Vector3(2.4, 0, 0.5), 0.9)
	check(p.global_position.y > 3.1 and absf(p.global_position.x - 2.4) < 0.3, "Vom Gerüst auf den Wandbalken: %s" % p.global_position)
	await walk(Vector3(2.4, 0, -2.0), 0.15)
	check(p.global_position.y > 3.1, "Auf dem Wandbalken laufen: %s" % p.global_position)
	# Geländer: gehen hält auf, springen führt darüber
	await _put(Vector3(3.6, 1.95, 0.0))
	await walk(Vector3(6.0, 0, 0.0), 0.3, 1.5)
	check(p.global_position.y > 1.8, "Geländer hält beim Gehen: %s" % p.global_position)
	await _leap(Vector3(7.0, 0, 0.0), 1.6)
	await _wait(0.8)      # die Taste war noch gedrückt, ein zweiter Sprung darf erst landen
	check(p.global_position.y < 0.1 and p.global_position.x > 4.3, "Über das Geländer gesprungen: %s" % p.global_position)
	check(p.stun <= 0.0, "Vom Gerüst springen tut nicht weh")
	while s.stage < 3:
		for q in s.plan.parts:
			_finish(q.id)
		await get_tree().process_frame
	await _wait(0.3)
	await _put(Vector3(3.6, 1.95, 1.0))
	await _leap(Vector3(0.0, 0, 1.0), 1.0)
	check(p.global_position.y > 2.8, "Vom Gerüst aufs Dach: %s" % p.global_position)
	await walk(Vector3(0.45, 0, 1.0), 0.25, 3.0)
	check(p.global_position.y > 4.5, "Bis zum First laufen: %s" % p.global_position)
	var hurt := [0.0]
	p.crashed.connect(func(h: float) -> void: hurt[0] = h)
	await walk(Vector3(0.5, 0, 6.0), 0.5, 5.0)
	await _wait(1.5)
	check(p.global_position.y < 0.4 and hurt[0] > 2.1, "Vom Dach gefallen, %.1f m, das tut weh: %s" % [hurt[0], p.global_position])
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.stun = 0.0
	game.player.reset_physics_interpolation()
	await _wait(0.2)


## Mit Anlauf auf etwas zu springen
func _leap(to: Vector3, seconds: float) -> void:
	var p: Player = game.player
	var d := to - p.global_position
	p.yaw = atan2(-d.x, -d.z)
	key(KEY_W, true)
	key(KEY_SPACE, true)
	var t := 0.0
	while t < seconds and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() > 0.15:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	key(KEY_W, false)
	key(KEY_SPACE, false)
	await _wait(0.4)
