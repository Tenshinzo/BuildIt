extends Node
## Bilder der Oberfläche ohne die 3D-Welt, deshalb auch ohne Grafikkarte schnell:
## godot --path . -- run=look names=hud,shop,book,menu,start,worlds,friends,guide

var game: Node


func _ready() -> void:
	var names := "hud,shop,book,menu,start,guide"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("names="):
			names = a.trim_prefix("names=")
	DirAccess.make_dir_recursive_absolute("res://shots")
	get_viewport().disable_3d = true
	game.get_node("Post").visible = false
	var back := CanvasLayer.new()
	back.layer = -1
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.stretch_mode = TextureRect.STRETCH_SCALE
	var g := GradientTexture2D.new()
	g.fill_to = Vector2(0, 1)
	g.gradient = Gradient.new()
	g.gradient.colors = [Color(0.55, 0.70, 0.86), Color(0.34, 0.42, 0.24)]
	r.texture = g
	var photo := "res://shots/_back.jpg"      # eigenes Bild als Hintergrund, falls vorhanden
	if FileAccess.file_exists(photo):
		r.texture = ImageTexture.create_from_image(Image.load_from_file(photo))
	back.add_child(r)
	add_child(back)
	var site: Site = game.site
	var pid: int = game.player.pid
	site.money = 1264.0
	site.players[pid].bag = [12, 7, 9]
	for n in names.split(","):
		_show(n)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://shots/ui_%s.jpg" % n, 0.93)
		print("Bild ", n)
	get_tree().quit()


func _show(n: String) -> void:
	game.shop.visible = false
	game.menu.visible = false
	game.board.visible = false
	game.start.visible = false
	game.menu.tips = n == "guide"
	game.guide.enabled = n == "guide"
	game.guide.visible = n == "guide"
	game.hud.visible = n in ["hud", "guide", "shop", "book", "banner"]
	game.player.active = n in ["hud", "guide", "banner"]
	match n:
		"pay", "robots", "mates":
			var s: Site = game.site
			s.join(77)
			for u: String in ["h2", "s2", "s3", "t0"]:
				s._own(77, u)
			s._own(77, "e1")
			game.shop._group = {"pay": "Pay", "robots": "Robots", "mates": "Tools"}[n]
			game.shop.open()
		"shop":
			game.shop.open()
		"book":
			game.shop.open()
			game.shop._show_tab(false)
		"menu":
			game.menu.open(true)
		"start":
			game.start.trained = true
			game.start.show_page("main")
		"first":
			game.start.trained = false
			game.start.show_page("main")
		"game", "controls", "video", "audio", "team":
			game.menu.open(true, n.capitalize())
		"worlds", "friends", "join", "graduate":
			game.start.trained = true
			game.start.show_page(n)
		"board", "board1":
			var t: Tally = game.site.tally
			t.clear()
			t.time = 2843.0
			var names := ["Tristan", "Mia", "Tom", "Lena", "Paul", "Ida", "Ben", "Zoe"]
			var odd := ["falls", "idle", "shoves", "glass", "coffee", "marks", "jumps", "misses"]
			for i in (1 if n == "board1" else 8):
				t.named(100 + i, names[i], i)
				for q: Array in [["parts", 40.0 - i * 4], ["nuts", 900.0 - i * 90], ["walk", 1200.0 + i * 130], ["perfect", 60.0 + i * 5], ["trips", 9.0 + i], ["idle", 70.0], ["falls", 1.0], [odd[i], [9.0, 610.0, 14.0, 4.0, 5.0, 17.0, 220.0, 90.0][i]]]:
					t.add(100 + i, q[0], q[1])
			game.board.open()
		"banner":
			game.hud.announce("Walls finished", "Next: Roof")
