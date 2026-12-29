extends "res://tests/net.gd"
## Markierungen, Tastenbelegung, Tafel am Ende und Stahl zu zweit.
## Mit drei Programmen gleichzeitig: godot --headless --path . -- run=round user=host   (dazu user=mia und user=tom)
## Bilder ohne Netz: godot --path . -- run=round

var marks := []


func _ready() -> void:
	game.net.marked.connect(func(pid: int, at: Vector3, _n: Vector3) -> void: marks.append([pid, at]))
	if "user=" in " ".join(OS.get_cmdline_user_args()):
		await super()
		return
	await get_tree().process_frame
	await _pictures()
	get_tree().quit()


func press(code: int, down := true) -> void:
	var e: InputEvent
	if code < 0:
		e = InputEventMouseButton.new()
		e.button_index = -code
	else:
		e = InputEventKey.new()
		e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(code: int) -> void:
	press(code)
	await get_tree().physics_frame
	await get_tree().process_frame
	press(code, false)
	await get_tree().process_frame


func _keys() -> void:
	var m: Menu = game.menu
	m.open(true, "Controls")
	m._ask("map")
	await tap(KEY_ESCAPE)
	check(m.visible and Keys.is_key("map", KEY_M), "Esc bricht nur die Tastensuche ab")
	m._ask("use")
	await tap(KEY_E)
	check(Keys.is_key("use", KEY_E) and Keys.is_key("lamp", KEY_F) and "Headlamp" in m._key_note.text, "doppelte Taste: beide tauschen, Hinweis: %s" % m._key_note.text)
	m._ask("wheel")
	await tap(-MOUSE_BUTTON_XBUTTON1)
	check(Keys.label("wheel") == "Mouse 4", "Maustaste belegt")
	m._ask("forward")
	await tap(KEY_UP)
	check(Keys.text("[{use}] {forward}") == "[E] Up", "Hinweise zeigen die eigene Taste")
	var f := ConfigFile.new()
	Keys.save_to(f)
	Keys.reset()
	check(Keys.is_key("use", KEY_F) and Keys.is_default(), "zurückgesetzt")
	Keys.load_from(f)
	check(Keys.is_key("use", KEY_E) and Keys.label("wheel") == "Mouse 4", "gespeichert und geladen")
	f.set_value("keys", "use", KEY_W)
	f.set_value("keys", "jump", KEY_W)
	Keys.load_from(f)
	check(Keys.is_default(), "kaputte Datei mit doppelten Tasten: Standard")
	f.set_value("keys", "use", KEY_E)
	f.set_value("keys", "jump", KEY_SPACE)
	Keys.load_from(f)
	await tap(KEY_ESCAPE)
	check(not m.visible and game.player.active, "Esc schließt das Menü")
	var p: Player = game.player
	var z := p.global_position.z
	p.face(p.global_position + Vector3(0, 1.6, -5))
	press(KEY_UP)
	await wait(0.5)
	press(KEY_UP, false)
	check(z - p.global_position.z > 1.0, "läuft mit der neuen Taste: %.1f m" % (z - p.global_position.z))
	Keys.reset()


