extends Node3D
## Verbindet Bauzustand, Darstellung, Spieler und Fenster.

var plan := Plan.new(_kind())
var tutorial := plan.kind == Plan.BIRDHOUSE
var sandbox := plan.kind == Plan.TEST      ## Testwelt, gibt es nur beim Start aus dem Projektordner
var site := Site.new(plan)
var world := World.new()
var yard := Yard.new()
var player := Player.new()
var worker := Worker.new()
var sounds := Sounds.new()
var hud := Hud.new()
var chat := Chat.new()
var guide := Guide.new()
var beacons := Beacons.new()
var shop := Shop.new()
var menu := Menu.new()
var panes := Panes.new()
var updater := Updater.new()
var reporter := Reporter.new()
var net := Net.new()
var online := Online.new()
var lan := Lan.new()
var start := Start.new()
var mic := Mic.new()
var flow := Flow.new()
var gear := Gear.new()
var railway := Railway.new()
var arrival := Arrival.new()
var gadgets := Gadgets.new()
var chart := Chart.new()
var marks := Marks.new()
var count := Count.new()
var board := Board.new()
var prank := Prank.new()
var weld := Weld.new()
var wheel := Wheel.new()
var doors := Doors.new()
var jet := JetSound.new()
var playing := false            ## auf einer Baustelle, nicht im Startbildschirm
var views: Array[PartView] = []
var _house: Node3D              ## darin stehen alle Bauteile
var glass := [-1, -1]
var ui := CanvasLayer.new()
var _scan := 0.0
var _tick := 0.0
var _save_wait := 30.0
var _peer_kind := ""            ## wie Gäste gerade hereinkommen: "online" oder "lan"


