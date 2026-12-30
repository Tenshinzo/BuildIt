extends Node
## Prüft alle Geräusche: Dateien, Untergrund der Schritte, Sägezüge, Raumklang, Aussteuerung.
## Mit "save" landet die Aufnahme als Hörprobe in shots/sound.wav.
## godot --headless --path . -- run=sound [save]

var game: Node
var fails := 0
var rec := AudioEffectRecord.new()


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _stand(at: Vector3) -> String:
	game.player.global_position = at
	await get_tree().physics_frame
	await get_tree().physics_frame
	return game._ground()


func _ready() -> void:
	Sounds.set_volume(1.0)
	game.player.active = false
	AudioServer.add_bus_effect(0, rec)
	await _wait(0.5)
	rec.set_recording_active(true)
	var s: Sounds = game.sounds
	await _wait(1.5)

	check(await _stand(Vector3(20, 0.05, 10)) == "step_grass", "Wiese klingt nach Gras")
	for i in 5:
		s.play("step_grass"); await _wait(0.45)
	check(await _stand(Vector3(0, 0.05, 12)) == "step_path", "Weg klingt nach Kies")
	check(await _stand(Vector3(4.0, 0.05, 0)) == "step_stone", "Beton am Haus klingt nach Stein")
	for i in 5:
		s.play("step_path"); await _wait(0.45)
	for m in 3:
		for i in 12:
			s.take(m, i / 12.0); await _wait(0.055)
		await _wait(0.5)
	s.play("swap")
	await _wait(0.8)
	for mat: StringName in [&"stone", &"plaster", &"slate"]:
		for i in 5:
			s.hammer(mat, i == 3)
			if i == 3:
				s.play("perfect")
			await _wait(Worker.BEAT)
		s.play("done")
		await _wait(1.0)

	# Sägen über denselben Weg wie im Spiel
	var w: Worker = game.worker
	var before: int = w._saw_half
	var strokes := 0
	w.set_process(false)
	for i in 120:
		w._stroke += 9.5 / 60.0
		w._saw_sound(true)
		strokes += int(w._saw_half != before)
		before = w._saw_half
		await get_tree().create_timer(1.0 / 60.0).timeout
	w._saw_sound(false)
	check(strokes in [6, 7], "Zwei Sekunden Sägen ergeben %d Züge" % strokes)
	s.play("offcut")
	await _wait(0.9)
	s.running = "screw_loop"
	for i in 40:
		s.gauge = i / 40.0
		await _wait(0.05)
	s.running = ""
	s.play("screw_tight")
	s.play("perfect")
	await _wait(1.2)

	# Jede Stufe klingt nach ihrem Werkzeug
	for up in ["h", "s", "d"]:
		for n in [2, 3, 4]:
			game.site.players[game.player.pid].up["%s%d" % [up, n]] = true
			game.site.player_changed.emit(game.player.pid)
			await get_tree().process_frame
			var act: int = {"h": Plan.HAMMER, "s": Plan.SAW, "d": Plan.SCREW}[up]
			check(w.tier(act) == n - 1, "%s hat Stufe %d" % [up, n])
			if act == Plan.HAMMER:
				for i in 4:
					s.hammer(&"stone", i == 2, n - 1); await _wait(Worker.BEAT)
				continue
			var loop := Sounds.loop_of(act, n - 1)
			s.running = loop
			s.gauge = 0.5
			before = -1
			strokes = 0
			for i in 120:
				w._stroke += 9.5 / 60.0
				if act == Plan.SAW:
					w._saw_sound(true)
					strokes += int(w._saw_half != before)
					before = w._saw_half
				await get_tree().create_timer(1.0 / 60.0).timeout
			check((loop == "") == (act == Plan.SAW and n == 2), "%s%d: %s" % [up, n, loop if loop else "einzelne Züge"])
			check(loop == "" or s._loops[loop].playing and not s._loops[loop].stream_paused, "Läuft beim Arbeiten")
			s.running = ""
			w._saw_sound(false)
			await _wait(0.6)
			check(loop == "" or s._loops[loop].stream_paused, "Schweigt danach")

	for key in Sounds.TUNED:
		s.play(key, 1.06)
		check(s._one[key].pitch_scale == 1.0 and not Sounds.LIST[key][3], "%s bleibt gestimmt" % key)
		await _wait(0.8)

	# Jetpack: zünden, schweben, steigen, schweben, aus
	for other in [false, true]:
		var jet := JetSound.new()
		jet.spatial = other
		game.player.add_child(jet)
		await _wait(0.3)
		check(not jet._parts.jet_hover.playing, "Jetpack ist aus")
		jet.fly(true, 1.0)
		await _wait(1.6)
		check(jet._parts.jet_hover.playing and jet._parts.jet_thrust.playing, "Steigt mit Brummen und Schub")
		jet.fly(true, 0.0)
		await _wait(3.0)
		check(jet._parts.jet_hover.playing and not jet._parts.jet_thrust.playing, "Schwebt nur mit Brummen")
		jet.fly(false)
		await _wait(0.8)
		check(not jet._parts.jet_hover.playing, "Geht wieder aus")
		jet.queue_free()

	# Fertiges Haus: Holzboden und Raumklang
	for id in game.plan.parts.size():
		game.site.done[id] = game.plan.parts[id].total()
	game.site._check_stage()
	for v in game.views:
		v.refresh()
	check(await _stand(Vector3(0.3, Plan.FLOOR + 0.05, 0.8)) == "step_wood", "Boden im Haus klingt nach Holz")
	await _wait(2.5)
	check(s.room > 0.9 and s._reverb.wet > 0.15, "Im fertigen Raum hallt es")
	for i in 5:
		s.play("step_wood"); await _wait(0.45)
	s.hammer(&"stone", false)
	await _wait(1.2)
	check(await _stand(Vector3(12, 0.05, 0)) == "step_grass", "Draußen wieder Gras")
	await _wait(0.8)
	check(s._reverb.wet < 0.01, "Draußen hallt es nicht")
	for key in ["bench", "buy", "deny", "early", "land", "step_stone", "take_glass", "set_glass", "glass_break"]:
		s.play(key); await _wait(1.2)
	game.site.clock = 0.9
	await _wait(8.0)
	check(s._night > 0.95, "Nachts zirpen die Grillen")
	rec.set_recording_active(false)

	var wav := rec.get_recording()
	var data := wav.data
	var peak := 0
	for i in range(0, data.size() - 1, 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	var db := linear_to_db(peak / 32768.0)
	check(db < -0.5 and db > -12.0, "Spitze der Aufnahme %.1f dB" % db)
	if OS.get_cmdline_user_args().has("save"):
		DirAccess.make_dir_absolute("res://shots")
		wav.save_to_wav("res://shots/sound.wav")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))
