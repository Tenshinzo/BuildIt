extends Node
## Mehrspieler mit echten Fenstern auf einem PC. Drei Programme gleichzeitig starten:
## godot --headless --path . -- run=net user=host
## godot --headless --path . -- run=net user=mia
## godot --headless --path . -- run=net user=tom     (hat denselben Schlüssel wie der Host, wie ein zweites Fenster)
## Mit code=1 läuft alles über die Vermittlung aus project.godot oder BUILDIT_LOBBY statt übers lokale Netz.

var game: Node
var me := ""
var fails := 0
var code := false
var born := int(Time.get_unix_time_from_system() - Time.get_ticks_msec() * 0.001) - 2


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("user="):
			me = a.trim_prefix("user=")
		code = code or a == "code=1"
	if not code:
		# Ohne Vermittlung öffnet der Host im lokalen Netz.
		ProjectSettings.set_setting("buildit/lobby", "")
	game.menu.tips = false
	Engine.max_fps = 60
	await get_tree().process_frame
	await call("_" + me)
	if me != "" and is_inside_tree():
		print("%s: %s" % [me, "OK" if fails == 0 else "FEHLER: %d" % fails])
		get_tree().quit(int(fails > 0))


func check(ok: bool, what: String) -> void:
	print("%s %s: %s" % ["ok     " if ok else "FEHLER ", me, what])
	fails += int(not ok)


