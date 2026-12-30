extends Node
## Macht Bilder von festen Stellen und misst die Bildrate. Aufruf über main.gd:
## godot --path . -- run=shots names=yard,room quality=2

var game: Node
var opts := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		opts[q[0]] = q[1] if q.size() > 1 else ""
	game.menu.tips = opts.has("tips")
	game.menu.quality = int(opts.get("quality", "2"))
	game._settings()
	if opts.has("native"):
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = 1.0
		get_viewport().use_taa = true
	Engine.max_fps = 0
	game.arrival.running = true      # die Zwischensequenz soll nicht dazwischenkommen
	game.arrival.set_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute("res://shots")
	var t0 := Time.get_ticks_msec()
	for n in opts.get("names", "yard").split(","):
		await _shot(n)
	print("fertig nach %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()


## Alles bis Abschnitt "stage" fertig und darin "extra" Teile. Schon Gebautes zählt mit.
func _build(stage: int, extra := 0) -> void:
	var s: Site = game.site
	extra -= s.stage_progress(stage).x if stage < s.plan.stages.size() and s.stage == stage else 0
	for m in 3:
		s.players[1].bag[m] = 9999
	while s.stage < stage or extra > 0:
		var id := -1
		for p in s.plan.parts:
			if s.is_open(p.id):
				id = p.id
				break
		if id < 0:
			break
		if s.stage >= stage:
			extra -= 1
		while not s.is_done(id):
			s.push(1, id)
	for m in 3:
		s.players[1].bag[m] = 10


## Alle Platzhalter voll, dazu ein wartender Zug, mit der Angabe "deco". Mit trains=4 steht auf jedem Gleis einer.
func _deco() -> void:
	var f: Freight = game.site.field.freight
	if not opts.has("deco") or not f.pieces.is_empty():
		return
	for k in Freight.SPOTS.size():
		var c := Freight.choices(k)
		f.pieces[k + 1] = {"item": c[k % c.size()], "state": Freight.PLACED, "spot": k, "by": 0, "at": Freight.spot_at(game.plan, k)}
	for k in int(opts.get("trains", "1")):
		f.pieces[5 + k].state = Freight.RIDING
		f.trains[k] = {"piece": 5 + k, "t": Freight.ARRIVE}


func _open(act: int) -> int:
	for p in game.site.plan.parts:
		if game.site.is_open(p.id) and game.site.act(p.id) == act:
			return p.id
	return -1


func _stand(at: Vector3, look: Vector3) -> void:
	var p: Player = game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	p.face(look)


func _shot(name: String) -> void:
	var p: Player = game.player
	var w: Worker = game.worker
	var wait := 240
	game.hud.visible = true
	match name:
		"yard":
			_stand(Vector3(0.6, 0, 28.5), Vector3(0.4, 1.0, 10))
		"bench":
			_stand(Vector3(-0.3, 0, 21.2), Vector3(-2.9, 1.1, 22.0))
		"empty":
			_stand(Vector3(2.2, 0, 8.2), Vector3(0, 1.4, 0))
		"hammer":
			_stand(Vector3(1.6, 0, 5.0), Vector3(0.9, 0.2, 3.2))
			w.select(0)
			wait = 60
		"saw":
			_build(0, 24)
			w.select(1)
			_stand(Vector3(0.6, 0, 0.6), Vector3(0, 0.2, -0.65))
			var id := _open(Plan.SAW)
			var c: Dictionary = game.views[id].cut_spot(p.global_position + Vector3(0, 1.6, 0))
			_stand(c.pos * Vector3(1, 0, 1) + Vector3(-1.1, 0.0, 0.9), c.pos)
			wait = 60
		"plank":
			_build(0, 28)
			w.select(1)
			var c: Dictionary = game.views[_open(Plan.SAW)].cut_spot(Vector3(0, 2, 0))
			_stand(Vector3(c.pos.x + 0.9, 0.3, c.pos.z + 1.6), c.pos)
			wait = 60
		"screw":
			_build(0, 32)
			var id := 28
			for q in game.site.plan.parts:
				if q.label == "Floorboard" and game.site.is_open(q.id):
					id = q.id
					break
			while game.site.act(id) == Plan.SAW:
				game.site.work(1, id, Plan.SAW, 0.5)
			game.site.work(1, id, Plan.SCREW, 0.6)
			w.select(2)
			var c: Vector3 = game.views[id].screw_spot().origin
			_stand(Vector3(c.x + 0.8, 0.3, c.z + 1.0), c)
			wait = 60
		"walls":
			_build(1, 48)
			_stand(Vector3(3.6, 0, 7.6), Vector3(0, 1.4, 0))
		"frame":
			_build(1, 78)
			_stand(Vector3(0.5, 0.3, 1.6), Vector3(-1.0, 1.8, -2.9))
		"roof":
			_build(2, 34)
			_stand(Vector3(6.6, 0, 8.4), Vector3(0, 2.6, 0))
		"scaffold":
			_build(2, 40)
			w.select(0)
			var c: Vector3 = game.views[_open(Plan.HAMMER)].global_position
			_stand(Vector3(3.7 * signf(c.x), 1.95, c.z + 0.8), c)
		"room":
			_build(4)
			w.select(0)
			game.hud.announce("", "", 0.1)
			_stand(Vector3(0.5, 0.3, 2.1), Vector3(0.0, 1.7, -2.9))
		"table":
			_build(4)
			_stand(Vector3(-0.8, 0.3, 1.4), Vector3(0.9, 0.7, -0.9))
		"done":
			_build(4)
			_stand(Vector3(6.4, 0, 8.6), Vector3(0, 2.3, 0))
		"night":
			game.site.clock = 0.95
			_stand(Vector3(3.4, 0, 9.4), Vector3(0, 1.8, 0))
		"lamp":
			game.site.clock = 0.95
			p.lamp.visible = true
			_stand(Vector3(0.6, 0.3, 2.2), Vector3(-0.6, 1.4, -2.9))
		"dusk":
			game.site.clock = 0.735
			_stand(Vector3(3.4, 0, 9.4), Vector3(0, 1.8, 0))
		"bird0", "bird1", "bird2", "bird3", "birdnear":       # mit kind=birdhouse
			if name in ["bird3", "birdnear"]:
				_build(3)
				wait = 700
				game.start.trained = true
				game.guide.visible = false
			elif name != "bird0":
				_build(int(name.right(1)), 2)
			var c: Vector3 = game.plan.center
			if name == "bird0":
				_stand(Vector3(0.4, 0, 27.5), c + Vector3(0, 1.4, 0))
			elif name == "birdnear":
				_stand(c + Vector3(0.75, 0, 1.55), c + Vector3(0.0, 1.55, 0.3))
			else:
				_stand(c + Vector3(1.5, 0, 2.3), c + Vector3(0, 1.35, 0))
		"hall":                     # mit kind=test, die ganze Halle mit hall=full
			_stand(Vector3(1.5, 0.56, -13.5), Vector3(-3.0, 7.5, -30))
		"hallout":
			_stand(Vector3(-27, 0, 3), Vector3(0, 7, -22))
		"station0", "station1", "station2", "station3", "station5", "station7":       # mit kind=station: leer, Gleis 1 fertig, Bahnsteige fertig (Gerüst steht), auch das Empfangsgebäude, Stahldach offen, alles fertig
			_build(int(name.right(1)))
			_stand(Station.TO * Vector3(6.2, 0.6, 4.2), Station.TO * Vector3(24, 1.3, 7.0))
		"roomhall", "roomwait", "roomtickets", "roomnight":       # mit kind=station: die fertigen Säle mit Möbeln und Lampen
			_build(7)
			var q: Array = {"roomwait": [Vector3(-4.6, 0.5, 10.3), Vector3(-8, 1.6, 0)], "roomtickets": [Vector3(-4.6, 0.5, 23.8), Vector3(-9.5, 1.7, 30)]}.get(name, [Vector3(-3.4, 0.5, 21.5), Vector3(-8.6, 2.3, 8)])
			if name == "roomnight":
				game.site.clock = 0.95
			game.hud.visible = false
			game.board.modulate.a = 0.0
			_stand(Station.TO * (q[0] as Vector3), Station.TO * (q[1] as Vector3))
		# mit kind=station: Bahnsteig 1 und 3 und der Vorplatz vor den Loks am fertigen Bahnhof, mit "deco" steht ein Zug da
		"platform", "platformnight", "platform3", "platform3night", "court", "courtnight":
			_build(7)
			if name.ends_with("night"):
				game.site.clock = 0.95
			game.hud.visible = false
			game.board.modulate.a = 0.0
			var q: Array = {"platform3": [Vector3(9.0, 0.6, 31.5), Vector3(24, 1.6, 20.0)], "court": [Vector3(3.0, 0.6, 17.0), Vector3(16, 2.4, 17.0)]}.get(name.trim_suffix("night"), [Vector3(5.0, 0.6, 3.6), Vector3(26, 1.6, 7.0)])
			_stand(Station.TO * (q[0] as Vector3), Station.TO * (q[1] as Vector3))
		# mit kind=station deco: neben der Lok, unter der Rauchfahne und mittendrin
		"lok", "loknight", "fahne", "fahnenight", "imrauch", "imrauchnight":
			_build(7)
			if name.ends_with("night"):
				game.site.clock = 0.95
			game.hud.visible = false
			game.board.modulate.a = 0.0
			p.set_physics_process(false)
			var q: Array = {"lok": [Vector3(8.6, 0.6, 5.0), Vector3(14.5, 2.2, 8.0)], "fahne": [Vector3(10.6, 0.6, 5.2), Vector3(13.6, 6.2, 8.2)], "imrauch": [Vector3(13.0, 5.6, 7.7), Vector3(15.6, 7.2, 8.6)]}[name.trim_suffix("night")]
			_stand(Station.TO * (q[0] as Vector3), Station.TO * (q[1] as Vector3))
		"stationhall":                    # mit kind=station: in der fertigen Halle des Empfangsgebäudes
			_build(3)
			_stand(Station.TO * Vector3(-2, 0.2, 30), Station.TO * Vector3(-9, 3.6, 8))
		"shadow":
			game.site.clock = 0.60
			_stand(Vector3(9.0, 0, 20.0), Vector3(9.0, 0, 20.0) - game.world.sun.global_basis.z * Vector3(2.6, 0, 2.6))
			wait = 30
		"walk":
			_stand(Vector3(12.0, 0, 26.0), Vector3(6, 1.0, 10))
			p.auto_move = Vector2(0, -1)
			wait = 50
		"shop":
			game.site.money = 260.0
			game.shop.open()
			p.active = false
		"book":
			game.shop.open()
			game.shop._show_tab(false)
			p.active = false
	p.active = name not in ["shop", "book"]
	if name != "walk":
		p.auto_move = Vector2.ZERO
	if name not in ["shop", "book"]:
		game.shop.visible = false
	_deco()
	for i in 30:
		await get_tree().process_frame
	if name in ["hammer", "saw", "plank", "screw", "scaffold"]:
		w.press()
	for i in wait:
		await get_tree().process_frame
		if name in ["saw", "plank"] and w.target >= 0 and w.cut:
			p.face(w.cut.pos)
	if name == "birdnear":
		game.start.close()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in 90:
		await get_tree().process_frame
	var gs := []
	for i in 60:
		await get_tree().process_frame
		gs.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	gs.sort()
	print("%s GPU %.2f ms" % [name, gs[30]])
	# Bildrate über eine Sekunde
	var a := Time.get_ticks_usec()
	var n := 0
	var worst := 0
	var last := a
	while Time.get_ticks_usec() - a < 1000000 and not name in ["hammer", "saw", "plank", "screw"]:
		await get_tree().process_frame
		n += 1
		worst = maxi(worst, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if opts.has("crop"):      # Mitte in voller Auflösung, um Schärfe zu vergleichen
		im.get_region(Rect2i(im.get_width() / 2 - 100, im.get_height() / 2 - 100, 1600, 900)).save_jpg("res://shots/%s%s_crop.jpg" % [name, opts.get("tag", "")], 0.95)
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/%s%s.jpg" % [name, opts.get("tag", "")], 0.92)
	print("%-9s %4d fps  schlechtestes Bild %.1f ms  %d Zeichenaufrufe  %d Tsd. Dreiecke  Ziel %d  %s" % [name, n, worst / 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, w.target, get_viewport().get_visible_rect().size])
	w.release()