## Welcher Bauplan geladen wird, steht schon fest, bevor die Szene entsteht.
static func _kind() -> StringName:
	if (Net.next.has("test") or "kind=test" in OS.get_cmdline_user_args()) and Plan.has_test_world():
		return Plan.TEST
	if "kind=station" in OS.get_cmdline_user_args():
		return Plan.STATION
	return Plan.BIRDHOUSE if Net.next.has("tutorial") or "kind=birdhouse" in OS.get_cmdline_user_args() else Plan.HOUSE


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():        # Testläufe rühren die Einstellungen des Spielers nicht an
		menu.save_path = ""
		guide.save_path = ""
	var test := "run=" in " ".join(args)
	for a in args:                 # mehrere Testfenster auf einem PC, jedes mit eigenem Profil
		if a.begins_with("user="):
			start.profile_path = "user://test_%s.cfg" % a.trim_prefix("user=")
			Saves.dir = "user://test_worlds_%s" % a.trim_prefix("user=")
			lan.only_here = true
	var direct := test and start.profile_path == Start.PROFILE     # gleich auf die Baustelle, ohne Startbildschirm
	if not direct:
		start.load_profile()
		player.pid = Net.pid_of(start.key)
		if test and "fresh" not in args:       # Mehrspieler-Prüfungen brauchen kein Tutorial
			start.trained = true
	site.join(player.pid)
	PartView.filter = -1
	world.survey(plan)
	if sandbox:
		site.money = load(Plan.TEST_WORLD).MONEY
		add_child(load(Plan.TEST_WORLD).new())
		yard.raise_scaffold.call_deferred()
	menu.tutorial = tutorial
	menu.sandbox = sandbox
	add_child(world)
	yard.glass = plan.kind != Plan.BIRDHOUSE
	add_child(yard)
	_raise()
	player.site = site
	add_child(player)
	player.global_position = Vector3(0.2, 0, 28.5)
	player.reset_physics_interpolation()
	player.cam.attributes = world.camera_attributes
	add_child(sounds)
	worker.site = site
	worker.player = player
	worker.sounds = sounds
	worker.views = views
	add_child(worker)
	panes.game = self
	add_child(panes)

	var post := CanvasLayer.new()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/post.gdshader")
	rect.material = pm
	post.name = "Post"
	post.add_child(rect)
	add_child(post)
	ui.layer = 5
	add_child(ui)
	hud.setup(site, player, worker)
	beacons.setup(guide, player, self)
	ui.add_child(beacons)
	ui.add_child(hud)
	ui.add_child(chat)
	guide.setup(site, player, worker)
	ui.add_child(guide)
	shop.setup(site, player.pid)
	ui.add_child(shop)
	board.setup(site)
	ui.add_child(board)
	if Plan.has_dev_tools():         # nie in einem Release, der Ordner scripts/dev fehlt dort
		var tools: Control = load(Plan.DEV_TOOLS).new()
		tools.game = self
		menu.extra["Developer Tools"] = tools
	menu.setup()
	ui.add_child(menu)
	net.name = "Net"              # Bei allen gleich, darüber finden sich die Gegenstellen
	net.site = site
	net.player = player
	net.worker = worker
	net.sounds = sounds
	for n: Node in [online, lan, net]:
		add_child(n)
	add_child(mic)
	flow.site = site
	flow.player = player
	flow.net = net
	flow.yard = yard
	add_child(flow)
	gear.game = self
	add_child(gear)
	railway.game = self
	add_child(railway)
	worker.deco = railway
	arrival.game = self
	arrival.name = "Cutscenes"
	add_child(arrival)
	doors.game = self
	add_child(doors)
	gadgets.game = self
	add_child(gadgets)
	prank.game = self
	add_child(prank)
	weld.game = self
	add_child(weld)
	hud.gadgets = gadgets
	hud.guide = guide
	wheel.gadgets = gadgets
	ui.add_child(wheel)
	player.add_child(jet)
	chart.game = self
	add_child(chart)
	hud.mic = mic
	marks.game = self
	ui.add_child(marks)
	ui.move_child(marks, 0)
	count.game = self
	add_child(count)
	start.setup(net, online, lan, mic)
	menu.net = net
	menu.online = online
	menu.voice.setup(start, net, mic)
	ui.add_child(start)
	_wire_net()
	reporter.setup()
	reporter.describe = _situation
	ui.add_child(reporter)
	updater.setup()
	ui.add_child(updater)

	site.part_changed.connect(_on_part_changed)
	site.part_done.connect(_on_part_done)
	site.stage_done.connect(_on_stage_done)
	worker.bench_used.connect(func() -> void: sounds.play("bench"); shop.open(); _capture(false))
	shop.closed.connect(func() -> void: shop.visible = false; _capture(true))
	site.bought.connect(func(pid: int, _id: String) -> void:
		if pid == player.pid:
			sounds.play("buy")
			guide.bought()
		_light()
		_grow_bench())
	worker.coffee_used.connect(func() -> void:
		if site.coffee(player.pid):
			player.sip = Player.SIP
			sounds.play("take_screws"))
	site.paid.connect(func(kind: String, amount: float) -> void:
		hud.earn({"donation": "Visitors donated", "section": "Section bonus", "steel": "Steel delivered"}.get(kind, "Extra"), amount)
		if kind != "steel":          # das Einsetzen klingt schon selbst
			sounds.play("buy", 1.25))
	player.hooked.connect(func() -> void: sounds.play("swap", 1.5))
	menu.closed.connect(func() -> void:
		menu.visible = false
		if playing:
			_capture(true)
		else:
			start.show_page("main"))
	menu.friends.connect(func() -> void: menu.visible = false; start.show_page("friends"))
	menu.leave.connect(_go.bind({}))
	menu.full.connect(_full)
	menu.results.connect(func() -> void: menu.visible = false; board.open())
	board.closed.connect(func() -> void:
		board.visible = false
		_capture(true)
		if sandbox and site.finished():
			_start_over())
	menu.report.connect(func() -> void: menu.visible = false; reporter.open())
	reporter.closed.connect(func() -> void: menu.open(playing))
	menu.skip.connect(_skip)
	menu.unstuck.connect(func() -> void:
		menu.closed.emit()
		player.unstuck()
		sounds.play("swap"))
	menu.unlock.connect(func() -> void:
		for u in Upgrades.LIST:
			if not site.has(player.pid, u.id):
				site._own(player.pid, u.id)
		menu.closed.emit())
	menu.rules = func() -> Array: return [site.peaceful, net.state != Net.GUEST]
	menu.peace.connect(func() -> void: 
		net.set_peaceful(not site.peaceful)
		menu.refresh()
		hud.toast("Peaceful is on: nobody can shove teammates" if site.peaceful else "Peaceful is off: hammer and sniper rifle can shove teammates"))
	menu.restart.connect(func() -> void: _start_over(); menu.closed.emit())
	start.skip.connect(_skip)
	player.crashed.connect(func(_h: float) -> void:
		worker.release()
		sounds.play("offcut", 0.7)
		sounds.play("early", 0.6))
	player.dropped.connect(func(h: float) -> void:
		if h > Panes.FRAGILE:
			site.pane_break(player.pid, Transform3D(Basis(Vector3.UP, player.yaw), player.global_position)))
	menu.changed.connect(_settings)
	menu.tips_again.connect(guide.forget)
	updater.opened.connect(func() -> void:
		save()
		_capture(false))
	updater.closed.connect(func() -> void: _capture(playing and not menu.visible and not shop.visible and not board.visible))
	player.stepped.connect(func() -> void: sounds.play(_ground()))
	player.landed.connect(func() -> void: sounds.play("land"); sounds.play(_ground()))
	world.apply_time(site.clock)
	_settings()
	if direct:
		playing = true
		_capture(true)
	else:
		_capture(false)
		hud.visible = false
		var next := Net.next
		Net.next = {}
		if next.has("say"):
			start.show_page("main")
			start.say(next.say)
		elif next.is_empty():
			start.show_page("main")
		elif next.has("tutorial"):
			_begin_tutorial.call_deferred()
		elif next.has("test"):
			_begin_test.call_deferred()
		else:
			_begin.call_deferred(next)
	if args.is_empty():
		updater.start()
	for a in args:
		if a.begins_with("run="):
			var t: Node = load("res://tests/%s.gd" % a.trim_prefix("run=")).new()
			t.set("game", self)
			add_child(t)


