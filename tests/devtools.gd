extends "res://tests/gadgets.gd"
## Seite "Developer Tools": Der echte Spielstand bleibt unberührt, Upgrades, sofort bauen, Abschnitte, Uhrzeit, Fliegen, Cutscenes.
## Nur aus dem Projektordner: godot --headless --path . -- run=devtools user=dev

class Scenes extends Node:
	var played := &""
	func list() -> Array[Dictionary]:
		return [{"id": &"train", "name": "The train arrives"}]
	func play(id: StringName) -> void:
		played = id


func _ready() -> void:
	var step: int = Engine.get_meta("step", 0)
	fails = Engine.get_meta("fails", 0)
	Engine.set_meta("step", step + 1)
	await _wait(0.3)
	var t: Control = game.menu.extra["Developer Tools"]
	if step == 0:
		check(not t.allowed(), "Auf dem Startbildschirm geht nichts")
		game._go({"new": "Dom", "kind": "station"})
		await _wait(0.5)
		var s: Site = game.site
		var real: String = game.net.world_id
		var pid: int = game.player.pid
		check(game.playing and not t.is_copy(), "Echte Baustelle läuft")
		s.money = 123.0
		game.menu.open(true, "Developer Tools")
		await _wait(0.2)
		check(not t.is_copy() and t._marks.size() == Upgrades.LIST.size(), "Seite öffnen ändert nichts, %d Upgrades" % t._marks.size())
		await shot("devtools")
		t.get_child(0).scroll_vertical = 700
		await shot("devtools2")
		game.net.state = Net.HOST
		t.add_nuts(1000.0)
		t.set_upgrade("h2", true)
		t.finish_section()
		t.set_fly(true)
		check(s.money == 123.0 and not s.has(pid, "h2") and s.stage == 0 and not t.fly and not t.is_copy(), "Mit Mitspielern geht nichts")
		game.net.state = Net.SOLO
		# Ab hier Testkopie
		t.add_nuts(1000.0)
		var copy: String = game.net.world_id
		var before := FileAccess.get_file_as_string(Saves.path(real))
		check(copy != real and t.is_copy() and s.money == 1123.0, "Erster Eingriff macht eine Testkopie: %s" % game.net.world_name)
		check(float(Saves.read(real).site.money) == 123.0, "Echter Stand mit 123 gespeichert")
		t.all_upgrades(true)
		check(Upgrades.LIST.all(func(u: Dictionary) -> bool: return s.has(pid, u.id)), "Alle Upgrades an")
		await _wait(1.0)
		check(s.field.bots.size() > 0, "Robos sind da: %d" % s.field.bots.size())
		t.set_upgrade("h2", false)
		check(not s.has(pid, "h2") and s.has(pid, "h3"), "Eines einzeln aus")
		t.all_upgrades(false)
		await _wait(1.0)
		check(not Upgrades.LIST.any(func(u: Dictionary) -> bool: return s.has(pid, u.id)) and s.gold == 0 and game.gadgets.current == "", "Alle Upgrades aus")
		check(s.field.bots.is_empty(), "Robos sind weg")
		t.set_clock(23.0)
		check(World.is_night(s.clock), "Nacht eingestellt")
		t.set_mode("endless", true)
		s.players[pid].bag = [0, 0, 0]
		await _wait(0.2)
		check(s.players[pid].bag.min() >= 1, "Endloses Material: %s" % str(s.players[pid].bag))
		# Sofort bauen mit gehaltener Maustaste
		game.menu.closed.emit()
		await _wait(0.2)
		t.set_mode("instant", true)
		var id := s.plan.parts.find_custom(func(p: Plan.Part) -> bool: return s.is_open(p.id))
		var at: Vector3 = s.plan.parts[id].xform.origin
		await _put(at + Vector3(0, 0, 3.0))
		_look_at(at)
		await _wait(0.3)
		id = t.aimed()
		check(id >= 0, "Bauteil unter dem Fadenkreuz")
		var done := s.done.duplicate()
		game.worker.held = true
		await _wait(0.4)
		game.worker.held = false
		check(id >= 0 and s.is_done(id) and s.done != done, "Sofort gebaut")
		# Fliegen
		t.set_fly(true)
		var y: float = game.player.global_position.y
		_hold(KEY_SPACE, true)
		await _wait(0.6)
		_hold(KEY_SPACE, false)
		check(game.player.global_position.y > y + 2.0, "Fliegt %.1f m hoch" % (game.player.global_position.y - y))
		t.set_fly(false)
		await _wait(0.2)
		# Cutscenes
		var c := Scenes.new()
		c.name = "Cutscenes"
		game.add_child(c)
		game.menu.open(true, "Developer Tools")
		await _wait(0.2)
		var b := t.find_children("*", "Button", true, false).filter(func(q: Button) -> bool: return q.text == "The train arrives")
		check(b.size() == 1, "Cutscene steht in der Liste")
		if b:
			b[0].pressed.emit()
		check(c.played == &"train" and not game.menu.visible, "Cutscene läuft, Menü ist zu")
		t.finish_section()
		check(s.stage == 1, "Abschnitt fertig")
		game.save()
		check(FileAccess.get_file_as_string(Saves.path(real)) == before, "Echter Stand unverändert auf der Platte")
		Engine.set_meta("fails", fails)
		Engine.set_meta("real", [real, before])
		t.go_to(3)
	elif step == 1:
		check(game.playing and t.is_copy() and game.site.stage == 3 and game.site.stage_progress(3).x == 0, "Sprung vor zu Abschnitt 4")
		check(t.instant and t.endless, "Schalter bleiben an")
		Engine.set_meta("fails", fails)
		t.go_to(0)
	elif step == 2:
		check(game.site.stage == 0 and game.site.stage_progress(0).x == 0, "Sprung zurück an den Anfang")
		Engine.set_meta("fails", fails)
		t.go_to(game.site.plan.stages.size())
	elif step == 3:
		check(game.site.finished(), "Alles fertig")
		Engine.set_meta("fails", fails)
		t.back()
	else:
		var real: Array = Engine.get_meta("real")
		check(game.net.world_id == real[0] and game.site.money == 123.0 and game.site.stage == 0 and not t.is_copy(), "Zurück auf der echten Baustelle")
		game.worker.held = true
		await _wait(0.4)
		check(game.site.done.count(0.0) == game.site.done.size() and not t.is_copy(), "Schalter wirken dort nicht von selbst")
		game.playing = false
		for f in DirAccess.get_files_at(Saves.dir):
			DirAccess.remove_absolute(Saves.dir + "/" + f)
		DirAccess.remove_absolute(t._file())
		print("OK" if fails == 0 else "FEHLER: %d" % fails)
		get_tree().quit(int(fails > 0))


func _look_at(at: Vector3) -> void:
	var to: Vector3 = at - (game.player.global_position + Vector3.UP * Player.EYE)
	game.player.yaw = atan2(-to.x, -to.z)
	game.player.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func _hold(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)
