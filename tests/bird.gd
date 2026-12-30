extends "res://tests/play.gd"
## Der Testspieler baut das ganze Vogelhaus mit echten Tasten und Mausklicks, bis der Vogel einzieht.
## godot --headless --path . -- run=bird kind=birdhouse


func _ready() -> void:
	game.menu.tips = true
	game._settings()
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Engine.max_physics_steps_per_frame = 32
	await _wait(1.0)
	await _build()
	print("Tutorial gezeigt: ", ", ".join(tips))
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


## Um das Vogelhaus herum zu einem Winkel gehen, 0 ist vorn
func _around(angle: float) -> void:
	var c: Vector3 = game.plan.center
	for i in 12:
		var d: Vector3 = game.player.global_position - c
		var now := atan2(d.x, d.z)
		var rest := angle_difference(now, angle)
		if absf(rest) < 0.12 and absf(Vector2(d.x, d.z).length() - 1.5) < 0.4:
			return
		now += clampf(rest, -0.7, 0.7)
		if not await walk(c + Vector3(sin(now), 0, cos(now)) * 1.5, 0.2, 5.0):
			return


## Das erste Upgrade mit echten Klicks kaufen, während nebenher ständig Geld hereinkommt
func _bench() -> void:
	check(game.beacons.lit() == ["Workbench"], "Die Werkbank leuchtet")
	var s: Site = game.site
	var shop: Shop = game.shop
	game._capture(false)
	shop.open()
	await _wait(0.2)
	await _slow_click(shop._sides["Moving"].button)
	check(shop._group == "Moving", "Reiter wechselt beim ersten Klick, obwohl Geld hereinkommt")
	await _wait(0.2)
	var had := s.money
	await _slow_click(shop._rows["m0"].buy)
	check(s.has(1, "m0") and absf(had + 0.4 - 30.0 - s.money) < 0.01, "Kauft beim ersten Klick, genau einmal")
	await _slow_click(shop._rows["m0"].buy)
	check(absf(had + 0.8 - 30.0 - s.money) < 0.01, "Noch ein Klick kauft nicht noch einmal")
	shop.closed.emit()
	await _wait(0.2)


## Drücken und Loslassen mit Bildern dazwischen, in denen sich das Geld ändert
func _slow_click(b: Button) -> void:
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down: bool in [true, false]:
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		get_viewport().push_input(move, true)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		if down:
			for i in 4:
				game.site.money += 0.1
				game.site.money_changed.emit(game.site.money)
				await get_tree().process_frame


func _build() -> void:
	var s: Site = game.site
	var w: Worker = game.worker
	var p: Player = game.player
	var c: Vector3 = game.plan.center
	check(game.plan.kind == Plan.BIRDHOUSE, "Tutorial-Welt geladen")
	check(await walk(Vector3(0.2, 0, 23.0)), "Weg zum Lager")
	await _wait(5.0)
	check(game.guide.current() == "supply" and game.beacons.lit().size() == 3, "Alle drei Haufen leuchten: %s" % [game.beacons.lit()])
	await fill(0, 10)
	check(game.beacons.lit() == ["Wood", "Screws"], "Der erste ist aus: %s" % [game.beacons.lit()])
	for m in [1, 2]:
		await fill(m, 10)
	await _wait(3.0)
	check(game.beacons.lit() == ["Birdhouse"], "Jetzt leuchtet das Vogelhaus: %s" % [game.beacons.lit()])
	check(await walk(Vector3(0.0, 0, 15.2), 0.35, 20.0), "Weg zum Vogelhaus")
	var turn := 0
	while not s.finished() and turn < 80:
		turn += 1
		if game.guide.current() == "bench" and not s.has(1, "m0"):
			await _bench()
		if game.guide.current() == "lamp" and not game.guide._check.visible:
			await _wait(4.0)
			check(game.world.sun.light_energy < 1.0, "Beim Lampenschritt wird es dunkel")
			await tap(KEY_E)
			check(p.lamp.visible, "Stirnlampe an")
			await _wait(0.5)
			await tap(KEY_E)
			await _wait(6.0)
			check(not p.lamp.visible and tips.has("lamp") and game.world.sun.light_energy > 2.0, "Lampe aus, es ist wieder Tag")
		if game.guide.current() == "radio" and not game.guide._check.visible:
			key(KEY_Q, true)
			await _wait(1.0)
			check(p.on_air, "Walkie-Talkie geht im Tutorial auch allein")
			key(KEY_Q, false)
			await _wait(2.0)
		var id := -1
		for q in s.plan.parts:
			if s.is_open(q.id):
				id = q.id
				break
		var act := s.act(id)
		if s.players[1].bag[act] < 2:
			for m in 3:
				s.players[1].bag[m] = maxi(s.players[1].bag[m], 6)
		await tap([KEY_1, KEY_2, KEY_3][act])
		# Von allen Seiten probieren, bis das Fadenkreuz trifft, wie ein Mensch, der herumgeht
		var part: Plan.Part = s.plan.parts[id]
		var first_try := atan2(part.xform.origin.x - c.x, part.xform.origin.z - c.z)
		var hit := false
		for t in 8:
			await _around(first_try + t * PI * 0.25)
			var at: Vector3 = game.views[id].global_position
			if act == Plan.SAW:
				at = game.views[id].cut_spot(p.cam.global_position).pos
			elif act == Plan.SCREW:
				at = game.views[id].screw_spot().origin
			await aim(at)
			await _wait(0.1)
			if w.target == id:
				hit = true
				break
		if not hit:
			check(false, "%s: %s nicht anzuvisieren" % [part.label, Worker.NAMES[act]])
			break
		match act:
			Plan.HAMMER: await hammer(id)
			Plan.SAW: await saw(id)
			Plan.SCREW: await screw(id)
		if s.act(id) == act:
			check(false, "%s: %s wird nicht fertig" % [part.label, Worker.NAMES[act]])
			break
	check(s.finished(), "Vogelhaus fertig nach %.1f min, %.0f Muttern verdient" % [w.stats.time / 60.0, s.money])
	check(game.start.trained, "Tutorial gilt als geschafft")
	await _wait(13.0)
	var bird: Array = game.get_children().filter(func(n: Node) -> bool: return n is Bird)
	check(bird.size() == 1 and bird[0].global_position.distance_to(bird[0].perch) < 0.05, "Der Vogel sitzt auf der Stange")
	check(game.start.visible and game.start.page == "graduate" and not p.active, "Fenster zum Abschluss")
	for id in ["walk", "supply", "hammer", "saw", "screw", "bird_walls", "lamp", "radio", "bird_roof", "bench"]:
		check(tips.has(id), "Tutorial-Schritt %s kam" % id)
