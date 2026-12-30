extends "res://tests/net.gd"
## Schubsen, Friedlich-Einstellung und Funkgerät.
## Mit drei Programmen gleichzeitig: godot --headless --path . -- run=prank user=host   (dazu user=mia und user=tom)
## Bilder ohne Netz: godot --path . -- run=prank

var events := []


func _ready() -> void:
	game.net.shoved.connect(func(kind: int, from: int, to: int, _dir: Vector3, _end: Vector3) -> void: events.append([kind, from, to]))
	if "user=" in " ".join(OS.get_cmdline_user_args()):
		await super()
		return
	await get_tree().process_frame
	await _pictures()
	get_tree().quit()


func stand(at: Vector3) -> void:
	game.player.jump_to(at)


func _host() -> void:
	for f in ["open", "ready", "shot", "whacked", "peace", "over", "far", "spoken", "near", "done"]:
		DirAccess.remove_absolute("user://flag_" + f)
	game.start.player_name = "Tristan"
	game.start.play.emit({"new": "Testhaus"})
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return game.net.people.size() == 3, "zwei Gäste sind da", 25.0)
	stand(Vector3(-3, 0, 26))
	var s: Site = game.site
	s._own(mate("Mia").pid, "sn")
	for who in ["Mia", "Tom"]:
		s._own(mate(who).pid, "wt")
	flag("ready")
	await until(func() -> bool: return mate("Mia").robot.rifle, "Mias Gewehr ist zu sehen", 20.0)
	await until(func() -> bool: return seen("whacked"), "Mia ist fertig mit Schubsen", 45.0)
	check(events.size() == 3, "Host hat zwei Treffer und einen Fehlschuss gezählt: %s" % [events])
	game.net.set_peaceful(true)
	game.menu.open(true, "Team")
	check(game.menu._peace.text.begins_with("Peaceful: On") and not game.menu._peace.disabled, "Host kann es im Menü umstellen")
	flag("peace")
	await until(func() -> bool: return seen("over"), "friedlich geprüft", 25.0)
	check(events.size() == 3, "friedlich zählt kein Schuss")
	check(s.to_dict().peaceful == true, "steht im Spielstand")
	stand(Vector3(0, 0, -30))
	flag("far")
	await until(func() -> bool: return seen("done"), "Funk geprüft", 30.0)
	var m := mate("Mia")
	check(m.radio.received > 0 and m.voice.received == 0, "der Host hört aus der Ferne über Funk, den hat jeder")
	await wait(3.0)