func until(what: Callable, text: String, limit := 12.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < limit * 1000.0:
		if what.call():
			check(true, text + "  (%d ms)" % (Time.get_ticks_msec() - t))
			return true
		await get_tree().process_frame
	check(false, text)
	return false


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func flag(name: String) -> void:
	FileAccess.open("user://flag_" + name, FileAccess.WRITE).store_string(game.online.code)


func seen(name: String) -> bool:
	# Zettel aus einem früheren Lauf zählen nicht.
	var path := "user://flag_" + name
	return FileAccess.file_exists(path) and FileAccess.get_modified_time(path) >= born


func mate(name: String) -> Mate:
	for pid: int in game.net.people:
		if game.net.people[pid].name == name and game.net.mates.has(pid):
			return game.net.mates[pid]
	return null


## Spricht einen Ton ins Mikrofon, ohne das echte anzufassen
func talk(seconds: float) -> void:
	game.mic.enabled = true
	var t := 0.0
	while t < seconds:
		var part := PackedVector2Array()
		for i in 800:
			part.append(Vector2.ONE * 0.3 * sin((t + i / 16000.0) * TAU * 220.0))
		game.mic.feed(part, 16000.0)
		t += 0.05
		await wait(0.05)
	game.mic.enabled = false


func finish(stage: int) -> void:
	var s: Site = game.site
	while s.stage < stage:
		for p in s.plan.parts:
			if s.stage < stage and s.is_open(p.id):
				while not s.is_done(p.id):
					s.push(game.player.pid, p.id)


func _host() -> void:
	var glass := [0]
	game.panes.child_entered_tree.connect(func(n: Node) -> void: glass[0] += int(n is AudioStreamPlayer3D))
	for f in ["open", "tom_in", "gave", "arm", "push", "map", "fell", "stage", "tom_back", "far", "mia_far", "away", "near", "spoken", "again"]:
		DirAccess.remove_absolute("user://flag_" + f)
	for d in ["host", "mia", "tom"]:
		if DirAccess.dir_exists_absolute("user://test_worlds_" + d):
			for f in DirAccess.get_files_at("user://test_worlds_" + d):
				DirAccess.remove_absolute("user://test_worlds_%s/%s" % [d, f])
	game.start.player_name = "Tristan"
	game.start.color = 0
	check(game.start.visible and not game.playing, "Startbildschirm ist offen")
	game.start.play.emit({"new": "Testhaus"})
	var s: Site = game.site
	var pid: int = game.player.pid
	s.money = 500.0
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	if code:
		check(game.online.code.length() == 6, "Einladungscode %s" % game.online.code)
	flag("open")
	await until(func() -> bool: return game.net.people.size() == 3, "zwei Gäste sind da", 25.0)
	var colors := game.net.people.values().map(func(p: Dictionary) -> int: return p.color) as Array
	check(colors[0] != colors[1] and colors[1] != colors[2] and colors[0] != colors[2], "drei verschiedene Helmfarben %s" % [colors])
	game.player.global_position = Vector3(0, 0, 26)
	await until(func() -> bool: return s.is_done(1), "Stein von Mia ist auch hier fertig")
	await until(func() -> bool: return s.money > 440.0 and s.money < 448.0, "gemeinsame Kasse nach Mias Kauf")
	check(not s.has(pid, "h2"), "Mias Hammer gehört nur Mia")
	check(s.panes.size() == 1 and s.panes.values()[0].at.origin.distance_to(Vector3(4, 0, 26)) < 0.01, "Mias Scheibe steht auch hier")
	await until(func() -> bool: return s.players[pid].bag[0] == 3, "drei Steine von Mia bekommen")
	await until(func() -> bool: return game.flow._made > 0, "Material fliegt sichtbar", 2.0)
	flag("gave")
	await until(func() -> bool: return mate("Mia").robot.spot.size() == 3 and mate("Mia").robot.action == Plan.HAMMER, "Mias Hammer liegt an der Arbeitsstelle")
	var m := mate("Mia")
	check(m.robot.spot[0].distance_to(m.global_position + Vector3(0, 1.5, 0)) < Worker.REACH + 0.5, "in Reichweite: %.2f m" % m.robot.spot[0].distance_to(m.global_position))
	check(m.robot.tier == 1 and m.robot._gear_key.begins_with("[1, 0, 0]"), "Mia trägt den gekauften Hammer")
	flag("arm")
	var mia: int = m.pid
	s._own(pid, "vk")
	s._own(mia, "r1")
	await until(func() -> bool: return s.field.count(Field.CRATE) == 1, "Mias Kiste steht auch hier")
	await until(func() -> bool: return m.robot.haul and s.field.hauling(mia) >= 0 and s.field.load_of(s.field.hauling(mia)) == 5, "Tristan sieht Mia die Kiste tragen und füllen")
	s._own(mia, "ik")
	check(not s.field.grab(pid, s.field.hauling(mia)), "Eine getragene Kiste lässt sich nicht wegnehmen")
	flag("push")
	await until(func() -> bool: return s.field.maps.has(mia) and game.chart._open.has(mia) and game.chart._open[mia].progress >= 1.0, "Mias Karte liegt auch hier ausgerollt")
	flag("map")
	await until(func() -> bool: return seen("mia_far"), "Mia ist weit weg")
	check(glass[0] == 2, "Tristan hört Mia das Glas nehmen und abstellen: %d" % glass[0])
	await wait(1.0)
	check(s.players[pid].bag[0] == 3, "Weitergeben geht nur aus der Nähe")
	await until(func() -> bool: return mate("Tom") and mate("Tom").robot.stunned, "Tom sitzt benommen am Boden")
	finish(2)
	check(s.stage == 2, "zwei Abschnitte gebaut")
	await until(func() -> bool: return seen("tom_back"), "Tom ist zurück", 25.0)
	check(s.players.size() == 3, "Tom hat noch dieselbe Nummer, %d Spieler im Stand" % s.players.size())
	game.player.global_position = Vector3(0, 0, -20)
	await wait(0.6)
	flag("away")
	await until(func() -> bool: return seen("spoken"), "Tom hat gesprochen")
	check(mate("Tom").voice.received == 0, "46 m entfernt hört man nichts")
	game.player.global_position = Vector3(2, 0, 26)
	await wait(0.6)
	flag("near")
	await until(func() -> bool: return mate("Tom").voice.received > 10, "daneben hört man Tom")
	await until(func() -> bool: return mate("Tom").robot.talking, "Toms Mund bewegt sich")
	var tom := mate("Tom").pid
	game.net.muted[tom] = true
	await wait(0.3)
	var heard: int = mate("Tom").voice.received
	await wait(0.5)
	check(mate("Tom").voice.received == heard, "stummgeschaltet kommt nichts mehr an")
	await until(func() -> bool: return seen("again"), "Tom ist fertig")
	await talk(2.0)
	await wait(0.5)
	game.save()


func _join_in() -> void:
	await until(func() -> bool: return seen("open"), "Host ist bereit", 20.0)
	game.start.show_page("join")
	if code:
		game.start.play.emit({"code": Online.tidy(FileAccess.get_file_as_string("user://flag_open").to_lower())})
	else:
		await until(func() -> bool: return not game.lan.sessions.is_empty(), "Baustelle im Netz gefunden")
		var x: Dictionary = game.lan.sessions.values()[0]
		check(x.name == "Testhaus", "heißt %s" % x.name)
		game.start.play.emit({"address": x.address, "port": x.port})
	await until(func() -> bool: return game.playing and game.net.state == Net.GUEST, "beigetreten", 20.0)


func _mia() -> void:
	game.start.player_name = "Mia"
	game.start.color = 0
	await _join_in()
	var s: Site = game.site
	var pid: int = game.player.pid
	await until(func() -> bool: return game.net.people.size() == 3, "alle drei da", 20.0)
	check(s.money == 500.0, "Kasse kommt an")
	game.player.global_position = Vector3(1.5, 0, 26)
	check(s.take(pid, 0, 10) == 10, "Steine erbeten")
	await until(func() -> bool: return s.players[pid].bag[0] == 10, "Steine sind da")
	while not s.is_done(1):
		s.work(pid, 1, Plan.HAMMER, 0.5, 1.0)
		await wait(0.08)
	check(true, "Stein ist fertig")
	s.pane_take(pid)
	await until(func() -> bool: return s.carrying(pid) >= 0, "Glas in Mias Händen")
	s.pane_drop(pid, Transform3D(Basis(), Vector3(4, 0, 26)))
	await until(func() -> bool: return s.carrying(pid) < 0 and s.panes.size() == 1, "Glas abgestellt")
	s.buy(pid, "h2")
	await until(func() -> bool: return s.has(pid, "h2"), "Hammer gekauft")
	var tris := mate("Tristan")
	await until(func() -> bool: return tris.visible and tris.global_position.distance_to(Vector3(0, 0, 26)) < 0.3, "Tristan steht am Lager")
	s.give(pid, tris.pid, 0, 3)
	await until(func() -> bool: return seen("gave"), "Übergabe hat geklappt")
	await until(func() -> bool: return game.flow._made > 0, "Material fliegt sichtbar", 2.0)
	for p in s.plan.parts:           # wirklich hinstellen und hämmern, die anderen sehen Arm und Stelle
		if s.is_open(p.id) and s.act(p.id) == Plan.HAMMER:
			game.player.global_position = p.xform.origin * Vector3(1, 0, 1) + Vector3(signf(p.xform.origin.x) * 1.3, 0, 0)
			game.player.face(p.xform.origin)
			break
	game.worker.select(Plan.HAMMER)
	await wait(0.3)
	game.worker.press()
	await until(func() -> bool: return seen("arm"), "Tristan sieht Mia hämmern")
	game.worker.release()
	var f := s.field
	await until(func() -> bool: return s.has(pid, "vk") and f.bots.size() == 1, "Kiste ist gekauft und Mias Robo da")
	f.place(pid, Field.CRATE, Transform3D(Basis(), Vector3(3, 0, 24)))
	await until(func() -> bool: return f.count(Field.CRATE) == 1, "Kiste steht")
	f.grab(pid, f.things.keys()[0])
	await until(func() -> bool: return game.player.hauling, "Mia trägt die Kiste")
	var bag: Array = s.players[pid].bag.duplicate()
	s.take(pid, 1, 5)
	await until(func() -> bool: return f.load_of(f.hauling(pid)) == 5 and s.players[pid].bag == bag, "Mia füllt sie am Lager")
	await until(func() -> bool: return seen("push"), "Tristan hat es gesehen")
	f.let_go(pid, Transform3D(Basis(), Vector3(5, 0, 24)))
	await until(func() -> bool: return not game.player.hauling, "Kiste abgestellt")
	await until(func() -> bool: return s.has(pid, "ik"), "Mia hat die Karte")
	f.unroll(pid, Transform3D(Basis(), game.player.global_position))
	await until(func() -> bool: return seen("map"), "Tristan liest die Karte mit")
	f.roll_up(pid)
	game.player.global_position = Vector3(20, 0, 26)
	await wait(0.7)
	s.give(pid, tris.pid, 0, 2)
	flag("mia_far")
	await until(func() -> bool: return s.stage == 2, "zwei Abschnitte weiter", 20.0)
	check(game.yard._scaffold != null, "Gerüst steht")
	var id: String = game.net.world_id
	await until(func() -> bool: return mate("Tom") != null and mate("Tom").voice.received > 10, "Mia hört Tom aus 20 m", 25.0)
	var db := mate("Tom").voice.volume_db
	check(db < -6.0 and db > -14.0, "leiser als daneben: %.1f dB" % db)
	game.net.ended.connect(func(why: String) -> void:
		var w := Saves.read(id)
		check(not w.is_empty() and w.name == "Testhaus" and w.people.size() == 3, "Baustelle bleibt auch bei Mia gespeichert: %s, %s" % [why, w.get("people", {}).size()])
		var copy := Site.new(s.plan)
		check(copy.from_dict(w.site) and copy.stage == 2 and copy.has(pid, "h2"), "Spielstand ist vollständig")
		print("mia: %s" % ("OK" if fails == 0 else "FEHLER"))
		(Engine.get_main_loop() as SceneTree).quit(int(fails > 0)), CONNECT_ONE_SHOT)
	await wait(40.0)
	check(false, "Host geht")


func _tom() -> void:
	var again := Engine.has_meta("again")
	game.start.player_name = "Tom"
	game.start.color = 5
	var f := ConfigFile.new()
	for i in 200:
		if f.load("user://test_host.cfg") == OK and f.has_section("player"):
			break
		await wait(0.05)
	game.start.key = f.get_value("player", "key")
	await _join_in()
	if again:
		check(game.player.pid == Engine.get_meta("again"), "gleiche Nummer wie vorher")
		check(game.site.stage == 2 and game.yard._scaffold != null, "später Beitretende sehen den ganzen Bau")
		flag("tom_back")
		await until(func() -> bool: return game.net.people.size() == 3, "wieder zu dritt")
		game.player.global_position = Vector3(0, 0, 26)
		await until(func() -> bool: return seen("away"), "Host ist weit weg")
		await talk(1.0)
		flag("spoken")
		await until(func() -> bool: return seen("near"), "Host ist nah")
		await talk(2.5)
		flag("again")
		await until(func() -> bool: return mate("Tristan").voice.received > 10, "Tom hört den Host")
		return
	check(game.player.pid != Net.pid_of(game.start.key), "zweites Fenster bekommt eine eigene Nummer")
	await until(func() -> bool: return game.site.is_done(1), "sieht Mias fertigen Stein", 30.0)
	await until(func() -> bool: return seen("mia_far"), "Mia ist weit weg", 20.0)
	game.player.global_position = Vector3(6, 5.0, 26)
	await until(func() -> bool: return game.player.stun > 0.0, "Sturz aus 5 m macht benommen")
	check(not game.player.can_act(), "kann solange nichts tun")
	await until(func() -> bool: return game.player.stun <= 0.0, "steht wieder auf")
	game.player.global_position = Vector3(6, 1.6, 26)
	await wait(1.2)
	check(game.player.stun <= 0.0, "Sprung aus 1,6 m ist harmlos")
	await until(func() -> bool: return game.site.stage == 2, "zwei Abschnitte weiter")
	Engine.set_meta("again", game.player.pid)
	me = ""
	game._go({})