# --- Baustelle wechseln ---

## Alle Bauteile des Bauplans anzeigen
func _raise() -> void:
	if _house:
		_house.queue_free()
	_house = Node3D.new()
	_house.name = "House"
	add_child(_house)
	views.clear()                 # worker.gd liest dieselbe Liste
	glass = [-1, -1]
	for p in plan.parts:
		var v := PartView.new()
		v.setup(p, site)
		_house.add_child(v)
		views.append(v)
		if p.shape == &"glass" and plan.kind == Plan.HOUSE:
			glass[0 if p.xform.origin.x < 0.0 else 1] = p.id


## Eine andere Baustelle herrichten, solange noch niemand darauf spielt. Auch Gäste landen so auf der des Hosts.
func _switch(kind: StringName) -> bool:
	if kind not in Plan.SITES or playing or tutorial or sandbox:
		return false
	if kind == plan.kind:
		return true
	plan = Plan.new(kind)
	site.replan(plan)
	world.survey(plan)
	_raise()
	chart._sheet.measure()
	return true


## Neue Baustelle oder Startbildschirm. Eine schon benutzte Szene wird dafür frisch geladen.
func _go(what: Dictionary) -> void:
	if not start.trained and (what.has("code") or what.has("address") or what.has("open")):
		start.say("Finish the birdhouse first, or skip the tutorial")
		return
	if not playing and what and plan.kind in Plan.SITES and not what.has("tutorial") and not what.has("test"):
		_begin(what)
		return
	save()
	online.stop()
	lan.stop_announcing()
	net.leave()
	Net.next = what
	playing = false
	get_tree().reload_current_scene()


## Die Tutorial-Welt wird nicht gespeichert und bleibt für Mitspieler zu.
func _begin_tutorial() -> void:
	site.join(player.pid)
	guide.forget()
	_settings()
	_enter(Vector3(0.2, 0, 28.5))


## Auch die Testwelt wird nicht gespeichert und bleibt zu.
func _begin_test() -> void:
	site.join(player.pid)
	_settings()
	_enter(Vector3(0.2, 0, 28.5))


func _start_over() -> void:
	site.start_over()
	for v in views:
		v.refresh()


func _trained() -> void:
	start.trained = true
	menu.trained = true
	start.save_profile()


func _skip() -> void:
	_trained()
	if playing:
		_go({})
	else:
		start.show_page("main")


## Nach dem Einzug des Vogels fragen, wie es weitergeht
func _graduate() -> void:
	await get_tree().create_timer(12.0, false).timeout
	if not playing:
		return
	menu.visible = false
	shop.visible = false
	_capture(false)
	start.show_page("graduate")


## Die Werkbank zeigt, wie viele Upgrades die Mitspieler im Schnitt schon haben. Der Kaffeetisch steht daneben.
func _grow_bench() -> void:
	shop.crew = net.people.keys() if net.people else [player.pid]
	yard.station.show_level(Bench.level_for(site, shop.crew))
	yard.set_coffee(site.shared.has("tk"))


## Die Stirnlampe mit "Breiter Strahl"
func _light() -> void:
	var wide := site.has(player.pid, "ib")
	player.lamp.spot_angle = 52.0 if wide else 36.0
	player.lamp.spot_range = 36.0 if wide else 24.0
	player.lamp.light_energy = 1.2 if wide else 1.0


func _begin(what: Dictionary) -> void:
	net.key = start.key
	net.my_name = start.player_name
	net.my_color = start.color
	if what.has("code") or what.has("address"):
		start.show_page("wait")
		if what.has("code"):
			online.join(what.code)
		else:
			var peer := ENetMultiplayerPeer.new()
			if peer.create_client(what.address, what.port, 3) == OK:
				net.join(peer)
			else:
				_failed("No connection to the host")
		return
	if what.has("load"):
		var w := Saves.read(what.load)
		if w.is_empty() or not _switch(StringName(str(w.site.get("kind", Plan.HOUSE)))) or not site.from_dict(w.site):
			_failed("This site can't be opened. It may come from another version")
			return
		site.forget_carried()
		net.world_id = what.load
		net.world_name = Net.clean(str(w.name), 30)
	else:
		_switch(StringName(str(what.get("kind", Plan.HOUSE))))
		net.world_id = Saves.new_id()
		net.world_name = what.new
	site.join(player.pid)
	net.me()
	_enter(Vector3(0.2, 0, 28.5))
	save()
	if what.get("open", false):
		_invite()


