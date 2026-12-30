extends Node
## Der erste Start: Mehrspieler gesperrt, Tutorial startet, Überspringen gibt alles frei.
## Die Szene lädt dabei mehrmals neu, der Schritt steht deshalb an der Engine.
## godot --headless --path . -- run=first user=neu fresh

var game: Node
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)


func button(text: String, root: Node) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree():
			return b
	return null


func _ready() -> void:
	fails = Engine.get_meta("fails", 0)
	var step: int = Engine.get_meta("step", 0)
	Engine.set_meta("step", step + 1)
	var s: Start = game.start
	if step == 0:
		s.trained = false
		s.last = "0123456789abcdef0123456789abcdef"
		s.save_profile()
		s.show_page("main")
	for i in 10:
		await get_tree().process_frame
	match step:
		0:
			var hidden := "release" in OS.get_cmdline_user_args()      # so läuft die Prüfung vor jedem Release
			s.trained = true
			s.show_page("main")
			check((button("Test world", s) == null) == hidden and Plan.has_test_world() != hidden, "Testwelt ist im Release versteckt" if hidden else "Testwelt ist im Projektordner da")
			game.menu.open(false)
			var tools := button("Developer Tools", game.menu) != null
			check(tools != hidden and Plan.has_dev_tools() != hidden and ResourceLoader.exists(Plan.DEV_TOOLS) != hidden and ResourceLoader.exists(Plan.TEST_WORLD) != hidden, "Developer Tools sind im Release versteckt" if hidden else "Developer Tools sind im Projektordner da")
			game.menu.visible = false
			s.trained = false
			s.show_page("main")
			if DisplayServer.get_name() != "headless":
				for i in 90:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
				im.save_jpg("res://shots/first.jpg", 0.9)
			check(button("Join friends", s) == null, "Beitreten ist noch gesperrt")
			for what: Dictionary in [{"code": "K7M2QX"}, {"address": "127.0.0.1", "port": 1}, {"new": "x", "open": true}]:
				game._go(what)
				check(not game.playing and game.net.state == Net.SOLO and s.page == "main", "Abgewiesen: %s" % what)
			_next()
			button("Build the birdhouse", s).pressed.emit()
		1:
			check(game.tutorial and game.playing and game.player.active, "Tutorial-Welt läuft")
			check(s.last == "0123456789abcdef0123456789abcdef", "Letzte Baustelle bleibt gemerkt")
			game._invite()
			check(game.net.state == Net.SOLO, "Vogelhaus lässt sich nicht öffnen")
			game.menu.open(true)
			check(button("Friends", game.menu) == null, "Kein Freunde-Knopf im Tutorial")
			_next()
			button("Skip tutorial", game.menu).pressed.emit()
		2:
			check(not game.tutorial and not game.playing and s.page == "main", "Zurück im Startbildschirm")
			check(s.trained and button("Join friends", s) != null, "Beitreten ist frei")
			check(button("Tutorial", s) != null, "Tutorial lässt sich wiederholen")
			game._go({"new": "Test"})
			for i in 5:
				await get_tree().process_frame
			check(game.playing and game.plan.parts.size() >= 239, "Haus-Baustelle startet")
			var bird := Site.new(Plan.new(Plan.BIRDHOUSE))
			check(not game.site.from_dict(bird.to_dict()), "Vogelhaus lädt nicht als Haus")
			var old: Dictionary = game.site.to_dict()
			old.erase("kind")
			check(game.site.from_dict(old), "Alter Spielstand ohne Kennung lädt")
			game.playing = false
			Saves.discard(game.net.world_id)
			print("OK" if fails == 0 else "FEHLER: %d" % fails)
			get_tree().quit(int(fails > 0))


func _next() -> void:
	Engine.set_meta("fails", fails)
