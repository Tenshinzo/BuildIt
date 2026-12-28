extends Node3D
## Verbindet Bauzustand, Darstellung, Spieler und Fenster.

var plan := Plan.new()
var site := Site.new(plan)
var world := World.new()
var yard := Yard.new()
var player := Player.new()
var worker := Worker.new()
var sounds := Sounds.new()
var hud := Hud.new()
var guide := Guide.new()
var shop := Shop.new()
var menu := Menu.new()
var views: Array[PartView] = []
var glass := [-1, -1]
var ui := CanvasLayer.new()
var _scan := 0.0
var _tick := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():        # Testläufe rühren die Einstellungen des Spielers nicht an
		menu.save_path = ""
		guide.save_path = ""
	site.join(1)
	add_child(world)
	add_child(yard)
	var house := Node3D.new()
	house.name = "House"
	add_child(house)
	for p in plan.parts:
		var v := PartView.new()
		v.setup(p, site)
		house.add_child(v)
		views.append(v)
		if p.shape == &"glass":
			glass[0 if p.xform.origin.x < 0.0 else 1] = p.id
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
	ui.add_child(hud)
	guide.setup(site, player, worker)
	ui.add_child(guide)
	shop.setup(site, player.pid)
	ui.add_child(shop)
	menu.setup()
	ui.add_child(menu)

	site.part_changed.connect(_on_part_changed)
	site.part_done.connect(_on_part_done)
	site.stage_done.connect(_on_stage_done)
	worker.bench_used.connect(func() -> void: sounds.play("bench"); shop.open(); _capture(false))
	shop.closed.connect(func() -> void: shop.visible = false; _capture(true))
	shop.bought.connect(func(_id: String) -> void: sounds.play("buy"); guide.bought())
	menu.closed.connect(func() -> void: menu.visible = false; _capture(true))
	menu.changed.connect(_settings)
	menu.tips_again.connect(guide.forget)
	player.stepped.connect(func() -> void: sounds.play(_ground()))
	player.landed.connect(func() -> void: sounds.play("land"); sounds.play(_ground()))
	world.apply_time(site.clock)
	_settings()
	_capture(true)
	for a in args:
		if a.begins_with("run="):
			var t: Node = load("res://tests/%s.gd" % a.trim_prefix("run=")).new()
			t.set("game", self)
			add_child(t)


func _settings() -> void:
	if world.quality != menu.quality or world.env.ambient_light_energy == 0.0 or not has_meta("quality"):
		set_meta("quality", true)
		world.set_quality(menu.quality)
	Sounds.set_volume(menu.volume)
	player.sensitivity = menu.sensitivity
	guide.enabled = menu.tips
	hud.show_fps = menu.fps
	Engine.max_fps = menu.limit


func _capture(on: bool) -> void:
	player.active = on
	worker.release()
	worker.take_held = false
	worker.back_held = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Untergrund unter den Füßen, für den Klang der Schritte
func _ground() -> String:
	var at := player.global_position
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("part"):
		return "step_wood" if plan.parts[hit.collider.get_meta("part")].material == &"oak" else "step_stone"
	if hit and yard.is_ancestor_of(hit.collider):
		return "step_stone" if hit.collider.get_meta("supply", -1) == 0 else "step_wood"
	var on_path := absf(at.x) < 1.3 and at.z > 3.6 and at.z < World.DEPOT.z
	var by_house := Vector2(maxf(absf(at.x) - 3.0, 0.0), maxf(absf(at.z) - 3.6, 0.0)).length() < 2.0
	return "step_path" if on_path or by_house or at.distance_to(World.DEPOT) < 5.0 else "step_grass"


## Wie geschlossen der Raum um den Spieler ist: erst die Wände, dann das Dach
func _enclosed() -> float:
	var at := player.global_position
	if absf(at.x) > Plan.HALF_X or absf(at.z) > Plan.HALF_Z or at.y > Plan.PLATE:
		return 0.0
	return [0.0, 0.0, 0.45, 1.0, 1.0][site.stage]


func _on_part_changed(id: int) -> void:
	var before := views[id]._shown_step
	views[id].refresh()
	if glass.has(id):
		RenderingServer.global_shader_parameter_set("glass_on", Vector2(site.step_progress(glass[0], 0), site.step_progress(glass[1], 0)))
	if before == 0 and site.step(id) > 0 and plan.parts[id].steps[0].act == Plan.SAW:
		_drop_offcut(id)