func _mia() -> void:
	game.start.player_name = "Mia"
	await _join_in()
	await until(func() -> bool: return seen("ready") and game.site.has(game.player.pid, "sn"), "Mia hat das Gewehr", 25.0)
	var p: Player = game.player
	var tom := mate("Tom")
	stand(Vector3(0, 0, 27))
	await until(func() -> bool: return tom.global_position.distance_to(Vector3(8, 0, 27)) < 0.2, "Tom steht bereit", 15.0)
	await wait(0.5)
	check(not game.worker.can_whack(), "aus 8 m schubst der Hammer nicht")
	check(game.prank.take_out(), "Gewehr in der Hand")
	p.face(tom.global_position + Vector3(0, 1, 0))
	await wait(0.4)
	game.prank.fire()
	await until(func() -> bool: return events.size() == 1 and events[0] == [Prank.RIFLE, p.pid, tom.pid], "Schuss trifft Tom", 2.0)
	game.prank.fire()
	check(game.prank.reload > 3.0, "nachladen: %.1f s" % game.prank.reload)
	game.net.shove(Prank.RIFLE, -p.cam.global_basis.z, tom.pid, tom.global_position)       # am Nachladen vorbei gemogelt
	await wait(0.6)
	check(events.size() == 1, "der Host lässt keinen zweiten Schuss zu")
	flag("shot")
	await wait(3.6)
	game.net.shove(Prank.RIFLE, Vector3.LEFT, tom.pid, p.global_position + Vector3.LEFT * 5)
	await until(func() -> bool: return events.size() == 2, "Schuss in die Luft kommt an", 2.0)
	check(events[-1][2] == 0, "zählt aber nicht als Treffer")
	game.prank.put_away()
	game.worker.select(Plan.HAMMER)
	stand(tom.global_position + Vector3(-1.6, 0, 0))
	await wait(0.5)
	p.face(tom.global_position + Vector3(0, 1.1, 0))
	await until(func() -> bool: return game.worker.can_whack(), "Hammer kann schubsen", 3.0)
	game.worker.press()
	await until(func() -> bool: return events.size() == 3 and events[2] == [Prank.HAMMER, p.pid, tom.pid], "Hammer schubst Tom", 2.0)
	check(not game.worker.held, "der Klick hämmert nicht weiter")
	flag("whacked")
	await until(func() -> bool: return seen("peace") and game.site.peaceful, "friedlich kommt an")
	game.net.set_peaceful(false)
	game.menu.open(true, "Team")
	check(game.site.peaceful and game.menu._peace.disabled, "ein Gast kann es nicht umstellen")
	await wait(0.2)
	check(not game.worker.can_whack() and not game.prank.take_out(), "weder Hammer noch Gewehr gehen")
	await wait(4.0)
	game.net.shove(Prank.RIFLE, (tom.global_position - p.global_position).normalized(), tom.pid, tom.global_position)
	await wait(0.6)
	check(events.size() == 3, "auch geschummelt nicht")
	flag("over")
	await until(func() -> bool: return seen("far"), "Host ist weit weg")
	stand(Vector3(0, 0, 30))
	await wait(1.5)
	await funk(1.0)
	flag("spoken")
	await until(func() -> bool: return seen("near"), "Tom kommt näher", 15.0)
	await wait(0.5)
	await funk(0.8)
	await until(func() -> bool: return seen("done"), "Tom ist fertig", 10.0)


## Mit gedrückter Funktaste sprechen, das Mikrofon selbst bleibt aus
func funk(seconds: float) -> void:
	game._radio(true)
	check(game.mic.radio and not game.mic.enabled, "Funk an, Mikrofon aus")
	await talk(seconds)
	game._radio(false)
	await wait(0.4)
	check(not game.mic.radio, "Funk wieder aus")