## Den ganzen Stand auf einmal zeigen, nach dem Laden oder Beitreten
func _enter(at: Vector3) -> void:
	playing = true
	shop.pid = player.pid
	for v in views:
		v.refresh()
	panes.refresh_all()
	_on_glass()
	_grow_bench()
	_light()
	gear.reset()
	site.crew = net.people.keys()
	for s in site.stage:
		_stage_look(s)
	world.apply_time(site.clock)
	world.rebuild_light()
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	worker.refresh_models()
	flow.reset()
	hud.visible = true
	menu.visible = false
	start.close()
	if net.world_id:
		start.last = net.world_id
	start.save_profile()
	_capture(true)
	_settle()


## Scheiben, die in älteren Spielständen in der Luft stehen, sinken heil auf den Boden.
func _settle() -> void:
	for i in 3:                # erst dann kennt die Physik alle Teile
		await get_tree().physics_frame
	if site.remote.is_valid():
		return
	for id: int in site.panes:
		var pane: Dictionary = site.panes[id]
		if pane.by == 0 and pane.fall <= 0.0:
			var land := Panes.landing(get_world_3d(), pane.at.origin + Vector3.UP * 0.25)
			if pane.at.origin.y - land.y > 0.06:
				site.pane_sink(id, land)


func _failed(why: String) -> void:
	online.stop()
	if playing:
		hud.toast(why)
	else:
		start.show_page("main")
		start.say(why)


## Lage im Spiel für eine Fehlermeldung, ohne Namen und Einladungscode
func _situation() -> PackedStringArray:
	if not playing:
		return ["On the start screen"]
	var done := views.filter(func(v: PartView) -> bool: return v.done()).size()
	var at := player.global_position
	return ["%s, %s, %d of %d parts done" % [plan.title.capitalize(), "finished" if site.finished() else "section " + plan.stages[site.stage], done, views.size()],
		"Players: %d%s" % [net.people.size(), ", online" if net.active() else ""],
		"Position: %.1f, %.1f, %.1f, tool %d, quality %d" % [at.x, at.y, at.z, worker.tool + 1, menu.quality]]


func save() -> void:
	_save_wait = 30.0
	if playing and net.world_id:
		if not Saves.store(net.world_id, net.world_name, site, net.people):
			hud.toast("Saving failed. Is the disk full?")


# --- Mitspieler ---

func _wire_net() -> void:
	start.play.connect(_go)
	start.settings.connect(func() -> void: start.close(); menu.open(false))
	start.voice.connect(func() -> void: start.close(); menu.open(playing, "Audio"))
	start.back.connect(func() -> void: start.close(); _capture(true))
	start.invite.connect(_invite)
	start.kick.connect(net.kick)
	start.close_site.connect(func() -> void:
		online.stop()
		lan.stop_announcing()
		net.leave())
	net.notice.connect(hud.toast)
	net.said.connect(func(pid: int, text: String) -> void:
		chat.add(net.people[pid].name, text, Robot.COLORS[net.people[pid].color])
		if pid != player.pid:
			sounds.play("swap", 1.5))
	chat.sent.connect(func(text: String) -> void:
		if not net.write(text):
			hud.toast("Not so fast. Wait a few seconds before the next message"))
	chat.closed.connect(func() -> void:
		player.settling = true
		if playing and not (menu.visible or shop.visible or board.visible or start.visible or reporter.visible):
			_capture(true))
	mic.packet.connect(func(data: PackedByteArray) -> void:
		if mic.enabled or mic.radio:
			net.speak(data, mic.radio))
	net.changed.connect(func() -> void:
		hud.show_people(net)
		menu.refresh()
		site.crew = net.people.keys()
		_grow_bench()
		if not net.active() and mic.enabled:
			mic.set_enabled(false)
		if not net.active():
			_radio(false)
			chat.close())
	net.received.connect(func(who: String, material: int, count: int) -> void:
		sounds.take(material, 0.8)
		hud.gift(who, material, count))
	net.welcomed.connect(func(w: Dictionary) -> void:
		online.arrived()
		if not w.get("site") is Dictionary or not _switch(StringName(str(w.site.get("kind", Plan.HOUSE)))) or not site.from_dict(w.site) or not site.players.has(player.pid):
			net.leave()
			_failed("Different game versions. Please update both")
			return
		var points := 0.0
		for d in site.done:
			points += d
		if Saves.keep_mine(net.world_id, points):
			hud.toast("You had built further on your own. That version is kept as a separate site")
		_enter(Vector3(randf_range(-1.5, 1.5), 0, randf_range(27.0, 29.5)))
		save())
	net.ended.connect(func(why: String) -> void:
		if not playing:
			_failed(why)
			return
		save()
		_go({"say": why + ". The site is saved, you can open it yourself any time"}))
	online.connected.connect(func(peer: MultiplayerPeer) -> void:
		if online.mode == Online.JOINING:
			net.join(peer)
		else:
			_open_to(peer, "online"))
	online.opened.connect(func(_code: String) -> void:
		if start.visible and start.page == "friends":
			start.show_page("friends"))
	online.busy.connect(func() -> void:
		start.say("Someone in your group has this site open right now. Leave and join them instead"))
	online.failed.connect(func(why: String) -> void:
		if playing:
			_open_lan()
		else:
			net.leave()
			_failed(why))
	multiplayer.peer_disconnected.connect(online.forget)