func _host() -> void:
	for f in ["open", "placed", "marked", "map", "steel", "joined", "walked", "left", "again", "done"]:
		DirAccess.remove_absolute("user://flag_" + f)
	game.start.player_name = "Tristan"
	game.start.play.emit({"new": "Testhaus"})
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return game.net.people.size() == 3, "zwei Gäste sind da", 25.0)
	game.start.back.emit()
	await _keys()
	var s: Site = game.site
	var p: Player = game.player
	var mia := mate("Mia")
	s._own(p.pid, "ik")
	p.jump_to(Vector3(6, 0, 26))
	p.face(Vector3(6, 0, 20))
	await wait(0.4)
	flag("placed")
	await until(func() -> bool: return marks.size() >= 1 and marks[-1][0] == mia.pid, "Mias Markierung kommt an", 15.0)
	check(marks[-1][1].distance_to(Vector3(2, 0, 20)) < 0.6, "an der richtigen Stelle: %s" % marks[-1][1])
	await until(func() -> bool: return seen("marked"), "Mia hat zu oft gedrückt", 10.0)
	check(marks.size() == Net.MARK_BURST, "mehr als %d gehen nicht auf einmal: %d" % [Net.MARK_BURST, marks.size()])
	# Karte ausrollen und auf ihr zeigen
	marks.clear()
	await tap(KEY_M)
	await wait(2.2)
	var sheet: MapSheet = game.chart._sheet
	await until(func() -> bool: return not sheet._cells.is_empty(), "Karte ist gezeichnet")
	var cell: Dictionary = sheet._cells[0]
	var goal := Vector3(3.0, 0, 5.0)
	var at: Vector2 = (cell.o + Vector2(goal.x, goal.z) * cell.k) / MapSheet.SIZE
	var roll: MapRoll = game.chart._open[p.pid]
	p.face(roll.to_global(Vector3((at.x - 0.5) * MapRoll.SIZE.x, 0, (at.y - 1.0) * MapRoll.SIZE.y)))
	await wait(0.6)
	await tap(KEY_X)
	await until(func() -> bool: return marks.size() == 1, "auf der Karte gezeigt", 3.0)
	check(Vector2(marks[0][1].x - goal.x, marks[0][1].z - goal.z).length() < 0.4, "die Marke steht am echten Ort: %s" % marks[0][1])
	flag("map")
	await tap(KEY_M)
	await wait(2.0)
	# Stahl: allein langsam, zu zweit normal
	p.jump_to(Vector3(-6, 0, 30))
	p.face(Vector3(-6, 1.6, 10))
	s.pane_take(p.pid, Site.BEAM)
	await wait(0.5)
	check(s.slowed(p.pid) and p.speed() < 3.2, "allein langsam: %.2f m/s" % p.speed())
	flag("steel")
	await until(func() -> bool: return s.paired(p.pid) and s.partner(p.pid) == mia.pid, "Mia nimmt das andere Ende", 15.0)
	check(not s.slowed(p.pid) and is_equal_approx(p.speed(), Player.WALK), "zu zweit normal schnell")
	await wait(2.0)
	var gap := func() -> float: return Vector2(mia.global_position.x - p.global_position.x, mia.global_position.z - p.global_position.z).length()
	check(absf(gap.call() - p.tie) < 0.35, "richtiger Abstand: %.2f statt %.2f m" % [gap.call(), p.tie])
	flag("joined")
	var from := p.global_position
	var low := 99.0
	var high := 0.0
	p.auto_move = Vector2(0, -1)
	for i in 200:
		await get_tree().physics_frame
		if i > 60:
			low = minf(low, gap.call())
			high = maxf(high, gap.call())
	p.auto_move = Vector2.ZERO
	var way := from.distance_to(p.global_position)
	check(way > 9.0, "beide laufen: %.1f m in 3,3 s" % way)
	check(high - low < 0.9 and low > p.tie - 0.8 and high < p.tie + 1.2, "Abstand bleibt ruhig: %.2f bis %.2f" % [low, high])
	var beam: Transform3D = game.panes._views[s.carrying(p.pid)].global_transform
	check(absf(beam.basis.x.normalized().dot((mia.global_position - p.global_position).normalized())) > 0.95, "der Träger zeigt von einem zum anderen")
	flag("walked")
	await until(func() -> bool: return not s.paired(p.pid), "Mia lässt los", 10.0)
	check(s.holds(p.pid) == Site.BEAM and s.slowed(p.pid), "der Host trägt allein weiter")
	flag("left")
	await until(func() -> bool: return s.paired(p.pid) and s.partner(p.pid) == mate("Tom").pid, "Tom nimmt das andere Ende", 15.0)
	await wait(0.5)
	check(s.pane_leave(p.pid) and s.holds(p.pid) == -1 and s.holds(mate("Tom").pid) == Site.BEAM, "der Host lässt los, Tom trägt weiter")
	check(s.pane_join(p.pid, mate("Tom").pid), "und fasst wieder an")
	flag("again")
	await until(func() -> bool: return game.net.people.size() == 2, "Tom geht mitten im Tragen", 15.0)
	check(s.holds(p.pid) == Site.BEAM and not s.paired(p.pid) and s.panes.size() == 1, "das Teil bleibt beim Host")
	check(not s.pane_leave(p.pid) and s.pane_drop(p.pid, Transform3D(Basis(), Vector3(0, 0, 20))) and s.holds(p.pid) == -1, "abstellen geht")
	await until(func() -> bool: return s.tally.people.has(mia.pid) and s.tally.value(mia.pid, "marks") >= Net.MARK_BURST and s.tally.value(mia.pid, "walk") > 5.0, "Mias Zahlen kommen an", 8.0)
	for pt in s.plan.parts:
		if not s.is_done(pt.id) and s.is_open(pt.id):
			while not s.is_done(pt.id):
				s.push(p.pid, pt.id)
			break
	check(s.tally.value(p.pid, "parts") == 1.0, "ein Teil gezählt")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var other := Site.new(s.plan)
	check(other.from_dict(saved) and other.tally.value(mia.pid, "marks") == s.tally.value(mia.pid, "marks") and other.tally.whole, "Zahlen stehen im Spielstand")
	saved.erase("tally")
	check(other.from_dict(saved) and not other.tally.whole and other.tally.people.is_empty(), "alter Spielstand lädt ohne Zahlen")
	flag("done")
	await wait(6.0)


