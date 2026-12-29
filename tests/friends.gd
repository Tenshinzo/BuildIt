extends Node
## Bilder der Mehrspieler-Fenster und Bildrate mit sieben Mitspielern, ohne Netz:
## godot --path . -- run=friends user=bild

var game: Node


func shot(name: String, frames := 40) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/f_%s.jpg" % name, 0.9)


func rate() -> int:
	var a := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - a < 2000000:
		await get_tree().process_frame
		n += 1
	return n / 2


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	game.menu.tips = false
	game.menu.limit = 0
	game._settings()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	var s: Start = game.start
	s.player_name = "Tristan"
	s.show_page("main")
	await shot("main", 120)
	s.show_page("join")
	await shot("join")
	s.play.emit({"new": "House with Mia and Tom"})
	game.save()
	var p: Player = game.player
	var pid := p.pid
	p.global_position = Vector3(2.6, 0, 28.0)
	p.reset_physics_interpolation()
	p.face(Vector3(0.6, 1.0, 22))
	await shot("empty", 90)
	print("allein: %d fps bei %s" % [await rate(), get_window().size])
	var names := ["Tristan", "Mia", "Tom", "Lena", "Paul", "Ida", "Ben", "Zoe"]
	var all := {pid: {"name": "Tristan", "color": 0}}
	for i in range(1, 8):
		all[1000 + i] = {"name": names[i], "color": i}
	var net: Net = game.net
	net.state = Net.HOST
	net._everyone(all)
	net.state = Net.SOLO
	_drive(net)
	await shot("crowd", 120)
	print("mit sieben Mitspielern: %d fps" % await rate())
	net.state = Net.HOST
	game.online.code = "K7M2QX"
	net.changed.emit()
	game.site.players[pid].bag = [12, 8, 5]
	game.hud.gift("Mia", 1, 6)
	p.global_position = Vector3(1.0, 0, 25.6)
	p.reset_physics_interpolation()
	p.face(net.mates[1001].global_position + Vector3(0, 1.0, 0))
	await shot("give")
	print("Hinweis: ", game.hud._prompt.text)
	var had: int = game.site.players[1001].bag[0]
	game.worker.back_held = true
	for i in 60:
		await get_tree().process_frame
	game.worker.back_held = false
	print("Mia hat jetzt %d Steine mehr" % (game.site.players[1001].bag[0] - had))
	p.active = false
	s.show_page("friends")
	await shot("friends")
	s.close()
	game.menu.open(true, "Audio")
	await shot("voice")
	game.menu.visible = false
	s.close()
	p.active = true
	p.global_position = Vector3(3.0, 5.0, 27)
	while p.stun <= 0.0:
		await get_tree().physics_frame
	await shot("stun", 60)
	net.state = Net.SOLO
	s.show_page("worlds")
	await shot("worlds")
	game.menu.open(true)
	s.close()
	await shot("menu")
	Saves.discard(net.world_id)
	get_tree().quit()


func _drive(net: Net) -> void:
	var kinds := [[0, 1.0, 24.0], [4.2, -2.0, 20.0], [0, 3.2, 24.6], [6.5, -4.0, 17.0], [0, -1.4, 23.0], [0, 2.2, 21.4], [3.0, 5.0, 19.0]]
	while is_inside_tree():
		var i := 0
		for m: Mate in net.mates.values():
			var k: Array = kinds[i]
			var t := Time.get_ticks_msec() * 0.001
			var b := PackedByteArray()
			b.resize(Mate.BYTES)
			b[0] = m.color
			b.encode_u32(1, Time.get_ticks_msec())
			var a: float = t * k[0] / 2.0 + i
			var at := Vector3(k[1], 0, k[2]) + (Vector3(cos(a), 0, sin(a)) * 2.0 if k[0] > 0.0 else Vector3.ZERO)
			var v := Vector3(-sin(a), 0, cos(a)) * float(k[0])
			for q in 3:
				b.encode_float(5 + q * 4, at[q])
				b.encode_half(21 + q * 2, v[q])
			b.encode_half(17, atan2(-v.x, -v.z) if k[0] > 0.0 else PI + 0.3 * i)
			b[27] = 1 | (2 if i == 4 else 0)
			b[28] = (i % 3) | (1 << 2) | ((i % 3 + 1) << 4 if i in [2, 5] else 0)
			m.receive(b)
			if i < 2:
				m.voice.talking = 0.25
			i += 1
		await get_tree().create_timer(0.05).timeout
