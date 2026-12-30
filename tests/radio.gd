extends "res://tests/net.gd"
## Kommt gesprochener Ton wirklich am Ausgang der anderen an? Gemessen wird hinter allen Reglern, mit einem
## künstlichen Ton statt Mikrofon. Drei Programme gleichzeitig: godot --headless --path . -- run=radio user=host   (dazu mia, tom)
## Bilder ohne Netz: godot --path . -- run=radio

const TONE := 700.0
var ear := AudioEffectCapture.new()
var under := AudioEffectCapture.new()
var valve := 32.0        ## wie viel ENet von den Sprachpaketen durchlässt, 32 ist alles
var sent := 0


func _ready() -> void:
	if "user=" not in " ".join(OS.get_cmdline_user_args()):
		await get_tree().process_frame
		await _pictures()
		get_tree().quit()
		return
	ear.buffer_length = 4.0
	under.buffer_length = 4.0
	AudioServer.add_bus_effect(0, ear)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(Sounds.RADIO), under)
	for b in [&"Work", &"Outside"]:      # nur Stimmen messen, nicht Wind und Vögel
		AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	game.menu.volume = 0.8
	Sounds.set_volume(0.8)
	game.mic.packet.connect(func(_d: PackedByteArray) -> void: sent += 1)
	await super()


func _process(_delta: float) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		for id in multiplayer.get_peers():
			if game.net.state == Net.HOST or id == 1:
				valve = minf(valve, peer.get_peer(id).get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))


## Stärke des Prüftons in dB, je Block von 10 ms
func blocks(from: AudioEffectCapture) -> PackedFloat32Array:
	var rate := AudioServer.get_mix_rate()
	var n := int(rate / 100.0)
	var data := from.get_buffer(from.get_frames_available())
	var out := PackedFloat32Array()
	for b in data.size() / n:
		var re := 0.0
		var im := 0.0
		for i in n:
			var v := (data[b * n + i].x + data[b * n + i].y) * 0.5
			re += v * cos(TAU * TONE * i / rate)
			im += v * sin(TAU * TONE * i / rate)
		out.append(linear_to_db(maxf(2.0 * sqrt(re * re + im * im) / n, 0.00001)))
	return out


## Hört zu, bis der Sprecher fertig ist: [lautester Pegel, davon über Funk, Verzögerung in ms]
func listen(what: String) -> Array:
	await until(func() -> bool: return seen("go_" + what), "%s: bereit" % what, 30.0)
	ear.clear_buffer()
	under.clear_buffer()
	var top := -100.0
	var radio := -100.0
	var first := 0.0
	while not seen("end_" + what):
		await get_tree().process_frame
		var now := Time.get_unix_time_from_system()
		var all := blocks(ear)
		for i in all.size():
			top = maxf(top, all[i])
			if first == 0.0 and all[i] > -45.0:
				first = now - (all.size() - i) * 0.01
		for v in blocks(under):
			radio = maxf(radio, v)
	var began := float(FileAccess.get_file_as_string("user://flag_began_" + what))
	return [top, radio, (first - began) * 1000.0 if first else -1.0]


## Mit gedrückter Taste sprechen. feed() ist genau die Stelle, an der sonst das Mikrofon ankommt.
func say(what: String, key := true, seconds := 1.2) -> void:
	if key:
		game._key(KEY_Q, true)
		check(game.player.on_air and game.mic.radio and not game.mic.enabled, "%s: Funk an, Mikrofon mit V aus" % what)
	flag("go_" + what)
	await wait(0.5)
	var at := Time.get_ticks_msec()
	FileAccess.open("user://flag_began_" + what, FileAccess.WRITE).store_string("%.4f" % Time.get_unix_time_from_system())
	var k := 0
	while k < seconds * 100.0:
		await get_tree().process_frame
		while (Time.get_ticks_msec() - at) / 10.0 > k + 1:       # nur, was bis jetzt wirklich gesprochen wäre
			var part := PackedVector2Array()
			for i in 480:
				part.append(Vector2.ONE * 0.3 * sin((k * 480 + i) / 48000.0 * TAU * TONE))
			game.mic.feed(part, 48000.0)
			k += 1
	if key:
		game._key(KEY_Q, false)
	await wait(0.8)
	flag("end_" + what)
	await wait(0.5)


func stand(at: Vector3) -> void:
	game.player.jump_to(at)