func _mia() -> void:
	game.start.player_name = "Mia"
	await _join_in()
	var p: Player = game.player
	p.jump_to(Vector3(2, 0, 25))
	await until(func() -> bool: return seen("placed"), "Host ist bereit", 40.0)
	p.face(Vector3(2, 0, 20))
	await wait(0.4)
	for i in 8:
		await tap(KEY_X)
		await wait(0.05)
	await until(func() -> bool: return marks.size() >= Net.MARK_BURST, "eigene Markierungen kommen zurück", 4.0)
	check(game.marks.list.size() == 1, "jeder hat nur eine")
	flag("marked")
	marks.clear()
	await until(func() -> bool: return seen("map") and marks.size() == 1, "Markierung von der Karte des Hosts", 20.0)
	await until(func() -> bool: return seen("steel"), "Host trägt Stahl", 20.0)
	var host := mate("Tristan")
	p.jump_to(host.global_position + Vector3(2.2, 0, 0))
	await wait(0.5)
	p.face(host.global_position + Vector3(0, 1.0, 0))
	await wait(0.3)
	check(game.worker.use.has("end") and "Help Tristan carry" in game.hud._hint(), "Hinweis: %s" % game.hud._hint())
	await tap(KEY_F)
	await until(func() -> bool: return game.site.paired(p.pid), "Mia trägt mit", 4.0)
	await until(func() -> bool: return seen("joined"), "Host läuft los", 10.0)
	p.face(p.global_position + Vector3(0, 1.6, -9))
	p.auto_move = Vector2(0, -1)
	await wait(3.3)
	p.auto_move = Vector2.ZERO
	await until(func() -> bool: return seen("walked"), "angekommen", 10.0)
	await tap(KEY_F)
	await until(func() -> bool: return not game.site.paired(p.pid) and game.site.carrying(p.pid) < 0, "losgelassen", 4.0)
	p.jump_to(Vector3(6, 0, 30))
	await until(func() -> bool: return seen("done"), "Host ist fertig", 45.0)
	await until(func() -> bool: return game.site.tally.people.size() == 3 and game.site.tally.value(host.name.to_int() if false else p.pid, "marks") > 0.0, "die Zahlen sind auch bei Mia", 8.0)


