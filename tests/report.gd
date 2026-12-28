extends Node
## Prüft das Meldefenster gegen einen kleinen Server auf diesem Rechner, nichts geht an GitHub:
## godot --headless --path . -- run=report        (mit Fenster und "bild" entsteht shots/report.jpg)

const PORT := 47614

var game: Node
var fails := 0
var server := TCPServer.new()
var status := 201
var got := {}


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)


func _process(_delta: float) -> void:
	if server.is_connection_available():
		_answer(server.take_connection())


func _answer(c: StreamPeerTCP) -> void:
	var text := ""
	while not text.ends_with("}"):
		c.poll()
		if c.get_available_bytes() > 0:
			text += c.get_utf8_string(c.get_available_bytes())
		await get_tree().process_frame
	got = JSON.parse_string(text.get_slice("\r\n\r\n", 1))
	var body := "{\"number\":7}"
	c.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [status, body.length(), body]).to_utf8_buffer())
	await get_tree().create_timer(0.2).timeout
	c.disconnect_from_host()


func _sent() -> void:
	for i in 300:
		await get_tree().process_frame
		if not game.reporter._busy:
			return


func _ready() -> void:
	server.listen(PORT, "127.0.0.1")
	await get_tree().process_frame
	var r: Reporter = game.reporter
	r.url = "http://127.0.0.1:%d/report" % PORT
	game.menu.open(true)
	game.menu.report.emit()
	check(r.visible and not game.menu.visible, "Knopf im Menü öffnet das Fenster")
	check(r._send.disabled, "Ohne Text lässt sich nichts senden")
	r._text.text = "The saw stops at C:\\Users\\Mia\\x, mail me a.b@example.com 10.0.0.1"
	r._refresh()
	var seen := r._preview.text
	check(not r._send.disabled and not ("Mia" in seen or "example.com" in seen or "10.0.0.1" in seen), "Vorschau ohne private Angaben")
	check("of %d parts done" % game.views.size() in seen and "Version " + Updater.current() in seen, "Lage im Spiel steht dabei")
	if "bild" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://shots")
		for i in 60:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://shots/report.jpg", 0.9)
	r.send()
	await _sent()
	check(got.text in seen and got.details in seen and got.version == Updater.current(), "Gesendet wird genau, was die Vorschau zeigt")
	check(r.link == Reporter.ISSUES + "7" and r._text.text.is_empty(), "Ticketnummer und Link")
	r._text.text = "Second report, with & special = signs\n" + "long ".repeat(700)
	r._with.button_pressed = false
	status = 503
	r.send()
	await _sent()
	check(got.details == "", "Technische Angaben lassen sich weglassen")
	check(r.link.begins_with(Reporter.ISSUES + "new?title=") and "special%20%3D%20signs" in r.link and r.link.length() <= Reporter.LONGEST_LINK, "Ohne Dienst: ausgefülltes Formular")
	check(r._text.text.begins_with("Second"), "Der Text bleibt dabei stehen")
	game._key(KEY_ESCAPE, true)
	check(not r.visible and game.menu.visible, "Esc führt zurück ins Menü")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))
