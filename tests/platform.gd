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


## Eine Bank und ein Zaunfeld so weit gesägt, dass man die nächsten Schnitte sieht
func _works() -> void:
	var s: Site = game.site
	for p in s.plan.parts:
		if p.id >= Station.SECOND:
			break
		if p.stage == 0 or p.label in ["Edge stone", "Paving slab", "Step", "Bench frame"]:
			s.done[p.id] = p.total()
	for p in s.plan.parts:
		if p.label == "Railing":
			s.done[p.id] = p.steps[0].pts + p.steps[1].pts * (0.5 if p.id % 2 else 0.0)
		elif p.label == "Bench seat" and p.id < Station.SECOND:
			s.done[p.id] = p.steps[0].pts * 2.5
	for v: PartView in game.views:
		v.refresh()


## Auf jedem zweiten Platzhalter ein anderes Stück, der Rest leuchtet noch, dazu ein wartender Zug
func _deco() -> void:
	var f: Freight = game.site.field.freight
	if not f.pieces.is_empty():
		return
	var all := "deco=all" in OS.get_cmdline_user_args()
	for k in Freight.SPOTS.size():
		var c := Freight.choices(k)
		if all or k != 5:
			f.pieces[k + 1] = {"item": c[k % c.size()], "state": Freight.PLACED, "spot": k, "by": 0, "at": Freight.spot_at(game.plan, k)}
	f.pieces[14].item = Decor.LIST.size() - 1
	for k in 4 if "trains" in OS.get_cmdline_user_args() else 1:       # auf jedem Gleis einer
		if not f.pieces.has(5 + k):
			f.pieces[5 + k] = {"item": Freight.choices(4 + k)[0], "spot": 4 + k, "by": 0, "at": Transform3D()}
		f.pieces[5 + k].state = Freight.RIDING
		f.trains[k] = {"piece": 5 + k, "t": Freight.ARRIVE}
	if "crane" in OS.get_cmdline_user_args():          # Er bringt gerade eine Scheibe hinter das Gebäude.
		game.site.shared["wk"] = true
		game.site.field.set_crane(game.player.pid, Transform3D(Basis(), Station.TO * Vector3(-10, 0.0, 38.5)))
		game.site.field.crane.merge({"kind": Site.GLASS, "t": 13.0}, true)
	if "guests" in OS.get_cmdline_user_args():
		game.site.shared["ef"] = true
	game.site.field.changed.emit()


## x, z im Levelplan
var mate: Mate

func _view(from: Vector3, to: Vector3) -> void:
	var p: Player = game.player
	p.set_physics_process(false)
	p.global_position = Station.TO * from - Vector3(0, Player.EYE, 0)
	p.reset_physics_interpolation()
	p.face(Station.TO * to)


