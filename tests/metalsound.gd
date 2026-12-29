extends Node
## Prüft nur die Töne fürs Metall: Schweißen in drei Stufen, Visier, Stahl, Kran, Wagen, Marker. Dauert etwa 25 Sekunden.
## Mit "save" landet die Aufnahme in shots/metall.wav.
## godot --headless --path . -- run=metalsound [save]

var game: Node
var fails := 0
var rec := AudioEffectRecord.new()


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	Sounds.set_volume(1.0)
	game.player.active = false
	game.weld.set_process(false)      # es meldet sonst in jedem Bild "kein Schweißen"
	AudioServer.add_bus_effect(0, rec)
	await _wait(0.5)
	rec.set_recording_active(true)
	var s: Sounds = game.sounds
	for key: String in ["take_steel", "set_steel", "fit_steel", "visor_down"]:
		s.play(key); await _wait(0.6)
	for tier in 3:
		var loop: String = Sounds.WELDERS[tier] + "_loop"
		for i in 100:
			s.weld(tier, i / 100.0); await _wait(0.016)
		check(s._loops[loop].playing and not s._loops[loop].stream_paused, "%s läuft" % loop)
		s.weld(-1)
		await _wait(0.5)
		check(s._loops[loop].stream_paused, "%s schweigt danach" % loop)
		s.play("weld_done", 1.1)
		check(s._one.weld_done.pitch_scale == 1.0, "Naht fertig bleibt gestimmt")
		await _wait(0.8)
	# Werkzeugschleife und Schweißen stören sich nicht
	s.running = "driver_loop"
	await _wait(0.4)
	s.weld(1)
	s.running = ""
	await _wait(0.6)
	check(s._loops.driver_loop.stream_paused and not s._loops.mig_loop.stream_paused, "Wechsel vom Schrauber zum Schweißen")
	s.weld(-1)
	s.play("visor_up")
	await _wait(0.6)
	for key: String in ["crane_loop", "cart_loop"]:
		var m := MoveSound.new()
		game.player.add_child(m)
		m.position = Vector3(0, 0, -3)
		m.setup(s, key)
		m.move(1.0)
		await _wait(2.0)
		check(m.playing, "%s fährt" % key)
		m.move(0.0)
		await _wait(0.6)
		check(not m.playing, "%s steht" % key)
		m.queue_free()
		s.play("crane_set" if key == "crane_loop" else "set_steel")
		await _wait(0.8)
	s.play("marker")
	await _wait(0.6)
	rec.set_recording_active(false)
	var wav := rec.get_recording()
	var data := wav.data
	var peak := 0
	for i in range(0, data.size() - 1, 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	var db := linear_to_db(maxi(peak, 1) / 32768.0)
	check(db < -4.0 and db > -25.0, "Spitze der Aufnahme %.1f dB" % db)
	if OS.get_cmdline_user_args().has("save"):
		DirAccess.make_dir_absolute("res://shots")
		wav.save_to_wav("res://shots/metall.wav")
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))