func talk(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		var part := PackedVector2Array()
		for i in 800:
			part.append(Vector2.ONE * 0.3 * sin((t + i / 16000.0) * TAU * 220.0))
		game.mic.feed(part, 16000.0)
		t += 0.05
		await wait(0.05)


func _tom() -> void:
	game.start.player_name = "Tom"
	await _join_in()
	await until(func() -> bool: return seen("ready"), "Host ist bereit", 25.0)
	var p: Player = game.player
	var hurt := [0, 0]
	p.crashed.connect(func(_h: float) -> void: hurt[0] += 1)
	p.dropped.connect(func(_h: float) -> void: hurt[1] += 1)
	var home := Vector3(8, 0, 27)
	stand(home)
	var before := [game.site.money, game.site.players[p.pid].bag.duplicate()]
	await until(func() -> bool: return events.size() >= 1, "Tom wird getroffen", 25.0)
	await wait(1.2)
	check(p.global_position.x - home.x > 1.0 and p.global_position.x - home.x < 4.0, "weggeschubst: %.2f m" % (p.global_position.x - home.x))
	check(before == [game.site.money, game.site.players[p.pid].bag], "nichts verloren")
	await until(func() -> bool: return events.size() >= 3, "Hammer trifft Tom", 25.0)
	var at := p.global_position
	await wait(1.0)
	check(p.global_position.distance_to(at) > 0.4, "kleiner Schubs: %.2f m" % p.global_position.distance_to(at))
	# Sturz nach einem Schubs tut nicht weh, ohne Schubs schon
	hurt.fill(0)
	stand(Vector3(8, 6, 32))
	check(p.shove(Vector3.RIGHT, true), "Schubs in 6 m Höhe")
	await wait(0.2)
	await until(func() -> bool: return p.is_on_floor(), "gelandet", 4.0)
	await wait(0.2)
	check(p.stun <= 0.0 and hurt == [0, 0], "nicht benommen, Glas bliebe heil")
	await wait(1.5)
	stand(Vector3(8, 6, 32))
	await wait(0.2)
	await until(func() -> bool: return p.is_on_floor(), "ohne Schubs gelandet", 4.0)
	await wait(0.2)
	check(p.stun > 0.0 and hurt == [1, 1], "ein eigener Sturz tut weiter weh")
	await until(func() -> bool: return seen("far"), "Host ist weit weg", 30.0)
	stand(Vector3(0, 0, -20))
	await until(func() -> bool: return seen("spoken"), "Mia hat gefunkt", 15.0)
	var m := mate("Mia")
	check(m.radio.received > 15 and m.voice.received == 0, "50 m entfernt nur über Funk: %d Pakete" % m.radio.received)
	stand(Vector3(3, 0, 30))
	await wait(0.8)
	var was := m.radio.received
	flag("near")
	await until(func() -> bool: return m.voice.received > 10, "daneben hört man sie direkt", 6.0)
	check(m.radio.received == was, "und nicht doppelt")
	await wait(0.6)
	flag("done")
	await wait(1.0)


# --- Bilder ---

func shot(name: String, frames := 25) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/p_%s.jpg" % name, 0.9)


## Ohne user=: Gewehr, Zielfernrohr, Funkgerät und Menü ansehen
func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var p: Player = game.player
	var s: Site = game.site
	var net: Net = game.net
	s.players[p.pid].up.merge({"sn": true, "wt": true})
	stand(Vector3(6, 0, 28))
	var all := []
	for i in 3:
		var r := Robot.new(Robot.COLORS[i + 1])
		game.add_child(r)
		r.position = Vector3(4.6 + i * 1.3, 0, 25.2)
		r.rotation.y = PI + [0.5, 0.0, -0.9][i]
		var on := {}
		for u in Robot.VISIBLE:
			on[u] = u == "wt" or i == 1 and u in ["v1", "v2", "t0"]
		r.equip(on, [0, 0, 0])
		r.rifle = i != 1
		r.on_air = i == 1
		r.pitch = [0.0, 0.0, 0.35][i]
		all.append(r)
	var run := func(d: float) -> void:
		for r: Robot in all:
			r.animate(d)
	get_tree().process_frame.connect(func() -> void: run.call(0.016))
	p.face(Vector3(5.9, 1.1, 25))
	await shot("figuren", 60)
	stand(Vector3(6.2, 0, 26.5))
	p.face(Vector3(5.9, 1.25, 25.2))
	await shot("funk")
	stand(Vector3(6, 0, 34))
	p.face(Vector3(5.9, 1.1, 25))
	game.prank.take_out()
	await shot("hand", 40)
	Engine.time_scale = 0.05          # Zeitlupe, sonst ist der Schaumball zu schnell für ein Bild
	game.prank.fire()
	await shot("schuss", 20)
	await shot("wolke", 75)
	stand(Vector3(10, 0, 30))
	p.face(Vector3(6, 1.4, 29.5))
	game.prank.put_away()
	game.prank._fly(Vector3(6, 1.4, 33), Vector3(6, 1.4, 25))
	await shot("seite", 25)
	Engine.time_scale = 1.0
	game.prank.aiming = true
	await shot("zielen", 40)
	game.prank.put_away()
	game.gadgets.current = "sn"
	game.wheel.start()
	await shot("rad", 60)
	game.wheel.cancel()
	net.me()
	net.state = Net.HOST
	p.on_air = true
	p.pitch = -1.1
	await shot("selbst")
	p.on_air = false
	p.active = false
	game.menu.sandbox = true
	game.menu.open(true)
	await shot("menue")
	game.menu.visible = false
	game.shop.open()
	game.shop._show_group("Fun")
	await shot("laden")
	net.state = Net.SOLO
