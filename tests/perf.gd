extends "res://tests/shots.gd"
## Misst, was die Grafikkarte je Bild braucht, und was jedes einzelne Merkmal davon kostet.
## godot --path . -- run=perf at=yard,done,room quality=2        (mit "only" nur die Gesamtzeit)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		opts[q[0]] = q[1] if q.size() > 1 else ""
	game.menu.tips = false
	game.menu.quality = int(opts.get("quality", "2"))
	game._settings()
	game.site.clock = 0.42
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for place in opts.get("at", "yard").split(","):
		match place:
			"yard":
				_stand(Vector3(0.6, 0, 28.5), Vector3(0.4, 1.0, 10))
			"done":
				_build(4)
				_stand(Vector3(6.4, 0, 8.6), Vector3(0, 2.3, 0))
			"waiting":            # mit kind=station: der fertige Wartesaal mit seinen Wandlampen
				_build(4)
				_stand(Station.TO * Vector3(-4.6, 0.5, 10.3), Station.TO * Vector3(-8, 1.6, 0))
			"room":
				_build(4)
				_stand(Vector3(0.5, 0.3, 2.1), Vector3(0.0, 1.7, -2.9))
		await _frames(200)
		var full := await _gpu()
		print("%s, Stufe %d, %s: %.2f ms (%d Bilder je Sekunde möglich)" % [place, game.world.quality, get_window().size, full, roundi(1000.0 / full)])
		if opts.has("only"):
			continue
		var e: Environment = game.world.env
		var vp := get_viewport()
		var lamps := game.get_node("House").find_children("*", "OmniLight3D", true, false)
		var tests := {
			"Wandlampen": func(on: bool) -> void:
				for l: OmniLight3D in lamps:
					l.visible = on,
			"indirektes Licht (SDFGI)": func(on: bool) -> void: e.sdfgi_enabled = on,
			"indirektes Licht im Bild (SSIL)": func(on: bool) -> void: e.ssil_enabled = on,
			"Kontaktschatten in Ecken (SSAO)": func(on: bool) -> void: e.ssao_enabled = on,
			"Lichtstrahlen (Nebel)": func(on: bool) -> void: e.volumetric_fog_enabled = on,
			"Sonnenschatten": func(on: bool) -> void: game.world.sun.shadow_enabled = on,
			"Gras": func(on: bool) -> void: game.world.grass.visible = on,
			"Leuchten (Glow)": func(on: bool) -> void: e.glow_enabled = on,
			"FSR2 statt einfach hochrechnen": func(on: bool) -> void: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if on else Viewport.SCALING_3D_MODE_BILINEAR,
			"Gras nah": func(on: bool) -> void: game.world.grass.show_near(on),
			"davon weiche Schatten": func(on: bool) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW),
			"davon Sonnenbreite": func(on: bool) -> void: game.world.sun.light_angular_distance = 0.4 if on else 0.0,
			"davon 4 statt 2 Stufen": func(on: bool) -> void: game.world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			"Schärfe und Korn": func(on: bool) -> void: game.get_node("Post").visible = on,
			"Laterne": func(on: bool) -> void: game.yard.lantern.visible = on,
			"Bauteile und Hologramm": func(on: bool) -> void: game.get_node("House").visible = on,
		}
		for t: String in tests:
			if (t.contains("SDFGI") and not e.sdfgi_enabled) or (t.contains("SSIL") and not e.ssil_enabled):
				continue
			tests[t].call(false)
			await _frames(25)
			var without := await _gpu()
			tests[t].call(true)
			await _frames(60 if t.contains("SDFGI") else 10)
			print("   %-34s %5.2f ms" % [t, full - without])
		var s := vp.scaling_3d_scale
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		for k: float in [0.77, 0.5]:
			vp.scaling_3d_scale = k
			await _frames(25)
			print("   Auflösung %3d %%                    %5.2f ms gesamt" % [k * 100, await _gpu()])
		game._settings.call_deferred()
		game.world.set_quality(game.menu.quality)
		vp.scaling_3d_scale = s
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _gpu() -> float:
	var rid := get_viewport().get_viewport_rid()
	var all: Array[float] = []
	for i in 50:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	all.sort()
	return all[25]
