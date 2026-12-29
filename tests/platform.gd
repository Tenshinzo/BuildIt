extends Node
## Bilder vom Bahnhof und die Vorschaubilder der Baustellenauswahl:
## godot --path . -- run=platform names=start,built [fast]

var game: Node


func _ready() -> void:
	var names := PackedStringArray(["start"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("names="):
			names = a.trim_prefix("names=").split(",")
	RenderingServer.render_loop_enabled = false      # nur die letzten Bilder vor jeder Aufnahme zeichnen
	var fast := "fast" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://shots")
	game.playing = false
	game.menu.tips = false
	game.menu.quality = 0 if fast else 2
	if not names[0].begins_with("hall"):        # die Halle steht in der Testwelt, mit kind=test
		game._switch(Plan.HOUSE if names[0].begins_with("house") else Plan.STATION)
	game.site.join(game.player.pid)
	game._settings()
	if fast:
		game.world.env.volumetric_fog_enabled = false
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = 1.0
	game._enter(Vector3(0.2, 0, 28.5))
	game.player.active = false
	game.worker.visible = false          # Bilder ohne Werkzeug
	for n in names:
		await _shot(n, fast)
	get_tree().quit()


func _build(stage: int, extra: int) -> void:
	var s: Site = game.site
	for m in 3:
		s.players[s.players.keys()[0]].bag[m] = 9999
	while s.stage < stage or extra > 0:
		var id := -1
		for p in s.plan.parts:
			if s.is_open(p.id):
				id = p.id
				break
		if id < 0:
			break
		extra -= int(s.stage >= stage)
		while not s.is_done(id):
			s.push(s.players.keys()[0], id)
	s.field._roll_out()


## x, z im Levelplan
func _view(from: Vector3, to: Vector3) -> void:
	var p: Player = game.player
	p.set_physics_process(false)
	p.global_position = Station.TO * from - Vector3(0, Player.EYE, 0)
	p.reset_physics_interpolation()
	p.face(Station.TO * to)


func _shot(name: String, fast: bool) -> void:
	game.hud.visible = false
	game.guide.visible = false
	match name:
		"start": _view(Vector3(13.8, 1.7, -10), Vector3(20, 0.6, 3))
		"wide":
			_view(Vector3(2, 9, -6), Vector3(34, 0, 8))
		"stage1":
			_build(1, 0)
			_view(Vector3(10, 2.6, 5.4), Vector3(24, 1.6, 2.0))
		"bench":
			_build(1, 0)
			_view(Vector3(21.6, 1.9, 4.2), Vector3(20, 1.0, 1.2))
		"holo2":
			_build(1, 0)
			_view(Vector3(12, 3.0, 4), Vector3(24, 0.2, 10))
		"half":
			_build(0, 214)
			_view(Vector3(10, 2.6, 5.4), Vector3(22, 1.6, 2.0))
		"track":
			_build(1, 100)
			_view(Vector3(11, 2.4, 5.5), Vector3(16, 0.4, 8.2))
		"done":
			_build(2, 0)
			_view(Vector3(6.2, 3.0, 4.2), Vector3(24, 1.3, 9.5))
		"car":
			_build(2, 0)
			_view(Vector3(12.6, 2.4, 5.2), Vector3(10.4, 1.1, 8.0))
		"air":
			_build(2, 0)
			_view(Vector3(0, 12, -10), Vector3(32, 0, 9))
		"hall":
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(1.5, 0.56, -13.5)
			game.player.face(Vector3(-3.0, 7.5, -30))
		"hallout":
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(-27, 0.5, 3)
			game.player.face(Vector3(0, 7, -22))
		"pick":
			game.start.show_page("pick")
		"card":
			_build(2, 0)
			_view(Vector3(6.6, 2.7, 4.9), Vector3(24, 1.7, 7.4))
			game.player.cam.fov = 60.0
		"housecard":
			_build(5, 0)
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(7.8, 0.6, 9.4)
			game.player.face(Vector3(1.4, 2.0, 0))
	game.site.clock = 0.62 if name.ends_with("card") else 0.40
	for i in 200:
		await get_tree().process_frame
	print(name, " bereit nach ", Time.get_ticks_msec(), " ms")
	RenderingServer.render_loop_enabled = true
	for i in 1 if fast else 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	im.save_png("res://shots/%s.png" % name)
	print(name, " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " Zeichenaufrufe, ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " Dreiecke")