func _on_part_done(id: int) -> void:
	sounds.play("done", 1.0 + 0.02 * (id % 7))
	for v in views:
		if v.part.need.has(id):
			v.refresh()


func _on_stage_done(stage: int) -> void:
	for v in views:
		if not v.done():
			v.refresh()
	sounds.play("stage")
	if stage == 1:
		yard.raise_scaffold()
	if stage >= 2:
		world.set_dust(1.0)
	_occluders(stage)
	world.rebuild_light()
	if site.finished():
		var s: Dictionary = worker.stats
		hud.announce("The house is finished!", "%d min   |   %d %% working, %d %% at the supplies   |   %d trips   |   %d perfect hits" % [roundi(s.time / 60.0), roundi(100.0 * s.work / s.time), roundi(100.0 * s.supply / s.time), s.trips, s.perfect], 25.0)
	else:
		hud.announce("%s finished" % Plan.STAGES[stage], "Next: %s" % Plan.STAGES[stage + 1])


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
func _drop_offcut(id: int) -> void:
	var v := views[id]
	var b := RigidBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = Shapes.box(v.stub_size())
	m.material_override = Mats.build(&"offcut")
	b.add_child(m)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = v.stub_size()
	c.shape = s
	b.add_child(c)
	b.collision_layer = 0
	b.collision_mask = 1
	add_child(b)
	b.global_transform = (v.global_transform * Transform3D(Basis(), v.stub_center())).orthonormalized()
	b.reset_physics_interpolation()
	b.linear_velocity = v.global_basis * v.part.cut.dir * 0.9 + Vector3.UP * 0.8
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	sounds.play("offcut")
	var t := b.create_tween()
	t.tween_interval(2.6)
	t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.35)
	t.tween_callback(b.queue_free)


func _process(delta: float) -> void:
	# Die Nacht vergeht doppelt so schnell.
	site.clock = fmod(site.clock + delta / World.DAY_SECONDS * (2.0 if World.is_night(site.clock) else 1.0), 1.0)
	world.grass.walk(player.global_position)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		world.apply_time(site.clock)
		sounds.night = 1.0 if World.is_night(site.clock) else 0.0
		sounds.room = _enclosed()
		yard.lantern.light_energy = 2.6 if World.is_night(site.clock) else 0.7
	if _scan > 0.0:
		_scan -= delta
		if _scan <= 0.0:
			_scanner(false)


func _scanner(on: bool) -> void:
	for v in views:
		if v.done():
			continue
		var here := on and site.is_open(v.part.id) and site.act(v.part.id) == worker.tool and v.global_position.distance_to(player.global_position) < 10.0
		v.set_scan(here)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if player.active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			player.look(event.relative)
	elif event is InputEventMouseButton:
		if not player.active:
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					worker.press()
				else:
					worker.release()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					worker.select(worker.tool - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					worker.select(worker.tool + 1)
	elif event is InputEventKey and not event.echo:
		_key(event.physical_keycode, event.pressed)


func _key(key: Key, pressed: bool) -> void:
	if key == KEY_E:
		worker.take_held = pressed and player.active
	if key == KEY_Q:
		worker.back_held = pressed and player.active
	if not pressed:
		return
	if key == KEY_F11:
		var full := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_MAXIMIZED if full else Window.MODE_FULLSCREEN
	elif key == KEY_ESCAPE:
		if shop.visible:
			shop.closed.emit()
		elif menu.visible:
			menu.closed.emit()
		else:
			menu.visible = true
			_capture(false)
	elif shop.visible:
		if key == KEY_E:
			shop.closed.emit()
	elif player.active:
		match key:
			KEY_1, KEY_2, KEY_3:
				worker.select(key - KEY_1)
			KEY_E:
				worker.use_pressed()
			KEY_F:
				if site.has(player.pid, "il"):
					player.lamp.visible = not player.lamp.visible
			KEY_C:
				if site.has(player.pid, "is"):
					_scan = 6.0
					_scanner(true)
			KEY_T:
				site.clock = fmod(site.clock + 2.0 / 24.0, 1.0)


func _notification(what: int) -> void:
	# Im Hintergrund reichen wenige Bilder, die Grafikkarte darf ruhen.
	if is_node_ready() and OS.get_cmdline_user_args().is_empty():
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			Engine.max_fps = 30
		elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
			Engine.max_fps = menu.limit
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and player.active and OS.get_cmdline_user_args().is_empty():
		menu.visible = true
		_capture(false)