func _shot(name: String, fast: bool) -> void:
	game.hud.visible = false
	game.guide.visible = false
	var at := name.split(":")            # frei gewählter Blick im fertigen Bahnhof: name:x:y:z:x:y:z[:shut]
	var again: bool = game.site.stage >= 7
	if at.size() >= 7:
		name = at[0]
		_build(2, 0)
		if game.yard._scaffold:
			game.yard._scaffold.visible = false
		_build(7, 0)
		game.site.field.doors = [at.size() > 7, at.size() > 7]
		if "deco" in OS.get_cmdline_user_args():
			_deco()
		_view(Vector3(at[1].to_float(), at[2].to_float(), at[3].to_float()), Vector3(at[4].to_float(), at[5].to_float(), at[6].to_float()))
	if name.begins_with("arrive"):               # arrive12: Zwischensequenz nach zwölf Sekunden
		_build(3, 0)
		var a: Arrival = game.arrival
		var t := name.trim_prefix("arrive").to_float()
		a.visible = true
		a._skip.visible = true
		a._cam.attributes = game.world.camera_attributes
		a._cam.current = true
		for i in 30:
			game.railway.run_train(-1, minf(Arrival.START + t - 0.5 + i / 60.0, Freight.LEAVE - 1.1), 1.0 / 60.0)
		a.show_at(t)
	if name.begins_with("carry"):                # carry13: das Stück aus dem Katalog in den eigenen Händen, carryout13: von außen
		_build(7, 0)
		var item := int(name.trim_prefix("carry").trim_prefix("out"))
		var f: Freight = game.site.field.freight
		f.pieces[90] = {"item": item, "state": Freight.LOOSE, "spot": Freight.SPOTS.find_custom(func(q: Dictionary) -> bool: return q.kind in Decor.LIST[item].fits), "by": game.player.pid, "at": Freight.beside(0)}
		_view(Vector3(5, 2.2, 14), Vector3(-7, 1.6, 17))
		if game.yard._scaffold:
			game.yard._scaffold.visible = false
		if name.begins_with("carryout"):       # ein Mitspieler trägt es
			var m := Mate.new()
			m.pid = 900
			m.color = 1
			m.site = game.site
			game.site.join(900)
			game.add_child(m)
			game.net.mates[900] = m
			f.pieces[90].by = 900
			mate = m
		else:                                  # Blick nach oben, dort ist die Kiste
			_view(Vector3(5, 2.2, 14), Vector3(3.4, 3.0, 14.4) if name == "carry13up" else Vector3(-7, 1.6, 17))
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
			_build(1, 60)
			_view(Vector3(12.6, 2.4, 5.2), Vector3(10.4, 1.1, 8.0))
		"air":
			_build(2, 0)
			_view(Vector3(0, 12, -10), Vector3(32, 0, 9))
		"far":
			_build(2, 0)
			_view(Vector3(62, 2.4, 5.0), Vector3(95, 0.3, 14))
		"gravel":
			_build(2, 0)
			_view(Vector3(40, 1.9, 5.7), Vector3(43.5, 0.0, 10.2))
		"fence":
			_build(0, 0)
			_view(Vector3(21, 1.9, 1.9), Vector3(20.4, 0.9, 0.1))
		"walls":
			_build(2, 430)
			_view(Vector3(12.0, 2.6, -8.5), Vector3(-3, 4.0, 8))
		"deck":
			_build(2, 520)
			_view(Vector3(0.9, 4.7, 30), Vector3(0.0, 4.4, 12))
		"rafters":
			_build(2, 640)
			_view(Vector3(8, 15.5, -9), Vector3(-7, 9.5, 12))
		"building":
			_build(3, 0)
			_view(Vector3(23, 3.2, 10.4), Vector3(-2, 5.6, 17.5))
		"inside":
			_build(3, 0)
			_view(Vector3(-11, 1.8, 3), Vector3(-4, 3.6, 24))
		"inside2":
			_build(3, 0)
			_view(Vector3(-2, 1.8, 30), Vector3(-9, 3.6, 8))
		"veil":               # die Schnittlinie eines Sparrens, durch die Mauer hindurch gesehen
			_build(2, 0)
			var raft: int = game.site.plan.first("Rafter", 2)
			for p: Plan.Part in game.site.plan.parts:
				if p.stage == 2 and p.label not in ["Rafter", "Roof boarding", "Eaves board", "Ridge boards"]:
					game.site.done[p.id] = p.total()
			for v: PartView in game.views:
				v.refresh()
			game.views[raft].set_highlight(true)
			var cut: Dictionary = game.views[raft].cut_spot(game.player.global_position)
			var from: Vector3 = Station.TO.affine_inverse() * cut.pos
			_view(from + Vector3(signf(-7.0 - from.x) * 3.0, -1.6, 1.5), from)
		"room", "room_back", "waiting", "cafe", "tickets", "tickets_back", "room_night", "clock":
			_build(2, 0)
			var old: Node3D = game.yard._scaffold
			_build(7, 0)
			if old:                  # für das Bild gleich weg, statt es abzubauen
				old.visible = false
			match name:
				"room": _view(Vector3(-3.4, 2.1, 14.8), Vector3(-8.6, 2.3, 21))
				"room_back": _view(Vector3(-12, 2.1, 19.4), Vector3(-5.5, 2.3, 11.2))
				"clock": _view(Vector3(-3.6, 2.1, 18.2), Vector3(-7, 2.6, 17))
				"waiting": _view(Vector3(-7, 2.1, 10.4), Vector3(-7.6, 1.5, 0))
				"cafe": _view(Vector3(-4.3, 2.1, 3.6), Vector3(-8.5, 1.4, -0.8))
				"tickets": _view(Vector3(-4.6, 2.1, 23.8), Vector3(-9.5, 1.7, 30))
				"tickets_back": _view(Vector3(-2.0, 2.1, 34.4), Vector3(-8, 1.4, 28))
				"room_night":
					game.site.clock = 0.95
					_view(Vector3(-3.4, 2.1, 14.8), Vector3(-8.6, 2.3, 21))
		"interior_plan":
			_build(3, 0)
			_view(Vector3(-1.6, 2.1, 14.9), Vector3(-9, 1.6, 21))
		"lift":
			_build(2, 5)
			game.site.shared["ma"] = true
			game.site.field.lifts[1] = 2
			game.site.field.changed.emit()
			_view(Vector3(5.5, 4.2, -9.5), Vector3(1.6, 6.0, -2.8))
		"bench", "fence":
			_build(1, 0)
			if name == "bench":
				_view(Vector3(21.7, 1.75, 4.2), Vector3(19.9, 1.0, 1.3))
			else:
				_view(Vector3(23.6, 1.75, -2.6), Vector3(25.2, 0.95, 0.1))
		"canopy":
			_build(1, 0)
			_view(Vector3(9.2, 2.2, -1.6), Vector3(16.0, 3.0, 2.6))
		"slants":             # Fenster mit Schrägen von außen, eine Bank noch ohne
			_build(3, 0)
			_view(Vector3(5.0, 2.6, 6.2), Vector3(0, 3.1, 3.0))
		"portal":             # Torbalken halb gesägt
			_build(2, 0)
			var beam: int = game.site.plan.first("Portal beam", 2)
			for p: Plan.Part in game.site.plan.parts:
				if p.id < beam:
					game.site.done[p.id] = p.total()
			game.site.done[beam] = game.site.plan.parts[beam].steps[0].pts * 0.6
			for v: PartView in game.views:
				v.refresh()
			_view(Vector3(5.5, 3.4, 13.5), Vector3(0, 4.6, 17.2))
		"window", "window_empty":      # Fenster aus der Nähe, mit und ohne Scheibe
			_build(2, 0)
			var g: int = game.site.plan.first("Window pane", 2)
			for p: Plan.Part in game.site.plan.parts:
				if p.id < g + int(name == "window"):
					game.site.done[p.id] = p.total()
			for v: PartView in game.views:
				v.refresh()
			var c: Vector3 = Station.TO.affine_inverse() * game.site.plan.parts[g].xform.origin
			_view(c + Vector3(1.5, -0.7, 0.5), c + Vector3(0, -1.35, -0.45))
		"house_window":
			_build(7, 0)
			var back := Station.TO.affine_inverse()
			_view(back * Vector3(0.5, 2.0, -1.7), back * Vector3(0.45, 1.65, -2.9))
		"truss":              # Dachstuhl von innen, noch ohne Schiefer auf der einen Seite
			_build(2, 0)
			for p: Plan.Part in game.site.plan.parts:
				if p.stage == 2 and p.label not in ["Roof boarding", "Eaves board", "Ridge boards"]:
					game.site.done[p.id] = p.total()
			for v: PartView in game.views:
				v.refresh()
			_view(Vector3(-2.2, 9.9, 1.6), Vector3(-7.5, 11.0, 14))
		"entrance":           # fertiger Haupteingang
			_build(3, 0)
			_view(Vector3(8.0, 2.3, 15.2), Vector3(-1.5, 2.75, 17.3))
		"gate", "gate_back", "court", "sill":      # Tore von vorn und hinten, hinteres Ende des Vorplatzes, Schwelle
			_build(2, 0)
			for p: Plan.Part in game.site.plan.parts:
				if p.stage == 2 and (p.label in ["Floor slab", "Threshold", "Forecourt slab", "Portal post", "Portal beam", "Portal arch", "Door leaf", "Pier stone", "Fanlight", "Fanlight pane", "Window frame", "Window pane", "Window sill"] or p.label == "Wall stone" and p.xform.origin.y < 5.4):
					game.site.done[p.id] = p.total()
			for v: PartView in game.views:
				v.refresh()
			match name:
				"gate": _view(Vector3(8.5, 2.2, 15.5), Vector3(-1, 2.7, 17.1))
				"gate_back": _view(Vector3(-22, 1.9, 13.0), Vector3(-14, 2.2, 17))
				"court": _view(Vector3(11.5, 2.4, 41), Vector3(3, 0.4, 33.5))
				"sill": _view(Vector3(2.4, 2.1, 14.8), Vector3(-1.0, 0.5, 17.4))
		"railhead":           # Draisine auf dem fertigen Gleis, Bahnsteig im Bau
			_build(1, 40)
			_view(Vector3(14.5, 3.0, 0.5), Vector3(8.2, 0.4, 8.6))
		"works":              # Zaun und Bank mitten in der Arbeit
			_build(0, 0)
			_works()
			_view(Vector3(18.6, 1.9, 3.6), Vector3(19.4, 1.0, 0.6))
		"front":
			_build(3, 0)
			_view(Vector3(15, 6, -19), Vector3(-4, 5.0, 8))
		"houseground":
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(6.5, 1.2, 11.5)
			game.player.face(Vector3(2.5, 0, 0))
		"housepost":
			_build(6, 1)
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(6.9, 0.0, 3.5)
			game.player.face(Vector3(6.4, 0, 1.9))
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
			_build(3, 0)
			_view(Vector3(27, 5.4, 12.4), Vector3(0, 4.2, 14.5))
			game.player.cam.fov = 60.0
		"housecard":
			_build(7, 0)
			game.player.set_physics_process(false)
			game.player.global_position = Vector3(7.8, 0.6, 9.4)
			game.player.face(Vector3(1.4, 2.0, 0))
	if "noshell" in OS.get_cmdline_user_args():       # zum Vergleich: ohne Verdecker und Schattenquader
		game._house.get_child(-1).free()
		for v: PartView in game.views:
			v._solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	game.site.clock = 0.62 if name == "housecard" else (0.92 if name.begins_with("night") else 0.40)
	for i in (640 if name in ["building", "inside", "inside2", "front", "card", "slants", "entrance"] else 90 if again else 200):          # so lange versinkt das Gerüst
		await get_tree().process_frame
	print(name, " bereit nach ", Time.get_ticks_msec(), " ms")
	for i in 80 if mate else 0:
		var to: Vector3 = Station.TO * Vector3(1.4, 0.53, 15.0)
		var b := Mate.pack(game.player, game.worker, 1)
		for k in 3:
			b.encode_float(5 + k * 4, to[k])
			b.encode_half(21 + k * 2, 0.0)
		b.encode_half(17, 2.4)
		b.encode_half(19, 0.0)
		b[27] = 1
		mate.receive(b)
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 1 if fast else 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if "parts" in OS.get_cmdline_user_args():       # was in diesem Blick wie viel kostet
		await _parts()
	RenderingServer.render_loop_enabled = false
	im.save_png("res://shots/%s.png" % name)
	print(name, " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " Zeichenaufrufe, ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " Dreiecke")


