extends "res://tests/net.gd"
## Textchat mit echten Tastenereignissen. Drei Programme gleichzeitig: godot --headless --path . -- run=chat user=host   (dazu mia, tom)
## Bilder ohne Netz: godot --path . -- run=chat

var got := []


func _ready() -> void:
	if "user=" not in " ".join(OS.get_cmdline_user_args()):
		await get_tree().process_frame
		await _pictures()
		get_tree().quit()
		return
	game.net.said.connect(func(pid: int, text: String) -> void: got.append([game.net.people[pid].name, text]))
	await super()


func key(code: Key, on := true, echo := false, letter := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	e.echo = echo
	e.unicode = letter if on else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(code: Key, letter := 0) -> void:
	key(code, true, false, letter)
	await get_tree().process_frame
	key(code, false)
	await get_tree().process_frame


func enter() -> void:
	await tap(KEY_ENTER)


func texts() -> Array:
	return got.map(func(g: Array) -> String: return g[1])


func _host() -> void:
	for f in ["open", "ready", "typed", "far", "flood", "tom", "bye"]:
		DirAccess.remove_absolute("user://flag_" + f)
	game.start.player_name = "Tristan"
	game.start.play.emit({"new": "Testhaus"})
	await wait(0.5)
	game.start.back.emit()
	await enter()
	check(not game.chat.typing and game.player.active, "allein öffnet Enter keinen Chat")
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return game.net.people.size() == 3, "zwei Gäste sind da", 25.0)
	game.start.back.emit()
	game.player.jump_to(Vector3(0, 0, -34))
	game.site._own(mate("Mia").pid, "wt")
	await wait(0.5)
	flag("ready")
	await until(func() -> bool: return "Grüße, wqe fgß" in texts(), "Host liest Mia aus der Ferne", 25.0)
	await until(func() -> bool: return seen("flood"), "Flut ist durch", 25.0)
	await wait(0.5)
	check(texts().filter(func(t: String) -> bool: return t.begins_with("flut")).size() == Net.CHAT_BURST, "Host lässt nur %d Zeilen auf einmal durch" % Net.CHAT_BURST)
	check(texts().all(func(t: String) -> bool: return t.length() <= Net.CHAT_LENGTH), "zu lange Zeile kommt nicht an")
	check(game.chat._box.get_child_count() <= Chat.LINES, "alte Zeilen fallen weg")
	await until(func() -> bool: return seen("tom"), "Tom ist fertig", 25.0)
	await wait(1.5)              # die Gäste sind dann weg
	await enter()
	check(game.chat.typing, "Host schreibt gerade")
	game.net.leave()
	await get_tree().process_frame
	check(not game.chat.typing and game.player.active, "Verbindung weg: Chat zu, Spiel geht weiter")
	await wait(1.0)