func _invite() -> void:
	if tutorial or sandbox or not start.trained:
		return
	if Online.available():
		online.host(net.world_id)
	else:
		_open_lan()


func _open_lan() -> void:
	for i in 8:
		var peer := ENetMultiplayerPeer.new()
		if lan.only_here:
			peer.set_bind_ip("127.0.0.1")
		if peer.create_server(Net.PORT + i, Net.MAX_PLAYERS, 3) == OK:
			_open_to(peer, "lan", Net.PORT + i)
			return
	start.say("The site could not be opened. Is a firewall blocking it?")


func _open_to(peer: MultiplayerPeer, kind: String, port := 0) -> void:
	_peer_kind = kind
	net.host(peer)
	lan.announce(func() -> Dictionary:
		return {"name": net.world_name, "players": net.people.size(), "code": online.code, "protocol": Net.PROTOCOL, "port": port})


func _settings() -> void:
	if world.quality != menu.quality or world.env.ambient_light_energy == 0.0 or not has_meta("quality"):
		set_meta("quality", true)
		world.set_quality(menu.quality)
	Sounds.set_volume(menu.volume)
	Sounds.set_part(&"Work", menu.work)
	Sounds.set_part(&"Outside", menu.nature)
	player.sensitivity = menu.sensitivity
	player.invert = menu.invert
	guide.enabled = (menu.tips or tutorial) and not sandbox
	hud.show_fps = menu.fps
	Engine.max_fps = menu.limit


func _capture(on: bool) -> void:
	player.active = on
	worker.release()
	worker.take_held = false
	worker.back_held = false
	_radio(false)
	prank.aiming = false
	wheel.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


var _dim := 0.0                  ## Zeitraffer in die Nacht für die Stirnlampe im Tutorial

## Funktaste gedrückt oder losgelassen. Im Tutorial geht das auch allein.
func _radio(on: bool) -> void:
	on = on and (net.active() or plan.kind == Plan.BIRDHOUSE)
	if on == player.on_air:
		return
	player.on_air = on
	if on:
		if net.active() and net.mates.is_empty():
			hud.toast("Nobody else is here yet")
		sounds.play("radio_on")
		mic.set_radio(net.active())      # allein bleibt das Mikrofon zu
		return
	sounds.play("radio_off")
	await get_tree().create_timer(0.25).timeout      # das letzte Wort noch mitnehmen
	if not player.on_air:
		mic.set_radio(false)


## Untergrund unter den Füßen, für den Klang der Schritte
func _ground() -> String:
	var at := player.global_position
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.4, 1 | Gear.CAR_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("part"):
		return "step_wood" if plan.parts[hit.collider.get_meta("part")].kin() == &"oak" else "step_stone"
	if hit and hit.collider.collision_layer == Gear.CAR_LAYER:
		return "step_wood"
	if hit and yard.is_ancestor_of(hit.collider):
		return "step_stone" if hit.collider.get_meta("supply", -1) == 0 else "step_wood"
	var here := Vector2(at.x, at.z)
	var inside := func(q: Vector4) -> bool: return here.x > q.x and here.y > q.y and here.x < q.z and here.y < q.w
	if plan.pads.any(inside):
		return "step_stone"
	if plan.gravel.any(inside):
		return "step_path"
	var q2 := world.spot
	var on_path := absf(at.x) < 1.3 and at.z > world.path.y and at.z < World.DEPOT.z
	var by_house := Vector2(maxf(absf(at.x - q2.x) - q2.z, 0.0), maxf(absf(at.z - q2.y) - q2.w, 0.0)).length() < 2.0
	return "step_path" if on_path or by_house or at.distance_to(World.DEPOT) < 5.0 else "step_grass"


## Wie geschlossen der Raum um den Spieler ist: erst die Wände, dann das Dach
func _enclosed() -> float:
	var at := player.global_position
	if plan.kind != Plan.HOUSE or absf(at.x) > Plan.HALF_X or absf(at.z) > Plan.HALF_Z or at.y > Plan.PLATE:
		return 0.0
	return [0.0, 0.0, 0.45, 1.0, 1.0, 1.0][site.stage]