## Blendet nacheinander Teile der Welt aus und schreibt auf, wie viele Zeichenaufrufe und Dreiecke dadurch wegfallen.
func _parts() -> void:
	var list: Array[Node] = []
	var look := func(n: Node, deep: int, me: Callable) -> void:
		for c in n.get_children():
			if c is Node3D and c.visible:
				list.append(c)
			if deep > 0:
				me.call(c, deep - 1, me)
	look.call(game, 0, look)
	var count := func() -> Vector2:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		return Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var all: Vector2 = await count.call()
	var out := []
	var views := {}
	for v in game.views:
		views.get_or_add(v.part.label, []).append(v)
	var groups := {}
	for n in list:
		if not n is PartView and not n is Player:
			groups["%s %s %s" % [n.name, n.get_script().resource_path.get_file() if n.get_script() else "", n.get_children().slice(0, 4).map(func(c: Node) -> String: return c.name)]] = [n]
	for k: String in views:
		if k in ["Paving slab", "Roof boards"] or views[k].any(func(v: PartView) -> bool: return v.global_position.distance_to(game.player.global_position) < 9.0):
			groups[k] = views[k]
	for k: String in groups:
		for n in groups[k]:
			n.visible = false
		var now: Vector2 = await count.call()
		for n in groups[k]:
			n.visible = true
		if all.x - now.x > 4 or all.y - now.y > 4000:
			print("  .. ", k, " ", int(all.y - now.y), " Dreiecke")
			out.append([int(all.y - now.y), int(all.x - now.x), k])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for o in out:
		print("  %8d Dreiecke %5d Aufrufe  %s" % o)