func _mia() -> void:
	game.start.player_name = "Mia"
	await _join_in()
	await until(func() -> bool: return seen("ready") and game.site.has(game.player.pid, "wt"), "bereit", 25.0)
	var p: Player = game.player
	p.jump_to(Vector3(0, 0, 32))
	await wait(0.5)
	key(KEY_W)
	key(KEY_Q)
	await wait(0.4)
	check(p.global_position.z < 31.0 and p.on_air, "läuft und funkt")
	key(KEY_ENTER)
	check(game.chat.typing and not p.on_air and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless" and game.chat.typing and not p.on_air, "Enter öffnet den Chat und beendet das Funken")
	key(KEY_ENTER, true, true)
	await wait(0.4)
	check(game.chat.typing, "gehaltenes Enter schließt ihn nicht wieder")
	var at := p.global_position
	var tool: int = game.worker.tool
	var clock: float = game.site.clock
	key(KEY_ENTER, false)
	await wait(0.4)
	check(p.global_position.distance_to(at) < 0.01, "gehaltenes W bewegt niemanden mehr")
	key(KEY_W, false)
	key(KEY_Q, false)
	for c in "Grüße, wqe fgß":
		await tap(OS.find_keycode_from_string(c.to_upper()) if c.to_upper() in "GRWQEF" else KEY_SPACE if c == " " else KEY_UNKNOWN, c.unicode_at(0))
	for k: Key in [KEY_2, KEY_M, KEY_B, KEY_C, KEY_V, KEY_T]:
		await tap(k, OS.get_keycode_string(k).unicode_at(0))
	check(game.chat._edit.text == "Grüße, wqe fgß2MBCVT", "Text steht im Feld: " + game.chat._edit.text)
	check(p.global_position.distance_to(at) < 0.01 and game.worker.tool == tool and not game.mic.enabled and not p.on_air and not game.prank.out and p.unroll < 0.0, "keine Taste löst im Spiel etwas aus")
	check(game.site.clock != clock, "das Spiel läuft weiter")
	for i in 6:
		await tap(KEY_BACKSPACE)
	key(KEY_SPACE, true, false, 32)      # beim Absenden noch gehalten
	key(KEY_BACKSPACE)
	key(KEY_BACKSPACE, false)
	await enter()
	await wait(0.4)
	check(not game.chat.typing and p.active, "Enter sendet und schließt")
	check(p.is_on_floor() and p.global_position.distance_to(at) < 0.01, "noch gehaltene Leertaste springt nicht")
	key(KEY_SPACE, false)
	await wait(0.1)
	key(KEY_W)
	await wait(0.3)
	key(KEY_W, false)
	check(p.global_position.distance_to(at) > 0.3, "danach läuft man wieder")
	check(["Mia", "Grüße, wqe fgß"] in got, "eigene Zeile kommt vom Host zurück: %s" % [got])
	await enter()
	await tap(KEY_X, 120)
	await tap(KEY_ESCAPE)
	await wait(0.2)
	check(not game.chat.typing and not game.menu.visible and got.size() == 1, "Esc schließt ohne Senden und ohne Menü")
	flag("typed")
	await wait(Net.CHAT_TIME)
	# Am eigenen Zähler vorbei: Der Host muss selbst prüfen
	for i in 12:
		game.net._say.rpc_id(1, "flut %d" % i)
	game.net._say.rpc_id(1, "x".repeat(5000))
	await wait(1.0)
	flag("flood")
	await until(func() -> bool: return seen("tom"), "Schluss", 30.0)


func _tom() -> void:
	game.start.player_name = "Tom"
	await _join_in()
	await until(func() -> bool: return seen("ready"), "bereit", 25.0)
	game.player.jump_to(Vector3(30, 0, 0))
	await until(func() -> bool: return ["Mia", "Grüße, wqe fgß"] in got, "Tom liest mit, weit weg und ohne Funkgerät", 25.0)
	await until(func() -> bool: return seen("flood"), "Flut ist durch", 25.0)
	await enter()
	var e: LineEdit = game.chat._edit
	e.insert_text_at_caret("[b]fett[/b]\n\t[url]a[/url]" + char(0x202E) + "ä".repeat(400))       # dieselbe Stelle wie beim Einfügen
	check(e.text.length() <= Net.CHAT_LENGTH, "Einfügen wird gekürzt: %d Zeichen" % e.text.length())
	await enter()
	await until(func() -> bool: return got.any(func(g: Array) -> bool: return g[0] == "Tom"), "Toms Zeile ist da", 4.0)
	var line: RichTextLabel = game.chat._box.get_child(-1)
	var shown := line.get_parsed_text()
	check(shown.begins_with("Tom:  [b]fett[/b]") and char(0x202E) not in shown and "\n" not in shown, "nur reiner Text: " + shown.left(40))
	game.net.muted[mate("Mia").pid] = true
	check(line.modulate.a == 1.0, "neue Zeile ist zu sehen")
	await wait(Chat.STAY + 0.3)
	check(line.modulate.a == 0.0, "nach %d s ausgeblendet" % Chat.STAY)
	flag("tom")


# --- Bilder ---

func shot(name: String) -> void:
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/c_%s.jpg" % name, 0.9)


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var net: Net = game.net
	net.me()
	net.state = Net.HOST
	game.site.players[game.player.pid].up["wt"] = true
	for i in 7:
		net.people[100 + i] = {"name": ["Mia", "Tom", "Ben", "Lea", "Kim", "Max", "Ida"][i], "color": i + 1}
	game.hud.show_people(net)
	net.said.emit(101, "Can somebody bring me wood? I am on the roof")
	net.said.emit(102, "On my way")
	net.said.emit(103, "I am cutting the last beams for the second floor, then I can help you with the windows. Please leave the glass where it is until I am back.")
	await shot("neu")
	for i in 7:
		net.said.emit(101 + i % 6, "Zeile %d mit äöüß" % i)
	game._key(KEY_ENTER, true)
	game.chat._edit.text = "Schöne Grüße vom Gerüst"
	await shot("offen")
	game.chat.close()
	game.player.active = false
	game.menu.open(true)
	await shot("menue")
	net.state = Net.SOLO