func _on_part_changed(id: int) -> void:
	var before := views[id]._shown_step
	views[id].refresh()
	if glass.has(id):
		_on_glass()
	if site.is_done(id) and before < plan.parts[id].steps.size():
		site.field.raise_loose()
	for i in range(maxi(before, 0), site.step(id)):
		if plan.parts[id].steps[i].act == Plan.SAW:
			_drop_offcut(id, i)


func _on_glass() -> void:
	if glass[0] < 0:         # das bunte Licht gehört zum Haus und bliebe sonst nach einem Wechsel der Baustelle an
		RenderingServer.global_shader_parameter_set("glass_on", Vector2.ZERO)
		return
	RenderingServer.global_shader_parameter_set("glass_on", Vector2(site.step_progress(glass[0], 0), site.step_progress(glass[1], 0)))


func _on_part_done(id: int) -> void:
	sounds.play("done")
	for v in views:
		if v.part.need.has(id):
			v.refresh()


func _on_stage_done(stage: int) -> void:
	for v in views:
		if not v.done():
			v.refresh()
	sounds.play("stage")
	_stage_look(stage)
	save.call_deferred()
	world.rebuild_light()
	if sandbox and site.finished():
		hud.announce("Everything is built", "The parts start over after the scoreboard", 3.0)
		_show_board(4.0)
		return
	if site.finished():
		var s: Dictionary = worker.stats
		count.flush()
		if tutorial:
			var bird := Bird.new()
			var perch: Transform3D = plan.parts.filter(func(p: Plan.Part) -> bool: return p.label == "Perch")[0].xform
			bird.perch = perch.origin + Vector3(0, 0.018, 0.05)
			add_child(bird)
			_trained()
			_graduate()
		hud.announce("The station is finished!" if plan.kind == Plan.STATION else "The %s is finished!" % plan.title, "%d min   |   %d %% working, %d %% at the supplies   |   %d trips   |   %d perfect hits" % [roundi(s.time / 60.0), roundi(100.0 * s.work / s.time), roundi(100.0 * s.supply / s.time), s.trips, s.perfect], 10.0 if tutorial else 5.0)
		if not tutorial:
			_show_board(7.0)
	elif plan.kind == Plan.STATION and stage == Station.ROOFED - 1 and playing:
		arrival.arrive(func() -> void: hud.announce("%s finished" % plan.stages[stage], "Next: %s" % plan.stages[stage + 1]))
	else:
		hud.announce("%s finished" % plan.stages[stage], "Next: %s" % plan.stages[stage + 1])


## Die Tafel mit den Werten, sobald man sich kurz umgesehen hat
func _show_board(after: float) -> void:
	await get_tree().create_timer(after, false).timeout
	while playing and not player.active:       # erst, wenn kein anderes Fenster offen ist
		await get_tree().create_timer(1.0, false).timeout
	if playing and site.finished():
		_capture(false)
		board.open()