func _tom() -> void:
	game.start.player_name = "Tom"
	await _join_in()
	var p: Player = game.player
	p.jump_to(Vector3(-2, 0, 27))
	await until(func() -> bool: return seen("left"), "Mia hat losgelassen", 80.0)
	check(marks.size() >= 1, "Tom hat Markierungen gesehen")
	var host := mate("Tristan")
	p.jump_to(host.global_position + Vector3(-2.0, 0, 0))
	await wait(0.6)
	p.face(host.global_position + Vector3(0, 1.0, 0))
	await wait(0.3)
	await tap(KEY_F)
	await until(func() -> bool: return game.site.paired(p.pid), "Tom trägt mit", 4.0)
	await until(func() -> bool: return seen("again"), "Host hat neu angefasst", 10.0)
	await wait(0.5)


func _join_in() -> void:
	await until(func() -> bool: return seen("open"), "Host hat geöffnet", 25.0)
	game.start.show_page("join")
	await until(func() -> bool: return not game.lan.sessions.is_empty(), "Baustelle gefunden", 12.0)
	var s: Dictionary = game.lan.sessions.values()[0]
	game.start.play.emit({"address": s.address, "port": s.port})
	await until(func() -> bool: return game.net.state == Net.GUEST and game.playing, "beigetreten", 12.0)


# --- Bilder ---

func shot(name: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/r_%s.jpg" % name, 0.9)


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	Engine.max_fps = 60
	var net: Net = game.net
	var p: Player = game.player
	var s: Site = game.site
	net.state = Net.HOST
	net._everyone({p.pid: {"name": "Tristan", "color": 0}, 1001: {"name": "Mia", "color": 5}, 1002: {"name": "Tom", "color": 2}})
	net.state = Net.SOLO
	for id in [1001, 1002]:
		s.join(id)
	var put := func(id: int, at: Vector3, yaw: float) -> void:
		var m: Mate = net.mates[id]
		m.set_process(false)
		m.global_position = at
		m.robot.global_position = at
		m.robot.rotation.y = yaw
		m.visible = true
	put.call(1001, Vector3(1.2, 0, 25.0), PI)
	put.call(1002, Vector3(4.4, 0, 25.0), PI)
	get_tree().process_frame.connect(func() -> void:
		for id in [1001, 1002]:
			net.mates[id].robot.animate(0.016))
	p.jump_to(Vector3(2.4, 0, 28.6))
	p.face(Vector3(2.8, 1.0, 25))
	for kind in [Site.BEAM, Site.PLATE]:
		var id := s._add_piece(1001, kind, Transform3D())
		s.panes[id].with = 1002
		put.call(1002, Vector3(1.2 + Panes.apart(kind), 0, 25.0), PI)
		s.pane_changed.emit(id)
		await shot("zwei_%d" % kind, 50)
		s.panes.erase(id)
		s.pane_changed.emit(id)
	var mine := s._add_piece(p.pid, Site.BEAM, Transform3D())
	s.panes[mine].with = 1001
	put.call(1001, Vector3(2.8, 0, 28.6 - Panes.apart(Site.BEAM)), PI)
	s.pane_changed.emit(mine)
	p.face(Vector3(2.8, 0.9, 25.4))
	await shot("ich", 60)
	s.panes.erase(mine)
	s.pane_changed.emit(mine)
	net.marked.emit(1001, Vector3(0, 1.4, 4.0), Vector3.BACK)
	net.marked.emit(1002, Vector3(3.6, 0, 24.0), Vector3.UP)
	net.marked.emit(p.pid, Vector3(-9, 0, 22), Vector3.UP)
	p.face(Vector3(2.0, 1.0, 22))
	await shot("marken", 25)
	s._own(p.pid, "ik")
	p.jump_to(Vector3(5.5, 0, 27))
	p.face(Vector3(5.5, 0, 26))
	await get_tree().create_timer(0.5).timeout
	game.chart.toggle()
	await get_tree().create_timer(2.2).timeout
	net.marked.emit(1001, Vector3(1.5, 0.2, 2.0), Vector3.UP)
	net.marked.emit(1002, Vector3(-1, 3.4, -1.0), Vector3.UP)
	await shot("karte", 60)
