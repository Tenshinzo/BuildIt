extends "res://tests/climb.gd"
## Benutzt jedes Gerät einmal über echte Tasten: Kiste, Schubkarre, Lampen, Jetpack, Seilhaken, Seilrutsche,
## Aufzug, Robos, Drohne, Rückruf, Kaffee. Mit Fenster entstehen dabei Bilder in shots/g_*.jpg.
## godot --headless --path . -- run=gadgets
## Nach einer Korrektur nur das betroffene Gerät: run=gadgets only=robos,haken


func own(ids: String) -> void:
	for id in ids.split(" "):
		game.site._own(1, id)
	await _wait(0.2)


## Wählt ein Gerät mit B
func pick(id: String) -> void:
	for i in 15:
		if game.gadgets.current == id:
			return
		await tap(KEY_B)
	check(false, "Gerät %s lässt sich wählen" % id)


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/g_%s.jpg" % name, 0.9)


## Freie Kamera für ein Bild von außen
func look(name: String, from: Vector3, to: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var c := Camera3D.new()
	c.fov = 60.0
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(c)
	c.look_at_from_position(from, to)
	c.make_current()
	await shot(name)
	game.player.cam.make_current()
	c.queue_free()


func of_kind(kind: int) -> int:
	for id: int in game.site.field.things:
		if game.site.field.things[id].kind == kind:
			return id
	return -1


var only := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
	game.guide.enabled = false
	Engine.time_scale = 1.0
	game.site.money = 5000.0
	await _wait(0.5)
	check(game.gadgets.hint() == "", "Ohne Geräte kein Hinweis")
	await tap(KEY_T)
	check(game.site.skip == 0.0, "T verstellt am Haus keine Zeit")
	for name: String in LIST:
		if only == "" or name in only.split(","):
			print("-- ", name)
			await call("_" + name)
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


const LIST := ["kiste", "karre", "lampen", "jetpack", "haken", "aufzug", "seil", "rueckruf", "kaffee", "rad", "drohne", "tasten", "robos", "einsicht", "karte"]
const HIGH := 6.0

var _top := Vector3.INF

## Testfläche neben dem Haus, 6 m hoch. Gibt es nur in diesem Test, nicht im Spiel.
func _platform() -> Vector3:
	if _top == Vector3.INF:
		_top = Vector3(24, HIGH, 2)
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(6, HIGH, 6)
		c.shape = box
		b.add_child(c)
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = box.size
		m.material_override = Mats.paint(Color(0.5, 0.5, 0.48), 0.8)
		b.add_child(m)
		b.position = _top - Vector3(0, HIGH * 0.5, 0)
		add_child(b)
	return _top


func _house(stage: int) -> void:
	var s: Site = game.site
	while s.stage < stage:
		var now := s.stage
		for q in s.plan.parts:
			if q.stage <= now:
				_finish(q.id)
		await get_tree().process_frame
	await _wait(0.5)


func _kiste() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("vk")
	await _put(Vector3(0, 0.0, 6.0))
	await aim(Vector3(0, 0.0, 3.9))
	await tap(KEY_F)
	var crate := of_kind(Field.CRATE)
	check(crate >= 0, "Kiste steht: %s" % (f.things[crate].at.origin if crate >= 0 else null))
	s.players[1].bag = [12, 0, 0]
	await tap(KEY_1)
	await _wait(0.7)
	await aim(f.things[crate].at.origin + Vector3(0, 0.3, 0))
	check(game.worker.use.get("thing", -1) == crate, "Kiste ist anvisiert: %s" % game.worker.use)
	_right(true)
	await _wait(1.2)
	_right(false)
	check(f.load_of(crate) == 12 and s.carried(1) == 0, "Rechts füllt die Kiste: %s" % [f.things[crate].bag])
	f.things[crate].bag = [20, 14, 26]
	f.changed.emit()
	await shot("kiste")
	await mouse(true)
	await _wait(0.4)
	await mouse(false)
	check(s.players[1].bag[0] > 2, "Links nimmt Steine heraus: %s" % [s.players[1].bag])


	# Mit Inhalt tragen und woanders abstellen
	var inside := f.load_of(crate)
	await tap(KEY_G)
	await _wait(0.5)
	check(p.hauling and f.load_of(crate) == inside, "G hebt die volle Kiste auf")
	await look("kiste_tragen", p.global_position + Vector3(1.9, 1.5, -1.6), p.global_position + Vector3(0, 0.9, -0.2))
	p.pitch = -0.5
	await shot("kiste_tragen_selbst")
	await _put(Vector3(6.0, 0, 9.0))
	await aim(Vector3(6.0, 0.0, 7.0))
	await tap(KEY_F)
	check(not p.hauling and f.things[crate].at.origin.distance_to(Vector3(6.0, 0, 7.0)) < 0.5, "Und stellt sie wieder ab: %s" % f.things[crate].at.origin)
	await own("vx")
	await aim(f.things[crate].at.origin + Vector3(0, 0.3, 0))
	await _wait(0.3)
	await shot("kiste_drohne")
	await tap(KEY_R)
	check(not f.things[crate].auto, "R bestellt die Drohnen ab")


func _karre() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("vs")
	var cart := of_kind(Field.BARROW)
	check(cart >= 0, "Schubkarre steht beim Lager")
	await look("karre_steht", Field.BARROW_HOME + Vector3(1.6, 1.3, 1.6), Field.BARROW_HOME + Vector3(0, 0.4, -0.6))
	await _put(Field.BARROW_HOME + Vector3(0, 0, 0.5))
	await aim(Field.BARROW_HOME + Vector3(0, 0.5, -0.6))
	await tap(KEY_G)
	await _wait(0.4)
	check(p.pushing, "Schubkarre wird geschoben")
	s.players[1].bag = [0, 0, 0]
	await _put(World.DEPOT + Vector3(0.6, 0, -2.2))
	await aim(World.DEPOT + Vector3(2.5, 0.35, -2.2))
	await mouse(true)
	await _wait(1.5)
	await mouse(false)
	check(f.load_of(cart) > 20, "Schubkarre am Lager beladen: %d" % f.load_of(cart))
	await _put(Vector3(0.0, 0, 12.0))
	await aim(Vector3(0, 1.0, 5.0))
	p.pitch = -0.45
	await shot("karre_schieben")
	var from := p.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await _wait(1.0)
	await look("karre_fahrt", p.global_position + Vector3(3.0, 1.6, -2.0), p.global_position + Vector3(0, 0.8, -0.6))
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(p.global_position.distance_to(from) > 1.0, "Schieben geht voran, %.1f m" % p.global_position.distance_to(from))
	await tap(KEY_F)
	await _wait(0.2)
	check(not p.pushing and f.things[cart].by == 0, "Schubkarre abgestellt")


func _lampen() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("ia im")
	await _put(Vector3(3.0, 0, 9.0))
	await aim(Vector3(3.0, 0.0, 6.5))
	await pick("ia")
	await tap(KEY_F)
	await _put(Vector3(-5.5, 0, 9.0))
	await aim(Vector3(-5.5, 0.0, 7.0))
	await pick("im")
	await tap(KEY_F)
	check(f.count(Field.LAMP) == 1 and f.count(Field.MAST) == 1, "Baustrahler und Mast stehen")
	var clock := s.clock
	for i in 48:
		if not World.is_night(s.clock):
			s.clock = fposmod(s.clock + 0.5, 24.0)
	await _wait(0.4)
	await look("lampen", Vector3(9, 3.5, 15), Vector3(-0.5, 1.6, 4))
	s.clock = clock


func _jetpack() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	var from: Vector3
	await own("mj")
	await _put(Vector3(8.0, 0, 10.0))
	await _fly_up(0.25, 1.1)
	var low: float = _high
	check(low > 1.8 and low < 5.5, "Jetpack hebt auf %.1f m" % low)
	await own("mt")
	await _put(Vector3(8.0, 0, 10.0))
	await _wait(1.5)
	await _fly_up(0.25, 1.8)
	check(_high > low + 1.0, "Zusatztank hebt höher: %.1f m" % _high)
	await own("mh mu mn")
	await _put(Vector3(8.0, 0, 10.0))
	await _fly_up(0.25, 0.8, false)
	var y := p.global_position.y
	await _wait(1.0)
	check(absf(p.global_position.y - y) < 0.6, "Schwebt weiter auf %.1f m" % p.global_position.y)
	await look("schweben", p.global_position + Vector3(2.2, 1.4, 2.6), p.global_position + Vector3(0, 0.9, 0))
	from = p.global_position
	p.yaw = 0.0
	key(KEY_W, true)
	await _wait(0.1)
	await tap(KEY_SHIFT)
	await _wait(0.4)
	key(KEY_W, false)
	check(p.global_position.distance_to(from) > 3.5, "Nachbrenner schiebt %.1f m" % p.global_position.distance_to(from))
	key(KEY_CTRL, true)
	await _wait(3.0)
	key(KEY_CTRL, false)
	check(p.is_on_floor() and p.stun <= 0.0, "Strg senkt sanft ab")


func _haken() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	var top := _platform()
	await own("ms")
	await _put(top + Vector3(0, -HIGH, 9.0))
	await aim(top + Vector3(0, -0.6, 3.0))
	await pick("ms")
	key(KEY_F, true)
	await _wait(0.12)
	key(KEY_F, false)
	check(p.hook != Vector3.INF, "Seilhaken hängt")
	await shot("haken")
	await _wait(2.0)
	check(p.global_position.y > HIGH - 0.1, "Seilhaken zieht auf die Plattform: %s" % p.global_position)


func _aufzug() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await _house(2)
	await own("ma")
	await _wait(0.4)
	await look("aufzug", Vector3(7.5, 2.6, -7.5), Vector3(3.4, 1.4, -3.2))
	await _put(Vector3(Field.LIFT_X, 0.15, Field.LIFT_Z + 0.1))
	await aim(Vector3(Field.LIFT_X + 0.5, 1.15, Field.LIFT_Z - 0.4))
	check(game.worker.use.has("lift"), "Aufzug ist anvisiert: %s" % game.worker.use)
	if f.lifts[1]:
		f.call_lift(1, 1)
		await _wait(2.0)
	print("   Aufzug %s, Platte %s, Spieler %s" % [f.lifts, game.gear._lifts[1].global_position, p.global_position])
	await tap(KEY_F)
	await _wait(2.5)
	print("   Aufzug %s, Platte %s, Spieler %s" % [f.lifts, game.gear._lifts[1].global_position, p.global_position])
	check(p.global_position.y > 1.7, "Aufzug trägt nach oben: %.2f" % p.global_position.y)
	await walk(Vector3(Field.LIFT_X, 0, -1.5), 0.4, 4.0)
	check(p.global_position.y > 1.7 and p.global_position.z > -2.2, "Vom Aufzug aufs Gerüst: %s" % p.global_position)


func _seil() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	var top := _platform()
	await own("mz")
	await pick("mz")
	await _put(top)
	await aim(top + Vector3(0, 0, 2.2))
	await tap(KEY_F)
	await _put(top + Vector3(0, -HIGH, 16.0))
	await aim(top + Vector3(0, -HIGH, 18.0))
	await tap(KEY_F)
	check(f.zip.size() == 2, "Seilrutsche gespannt: %s" % [f.zip])
	if f.zip.size() == 2:
		await look("seil", top + Vector3(12, 1.0, 14), top + Vector3(0, -2.5, 8))
		await _put(f.zip[0] + Vector3(0, 0.05, -0.9))
		await aim(f.zip[0] + Vector3(0, 1.2, 0))
		check(game.worker.use.has("zip"), "Seilpfosten ist anvisiert: %s" % game.worker.use)
		await tap(KEY_F)
		await _wait(0.5)
		check(p.hanging(), "Hängt am Seil")
		await shot("seil_selbst")
		await look("seil_fahrt", p.global_position + Vector3(3.0, 0.8, 1.5), p.global_position + Vector3(0, 1.0, 0))
		await _wait(3.0)
		check(p.global_position.distance_to(f.zip[1]) < 2.0, "Unten angekommen: %s" % p.global_position)


func _rueckruf() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	var from: Vector3
	await own("mr")
	from = p.global_position
	await pick("mr")
	await tap(KEY_F)
	await _wait(Warp.TIME + 0.2)
	check(p.global_position.distance_to(World.DEPOT) < 3.0, "Rückruf zur Werkbank")
	await tap(KEY_F)
	await _wait(Warp.TIME + 0.2)
	check(p.global_position.distance_to(from) < 0.5, "Und zurück")


func _kaffee() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("tk")
	var table: Vector3 = game.yard.station.global_transform * Vector3(1.65, 0.85, 0.05)
	await _put(game.yard.station.global_transform * Vector3(1.5, 0, -1.3))
	await aim(table)
	check(game.worker.use.has("coffee"), "Kaffeetisch ist anvisiert: %s" % game.worker.use)
	await look("kaffeetisch", game.yard.station.global_transform * Vector3(1.4, 1.7, -3.4), game.yard.station.global_transform * Vector3(0.7, 0.8, 0))
	await tap(KEY_F)
	check(s.players[1].coffee > 0.0 and p.sip > 0.0, "Kaffee wirkt")
	await _wait(0.8)
	await shot("kaffee")
	await _wait(1.0)


## Auswahlrad: Mausradtaste halten, ziehen, loslassen
func _rad() -> void:
	var g: Gadgets = game.gadgets
	await own("vk vs vd ms mz mr ro ia im iv if")
	await _put(Vector3(0.5, 0, 12.0))
	await aim(Vector3(0, 1.5, 3.0))
	var yaw: float = game.player.yaw
	_middle(true)
	await _wait(0.3)
	check(game.wheel.open, "Mausradtaste öffnet das Rad")
	var all := g.choices()
	var want := all.size() / 3
	var pull := InputEventMouseMotion.new()
	pull.relative = Vector2.from_angle(TAU * want / all.size() - PI * 0.5) * 80.0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.parse_input_event(pull)
	else:                        # ohne Fenster gibt es keine gefangene Maus
		game.wheel.move(pull.relative)
	await _wait(0.3)
	await shot("rad")
	check(game.player.yaw == yaw, "Der Blick bleibt dabei stehen")
	_middle(false)
	await _wait(0.1)
	check(not game.wheel.open and g.current == all[want], "Loslassen wählt %s: %s" % [all[want], g.current])


func _middle(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_MIDDLE
	e.pressed = down
	Input.parse_input_event(e)


## Stirnlampe, Funk und Gewehr kommen sich mit F, E und Q nicht in die Quere.
func _tasten() -> void:
	var s: Site = game.site
	var p: Player = game.player
	await own("il sn wt")
	await _put(World.DEPOT + Vector3(-0.8, 0, 0.0))
	await aim(World.DEPOT + Vector3(0, 1.4, -8.0))
	var lit: bool = p.lamp.visible
	await tap(KEY_E)
	check(p.lamp.visible != lit, "E schaltet die Stirnlampe")
	await tap(KEY_E)
	await pick("sn")
	await tap(KEY_F)
	check(game.prank.out, "F holt das Gewehr heraus")
	await aim(World.DEPOT + Vector3(-2.9, 0.9, 0.0))
	check(game.worker.use.has("bench") and game.hud._hint() == "", "Mit dem Gewehr bietet die Werkbank nichts an")
	await tap(KEY_F)
	check(not game.prank.out and not game.shop.visible, "F steckt es weg, auch vor der Werkbank")
	await tap(KEY_F)
	check(game.shop.visible, "Dann öffnet F die Werkbank")
	await tap(KEY_F)
	check(not game.shop.visible, "Und schließt sie")
	# Ohne gewähltes Gerät löst F nichts aus und steckt das Gewehr weg
	await aim(World.DEPOT + Vector3(0, 1.4, -8.0))
	await tap(KEY_F)
	check(game.prank.out, "Gewehr ist wieder draußen")
	_middle(true)
	await _wait(0.2)
	for i in 3:
		game.wheel.move(Vector2.UP * 40.0)
	_middle(false)
	await _wait(0.2)
	check(game.gadgets.current == Gadgets.NONE and not game.prank.out, "Unequip steht oben im Rad und steckt das Gewehr weg")
	await tap(KEY_F)
	check(not game.prank.out, "F löst danach kein Gerät aus")
	await aim(World.DEPOT + Vector3(-2.9, 0.9, 0.0))
	await tap(KEY_F)
	check(game.shop.visible, "Die Werkbank geht weiterhin auf")
	await tap(KEY_F)
	# Gehaltene Maustaste nimmt nur, was beim Drücken anvisiert war
	s.players[1].bag = [0, 0, 0]
	await _put(World.DEPOT + Vector3(0.6, 0, -2.2))
	await aim(World.DEPOT + Vector3(0.6, 2.5, -9.0))
	await mouse(true)
	await aim(World.DEPOT + Vector3(2.5, 0.35, -2.2))
	await _wait(0.6)
	check(game.worker.use.has("supply") and s.carried(1) == 0, "Eine schon gehaltene Taste nimmt nichts")
	await mouse(false)
	await mouse(true)
	await _wait(0.4)
	await mouse(false)
	var got := s.carried(1)
	check(got > 2, "Neu gedrückt nimmt sie: %d" % got)
	_right(true)
	await _wait(1.0)
	_right(false)
	check(s.carried(1) < got, "Rechts legt zurück")


func _right(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = down
	Input.parse_input_event(e)


func _drohne() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("vd")
	await pick("vd")
	s.players[1].bag = [0, 0, 0]
	await tap(KEY_F)
	await _wait(3.0)
	check(f.drones.size() == 1, "Drohne ist unterwegs")
	if f.drones.size():
		var d: Node3D = game.gear._drones.values()[0]
		await look("drohne", d.global_position + Vector3(1.2, 0.5, 1.4), d.global_position)
	await _wait(3.0)
	check(s.carried(1) >= 15, "Drohne hat geliefert: %s" % [s.players[1].bag])


func _robos() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	# Gleich am Anfang des Hauses, dort sind die Teile klein und nah
	await own("r1 rs rd rk rh rc ef es")
	Engine.time_scale = 4.0
	var done := [0]
	s.part_done.connect(func(_id: int) -> void: done[0] += 1)
	var shown := false
	for i in 180:                    # schwere Balken dauern auch bei Robos länger
		await _wait(2.0)
		var busy: Array = f.bots.values().filter(func(b: Dictionary) -> bool: return b.state == Field.WORK)
		if busy.size() and not shown:
			shown = true
			Engine.time_scale = 1.0
			await _wait(0.6)
			var r: Node3D = game.gear._bots[f.bots.find_key(busy[0])].robot
			await look("robo", r.global_position + r.global_basis.orthonormalized() * Vector3(1.0, 0.8, 1.5), r.global_position + Vector3(0, 0.5, 0))
			Engine.time_scale = 4.0
		if shown and done[0] > 0:
			break
	Engine.time_scale = 1.0
	check(f.bots.size() == 3, "Drei Robos im Dienst")
	check(shown, "Ein Robo hat gearbeitet")
	check(done[0] > 0, "Robos haben ein Teil fertig: %d" % done[0])
	check(game.gear._guests.size() == Gear.VISITORS, "Besucher sind da")
	if DisplayServer.get_name() != "headless":       # Bildrate mit Robos und Besuchern, der Zeitraffer muss erst ausklingen
		await _put(Vector3(0.5, 0, 12.0))
		await aim(Vector3(0, 1.5, 3.0))
		await _wait(4.0)
		print("   %d Bilder je Sekunde bei %s" % [Engine.get_frames_per_second(), get_window().size])
	await look("besucher", Vector3(6, 2.2, 14), Vector3(0, 1.2, 4))
	await look("spende", World.DEPOT + Vector3(-1.4, 1.5, -5.4), World.DEPOT + Vector3(-1.9, 0.8, -3.4))


## Blaupausen-Karte: ausrollen, lesen, einrollen, weggehen
func _karte() -> void:
	var p: Player = game.player
	var f: Field = game.site.field
	await _put(Vector3(2.0, 0, 16.0))
	await aim(Vector3(2.0, 0.9, 12.0))
	await tap(KEY_M)
	check(f.maps.is_empty(), "Ohne Upgrade keine Karte")
	await own("ik")
	await tap(KEY_M)
	await _wait(0.5)
	check(f.maps.has(1) and p.unroll > 0.0 and p.map_out, "M rollt die Karte aus")
	check(not p.can_act(), "Dabei bleibt die Figur stehen")
	await look("karte_rollt", Vector3(4.2, 1.5, 14.6), Vector3(2.0, 0.6, 15.3))
	await _wait(2.0)
	check(p.unroll < 0.0 and p.can_act(), "Danach geht es weiter")
	await aim(Vector3(2.0, 0.0, 15.0))
	await _wait(1.5)
	check(p.reading and p.cam.fov < 50.0, "Wer auf die Karte schaut, sieht sie größer")
	await shot("karte")
	await tap(KEY_M)
	await _wait(2.5)
	check(f.maps.is_empty() and not p.map_out and game.chart._open.is_empty(), "Noch einmal M rollt sie ein")
	await tap(KEY_M)
	await _wait(2.5)
	await _put(Vector3(2.0, 0, 21.0))
	await _wait(2.5)
	check(f.maps.is_empty() and game.chart._open.is_empty(), "Beim Weggehen rollt sie sich ein")
	check(p.cam.fov > 72.0, "Blick ist wieder normal")


func _einsicht() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var f := s.field
	await own("iv if ig iw is ir")
	await _put(Vector3(0.5, 0, 9.0))
	await aim(Vector3(0, 1.5, 3.0))
	await pick("iv")
	await tap(KEY_F)
	await shot("vorschau")
	check(game.views.any(func(v: PartView) -> bool: return v.preview), "Vorschau zeigt fertige Teile")
	await _wait(6.5)
	check(not game.views.any(func(v: PartView) -> bool: return v.preview), "Vorschau ist wieder aus")
	for act in 3:
		if first(act) >= 0:
			await tap([KEY_1, KEY_2, KEY_3][act])
			break
	await tap(KEY_C)
	await _wait(0.4)
	await shot("lichtspur")
	check(game.gear._trail.size() > 0, "Lichtspur führt zum nächsten Teil")


var _high := 0.0

## Springt, lässt Leertaste los und hält sie dann
func _fly_up(wait: float, seconds: float, land := true) -> void:
	var p: Player = game.player
	key(KEY_SPACE, true)
	await _wait(0.08)
	key(KEY_SPACE, false)
	await _wait(wait)
	key(KEY_SPACE, true)
	var t := 0.0
	_high = 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		_high = maxf(_high, p.global_position.y)
	key(KEY_SPACE, false)
	while land and not p.is_on_floor():
		await get_tree().physics_frame
		_high = maxf(_high, p.global_position.y)