## Was ein fertiger Abschnitt an der Umgebung ändert
func _stage_look(stage: int) -> void:
	if tutorial:
		if stage == 1:       # durch das Loch schaut man ins Dunkle
			var m := MeshInstance3D.new()
			m.mesh = Shapes.box(Vector3(0.56, 0.44, 0.55))
			m.material_override = Mats.glowing(Color(0.010, 0.008, 0.006), 1.0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = plan.center + Vector3(0, 1.50, 0)
			add_child(m)
		return
	if sandbox:
		return
	if plan.kind == Plan.STATION:
		if stage in [1, Station.STEEL - 1] and site.scaffold():
			yard.raise_scaffold(true, stage == Station.STEEL - 1)
		elif stage == Station.STEEL:
			yard.drop_scaffold()
			for v: PartView in views:            # den Schatten wirft längst das schlichte Dach
				if v.part.stage == stage:
					v.hide_shadow()
		elif stage == 2:
			yard.drop_scaffold()
			Station.close_shell(_house, views)
			_house.add_child(Fittings.pendants())
		return
	if plan.kind != Plan.HOUSE:
		return
	if stage == 1 and site.scaffold():
		yard.raise_scaffold()
	elif stage == 2:
		yard.drop_scaffold()
	if stage >= 2:
		world.set_dust(1.0)
	_occluders(stage)


## Fertige Wände verdecken, was dahinter liegt, dann muss die Grafikkarte es nicht zeichnen.
func _occluders(stage: int) -> void:
	if stage != 1:
		return
	for s: float in [-1.0, 1.0]:
		var o := OccluderInstance3D.new()
		var b := BoxOccluder3D.new()
		b.size = Vector3(0.08, 2.6, 5.7)
		o.occluder = b
		o.position = Vector3(s * Plan.HALF_X, 1.65, 0)
		add_child(o)


## Das abgesägte Stück fällt herunter und verschwindet nach ein paar Sekunden.
func _drop_offcut(id: int, step: int) -> void:
	var v := views[id]
	var cut := v.part.cut_of(step)
	var size := Shapes.offcut_size(v.part, cut)
	var b := RigidBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = Shapes.offcut(v.part, cut)
	m.material_override = Mats.build(&"rubble" if v.part.kin() == &"stone" else &"offcut")
	b.add_child(m)
	var blocks := [[Vector3(), size]]
	var curved: bool = cut.mode == &"curve"
	if curved:                    # das Gegenstück zum Bogen: dünn in der Mitte, dick an den Enden
		blocks = [[Vector3(0, size.y * 0.5 - 0.035, 0), Vector3(size.x, 0.07, size.z)]]
		for x: float in [-1.0, 1.0]:
			blocks.append([Vector3(x * size.x * 0.42, 0, 0), Vector3(size.x * 0.16, size.y, size.z)])
	for q: Array in blocks:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = q[1]
		c.shape = s
		c.position = q[0]
		b.add_child(c)
	b.collision_layer = 0
	b.collision_mask = 0 if curved else 1
	add_child(b)
	b.global_transform = (v.global_transform * Transform3D(Basis(), Shapes.offcut_at(v.part, cut))).orthonormalized()
	b.reset_physics_interpolation()
	b.linear_velocity = v.global_basis * cut.dir * 0.9 + Vector3.UP * 0.8
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	if curved:                    # kippt nach hinten vom Bogen herunter und stößt erst an, wenn es daran vorbei ist
		var away := -signf(v.to_local(player.global_position).z)
		b.linear_velocity = v.global_basis * Vector3(0, 0.6, away * 1.1)
		b.angular_velocity = v.global_basis * Vector3(away * 1.2, 0, 0)
		get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
			if is_instance_valid(b):
				b.collision_mask = 1)
	sounds.play("offcut")
	var t := b.create_tween()
	t.tween_interval(2.6)
	t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.35)
	t.tween_callback(b.queue_free)


func _process(delta: float) -> void:
	if playing:
		_save_wait -= delta
		if _save_wait <= 0.0:
			save()
	if playing:
		site.tick(delta)
	site.pass_time(delta)
	_rest(delta)
	var flying := playing and player.active and player.stun <= 0.0 and (player.jet > 0.0 or player.hovering or player._dash > 0.0)
	var aside := 0.25 if Vector2(player.velocity.x, player.velocity.z).length() > 1.0 else 0.0
	jet.fly(flying, 1.0 if player._dash > 0.0 else maxf(aside, player.velocity.y / 4.3))
	world.grass.walk(player.global_position)
	world.grass.indoors(site.plan.kind == Plan.STATION and Station.in_hall(site, player.global_position), delta)
	_tick -= delta
	var dim := move_toward(_dim, float(guide.dark()), delta / 3.0)
	world.apply_time(site.clock if World.is_night(site.clock) else lerpf(site.clock, 0.82, smoothstep(0.0, 1.0, dim)), _tick <= 0.0 or dim != _dim)
	_dim = dim
	if _tick <= 0.0:
		_tick = 0.1
		sounds.night = 1.0 if World.is_night(site.clock) else 0.0
		sounds.room = _enclosed()
		yard.lantern.light_energy = lerpf(2.6, 0.7, World.daylight(site.clock))
	if _scan > 0.0:
		_scan -= delta
		if _scan <= 0.0:
			_scanner(false)


func _scanner(on: bool) -> void:
	for v in views:
		if v.done():
			continue
		var here := on and site.is_open(v.part.id) and site.act(v.part.id) == worker.tool and v.global_position.distance_to(player.global_position) < (30.0 if site.has(player.pid, "ig") else 10.0)
		v.set_scan(here)


const PAUSE := 60.0              ## so viele Sekunden ohne Eingabe, dann raucht der Roboter eine
var _still := 0.0

## Jede Eingabe zählt, auch im Chat und in den Menüs.
func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouse:
		_still = 0.0


