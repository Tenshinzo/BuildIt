extends Node
## Bilder einzelner Modelle in einer kleinen, schnellen Szene: godot --path . -- run=bench names=bench0,bench4,yard clock=day

var game: Node
var opts := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		opts[q[0]] = q[1] if q.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute("res://shots")
	game.set_process(false)
	game.set_physics_process(false)
	for n in game.get_children():       # die große Welt bleibt aus
		if n != self and n.name != "Post":
			n.queue_free()
	var night: bool = opts.get("clock", "day") == "night"
	var root := Node3D.new()
	add_child(root)
	var e := WorldEnvironment.new()
	var env := Environment.new()
	e.environment = env
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.02, 0.04, 0.11) if night else Color(0.20, 0.42, 0.75)
	sm.sky_horizon_color = Color(0.05, 0.08, 0.16) if night else Color(0.80, 0.80, 0.76)
	sm.ground_horizon_color = sm.sky_horizon_color * 0.7
	sm.ground_bottom_color = Color(0.02, 0.02, 0.03) if night else Color(0.20, 0.20, 0.17)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.4
	root.add_child(e)
	var sun_z := float(opts.get("sun", "0.75"))
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Vector3(0.55, -0.50, sun_z))
	sun.light_energy = 0.25 if night else 2.6
	sun.light_color = Color(0.55, 0.7, 1.0) if night else Color(1.0, 0.90, 0.74)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = Mats.paint(Color(0.20, 0.23, 0.12), 0.95)
	root.add_child(ground)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 42.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().use_taa = false
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = float(opts.get("scale", "1.0"))
	for n: String in opts.get("names", "bench0,bench4").split(","):
		var show := Node3D.new()
		root.add_child(show)
		if n.begins_with("bench"):
			var b := Bench.new()
			show.add_child(b)
			b.show_level(int(n.right(1)))
			cam.look_at_from_position(Vector3(-1.45, 1.75, -4.3), Vector3(0.0, 1.22, 0.1))
		elif n == "yard":
			var y := Yard.new()
			show.add_child(y)
			y.position = Vector3.ZERO
			y.station.show_level(int(opts.get("level", "0")))
			cam.look_at_from_position(Vector3(-2.4, 2.4, 7.2), Vector3(1.75, 0.70, 0.3))
		elif n == "house":
			for p in Plan.new().parts:
				var i := MeshInstance3D.new()
				i.mesh = Shapes.body(p)
				i.transform = p.xform
				i.material_override = Mats.glass() if p.shape == &"glass" else Mats.build(p.material)
				show.add_child(i)
				if p.screws.size() + p.plates.size() > 0:
					var h := MeshInstance3D.new()
					h.mesh = Shapes.hardware(p)
					h.transform = p.xform
					h.material_override = Mats.graphite()
					show.add_child(h)
			cam.look_at_from_position(Vector3(-6.0, 2.6, 8.8), Vector3(0.0, 2.35, 0.0))
		for i in int(opts.get("frames", "6")):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://shots/m_%s%s.jpg" % [n, "_night" if night else ""], 0.93)
		print("Bild ", n)
		show.queue_free()
	get_tree().quit()