func _host() -> void:
	for a in ["far", "near", "off", "back"]:
		for b in ["go_", "end_", "began_"]:
			DirAccess.remove_absolute("user://flag_" + b + a)
	for f in ["open", "ready", "close", "owned", "bye"]:
		DirAccess.remove_absolute("user://flag_" + f)
	game.start.player_name = "Tristan"
	game.start.play.emit({"new": "Testhaus"})
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return game.net.people.size() == 3, "zwei Gäste sind da", 25.0)
	game.start.back.emit()
	stand(Vector3(0, 0, -34))
	for who in ["Mia", "Tom"]:
		game.site._own(mate(who).pid, "wt")
	await wait(1.0)
	flag("ready")
	var r := await listen("far")
	check(r[0] > -60.0, "Funk hat jeder von Anfang an, %d m weit zu hören (%.0f dB)" % [roundi(game.player.global_position.distance_to(mate("Mia").global_position)), r[0]])
	await until(func() -> bool: return seen("end_off"), "Mia ist fertig", 40.0)
	game.site._own(game.player.pid, "wt")
	await wait(2.5)              # der Kaufklang soll nicht mitgemessen werden
	flag("owned")
	r = await listen("back")
	check(r[0] > -40.0 and r[1] > -40.0, "Gast zum Host über Funk: %.0f dB, Verzögerung %.0f ms" % [r[0], r[2]])
	check(valve >= 32.0, "Host lässt alle Sprachpakete durch: %d von 32" % valve)
	await until(func() -> bool: return seen("bye"), "Schluss", 10.0)
	await wait(1.5)


func _mia() -> void:
	game.start.player_name = "Mia"
	await _join_in()
	await until(func() -> bool: return seen("ready") and game.site.has(game.player.pid, "wt"), "bereit", 25.0)
	stand(Vector3(0, 0, 32))
	await wait(1.0)
	await say("far")
	await until(func() -> bool: return seen("close"), "Tom steht daneben", 20.0)
	await wait(0.5)
	await say("near")
	await say("off", false)
	await wait(0.2)
	var r := await listen("back")
	check(r[0] > -40.0 and r[1] < -60.0, "neben Tom hört Mia ihn direkt, nicht aus dem Gerät: %.0f dB, Verzögerung %.0f ms" % [r[0], r[2]])
	check(valve >= 32.0, "Mia lässt alle Sprachpakete durch: %d von 32, %d gesprochen" % [valve, sent])
	flag("bye")


func _tom() -> void:
	game.start.player_name = "Tom"
	await _join_in()
	await until(func() -> bool: return seen("ready"), "bereit", 25.0)
	stand(Vector3(0, 0, -20))
	var m := mate("Mia")
	var r := await listen("far")
	check(r[0] > -40.0 and r[1] > -40.0, "52 m weit über Funk: %.0f dB am Ausgang, Verzögerung %.0f ms" % [r[0], r[2]])
	check(m.voice.received == 0 and m.radio.received > 25, "%d Pakete, alle über Funk" % m.radio.received)
	check(m.robot._talk == 0.0 and not m.robot.on_air, "Gerät wieder an der Brust")
	var before: int = m.radio.received
	stand(Vector3(3, 0, 32))
	await wait(0.8)
	flag("close")
	r = await listen("near")
	check(r[0] > -40.0 and r[1] < -60.0, "daneben nur direkt: %.0f dB, Funk %.0f dB, Verzögerung %.0f ms" % r)
	check(m.radio.received == before and m.voice.received > 25 and m.voice.received < 48, "nichts doppelt: %d Pakete für 1,2 s und Nachlauf" % m.voice.received)
	await until(func() -> bool: return seen("owned"), "Host hat jetzt ein Gerät", 30.0)
	await wait(0.3)
	await say("back")
	await until(func() -> bool: return seen("bye"), "Schluss", 10.0)


# --- Bilder ---

func shot(name: String, frames := 40) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/r_%s.jpg" % name, 0.9)


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var p: Player = game.player
	game.site.players[p.pid].up["wt"] = true
	game.worker.visible = false
	stand(Vector3(6, 0, 28))
	var all := []
	for i in 5:
		var r := Robot.new(Robot.COLORS[i])
		game.add_child(r)
		r.position = Vector3(4.4 + i * 0.8, 0, 25.9)
		r.rotation.y = PI + [0.6, 0.0, 0.0, -0.4, -0.8][i]
		var on := {}
		for u in Robot.VISIBLE:
			on[u] = u == "wt" or i == 3 and u in ["v1", "v2", "t0"]
		r.equip(on, [0, 0, 0])
		r.on_air = i > 0
		r.talking = i > 0
		r.rifle = i == 4
		r.haul = i == 2
		all.append(r)
	get_tree().process_frame.connect(func() -> void:
		for r: Robot in all:
			r.animate(0.016))
	p.face(Vector3(6, 1.2, 25.9))
	await shot("figuren", 60)
	stand(Vector3(5.2, 0, 26.9))
	p.face(Vector3(5.2, 1.4, 25.9))
	await shot("nah", 20)
	game.worker.visible = true
	stand(Vector3(6, 0, 34))
	p.face(Vector3(5.9, 1.1, 25))
	p.on_air = true
	await shot("griff", 8)
	await shot("selbst")
	p.pitch = -0.9
	await shot("unten")
	p.pitch = 0.7
	await shot("oben")