func _rest(delta: float) -> void:
	var p := player
	var busy := not playing or p.on_air or mic.sending or worker.action() >= 0 or p.stun > 0.0 or p.warp > 0.0 or not p.is_on_floor() or (p.velocity - p.get_platform_velocity()).length() > 0.3
	_still = 0.0 if busy else _still + delta
	p.smoking = _still > PAUSE and site.holds(p.pid) < 0 and not (p.hauling or p.pushing or p.bearing or p.rifle or p.welding or p.hanging() or p.unroll >= 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if player.active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if wheel.open:
				wheel.move(event.relative)
			else:
				player.look(event.relative)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		_key(-event.button_index, event.pressed)
	elif event is InputEventMouseButton:
		if not player.can_act():
			if not event.pressed:
				worker.release()
				worker.back_held = false
				prank.aiming = false
			return
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				prank.aiming = event.pressed and prank.out
				worker.back_held = event.pressed and not prank.out and not worker.back_press()
			MOUSE_BUTTON_LEFT:
				if event.pressed and prank.out:
					prank.fire()
				elif event.pressed:
					worker.press()
				else:
					worker.release()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed and not prank.aiming and not _browse(-1):
					_pick(worker.tool - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and not prank.aiming and not _browse(1):
					_pick(worker.tool + 1)
	elif event is InputEventKey and not event.echo:
		_key(event.physical_keycode, event.pressed)


## Vor einem freien Platzhalter blättert das Mausrad durch die Deko.
func _browse(by: int) -> bool:
	var spot: int = worker.use.get("spot", -1)
	if spot < 0 or player.bearing or site.field.freight.at_spot(spot) >= 0:
		return false
	railway.turn_choice(spot, by)
	return true


## Werkzeug wählen. Mit dem Gewehr in der Hand kommt erst das bisherige Werkzeug zurück.
func _pick(i: int) -> void:
	if prank.out:
		prank.put_away()
		if absi(i - worker.tool) == 1:
			return
	worker.select(i)


func _full() -> void:
	var full := get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_MAXIMIZED if full else Window.MODE_FULLSCREEN


## code: Platz auf der Tastatur oder Maustaste als negative Zahl, siehe keys.gd
func _key(code: int, pressed: bool) -> void:
	var what := Keys.action(code)
	if chat.typing and not (what == "full" and code >= KEY_F1 and code <= KEY_F35):
		return
	if what == "radio":             # geht neben allem anderen her
		_radio(pressed and player.active)
	if what == "wheel":
		if not pressed:
			wheel.finish()
		elif player.can_act():
			worker.release()
			worker.back_held = false
			if not wheel.start():
				hud.toast("Buy a device at the workbench first, such as the material crate")
		return
	if not pressed:
		return
	if what == "full":
		_full()
	elif code == KEY_ESCAPE:
		_escape()
	elif shop.visible:
		if what == "use":
			shop.closed.emit()
	elif player.active:
		_act(what)
		if code == KEY_T and what == "" and sandbox:      # nur in der Testwelt, sonst bestimmt niemand die Tageszeit
			site.skip = minf(site.skip + Site.SKIP, 1.0)


func _escape() -> void:
	if reporter.visible:
		reporter.close()
	elif not playing:
		if menu.visible:
			menu.closed.emit()
		elif start.page in ["worlds", "join", "pick"]:
			start.show_page("main")
	elif start.visible:
		start.back.emit()
	elif shop.visible:
		shop.closed.emit()
	elif board.visible:
		board.closed.emit()
	elif menu.visible:
		menu.closed.emit()
	else:
		_pause()


func _pause() -> void:
	menu.finished(site.finished() and not tutorial)
	menu.open(true)
	_capture(false)


func _act(what: String) -> void:
	match what:
		"hammer", "saw", "screw":
			prank.put_away()
			worker.select(["hammer", "saw", "screw"].find(what))
		"use":
			if prank.out:                  # das Gewehr kommt immer zuerst weg
				prank.put_away()
			elif worker.can_use():
				worker.use_pressed()
			elif player.can_act():
				gadgets.use()
		"lamp":
			player.lamp.visible = not player.lamp.visible
		"scan":
			if site.has(player.pid, "is"):
				_scan = 6.0
				_scanner(true)
				if site.has(player.pid, "iw"):
					gear.lead(worker.tool, 12.0)
		"map":
			if player.can_act() and site.has(player.pid, "ik"):
				chart.toggle()
		"next":
			gadgets.next()
		"carry":
			if player.can_act():
				gadgets.carry()
		"drone":
			var id: int = worker.use.get("thing", -1)
			if site.shared.has("vx") and site.field.things.has(id) and site.field.set_auto(player.pid, id, not site.field.things[id].auto):
				sounds.play("bench")
		"mark":
			if player.can_act():
				marks.point()
		"chat":
			if net.active():
				_capture(false)
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED      # die Maus wird beim Tippen nicht gebraucht
				chat.open()
			else:
				hud.toast("Chat works as soon as friends can join. Press Esc and choose Team")
		"mic":
			if net.active():
				mic.set_enabled(not mic.enabled)


func _notification(what: int) -> void:
	# Im Hintergrund reichen wenige Bilder, die Grafikkarte darf ruhen.
	if is_node_ready() and OS.get_cmdline_user_args().is_empty():
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			Engine.max_fps = 30
		elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
			Engine.max_fps = menu.limit
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and player.active and OS.get_cmdline_user_args().is_empty():
		_pause()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
