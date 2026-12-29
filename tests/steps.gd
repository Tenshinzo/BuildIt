extends "res://tests/climb.gd"
## Läuft am Bahnhof alle Übergänge mit echter Bewegung ab, ohne zu springen, hin und zurück: Tore, Ränder des Vorplatzes,
## Bahnsteigköpfe, Schotter, Gerüsttreppe. Dazu ein Aufzugboden und lose Kisten unter neuem Boden.
## godot --headless --path . -- run=steps kind=station


func _ready() -> void:
	game.guide.enabled = false
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 32
	var s: Site = game.site
	_raise(func(q: Plan.Part) -> bool: return q.stage < 2)
	await _wait(0.5)
	var f := s.field
	f.things[900] = {"kind": Field.CRATE, "by": 0, "at": Transform3D(Basis(), Station.TO * Vector3(-7, 0, 20)), "bag": [1, 0, 0], "auto": true}
	_raise(func(q: Plan.Part) -> bool: return q.label not in ["Gable", "Ceiling beam", "Rafter", "Purlin", "Slate field", "Ridge cap"])
	await _wait(0.5)
	check(is_equal_approx(f.things[900].at.origin.y, Station.TOP), "Kiste steht auf dem neuen Boden")
	f.things.erase(900)
	f.changed.emit()
	for way: Array in [
			["Haupteingang", Vector3(4, 0, 17), Vector3(-4, 0, 17)],
			["Haupteingang am Pfosten", Vector3(3, 0, 15.2), Vector3(-3, 0, 15.2)],
			["Hinterausgang", Vector3(-10, 0, 17), Vector3(-18, 0, 17)],
			["Hinterausgang schräg", Vector3(-11, 0, 18.4), Vector3(-17, 0, 20.4)],
			["hinteres Ende", Vector3(4, 0, 33), Vector3(4, 0, 39)],
			["hinteres Ende am Gebäude", Vector3(1.2, 0, 33), Vector3(1.2, 0, 39)],
			["vorderes Ende", Vector3(5, 0, 3), Vector3(5, 0, -2.5)],
			["Seite hinten", Vector3(5, 0, 30), Vector3(11, 0, 30)],
			["Seite an Gleis 2", Vector3(6, 0, 12), Vector3(11, 0, 12)],
			["über Gleis 1", Vector3(30, 0, 11.5), Vector3(30, 0, 6.8)],
			["zu Bahnsteig 1", Vector3(5, 0, 3), Vector3(12, 0, 3)],
			["zu Bahnsteig 2", Vector3(5, 0, 17.8), Vector3(12, 0, 17.8)],
			["Stufen im Geländer", Vector3(14, 0, 2), Vector3(14, 0, -2.5)],
			["Gerüsttreppe", Vector3(2.6, 0, -4.0), Vector3(-3.9, 0, -3.95)]]:
		for back in 2:
			var a: Vector3 = way[1 + back]
			var b: Vector3 = way[2 - back]
			await _put(Station.TO * a + Vector3.UP * ((Station.DECKS[0] if way[0] == "Gerüsttreppe" and back else Station.deck(s, Station.TO * a)) + 0.02))
			var goal := Station.TO * b
			await walk(goal, 0.4, 7.0)
			var p: Vector3 = game.player.global_position
			check(Vector2(p.x - goal.x, p.z - goal.z).length() < 0.8, "%s %s, Rest %.2f m, Höhe %.2f" % [way[0], "zurück" if back else "hin", Vector2(p.x - goal.x, p.z - goal.z).length(), p.y])
	# Mit dem Stahlwagen durch beide Tore
	s.shared["wl"] = true
	for way: Array in [["Haupteingang", Vector3(4, 0, 17), Vector3(-4, 0, 17)], ["Hinterausgang", Vector3(-10, 0, 17), Vector3(-18, 0, 17)]]:
		await _put(Station.TO * way[1] + Vector3.UP * (Station.deck(s, Station.TO * way[1]) + 0.02))
		f.things[901] = {"kind": Field.CART, "by": 1, "at": Transform3D(Basis(), Station.TO * way[1]), "bag": [3, 0, 0], "auto": true}
		f.changed.emit()
		await _wait(0.3)
		check(game.player.pushing, "Wagen in den Händen")
		var goal: Vector3 = Station.TO * way[2]
		await walk(goal, 0.4, 14.0)
		var p: Vector3 = game.player.global_position
		check(Vector2(p.x - goal.x, p.z - goal.z).length() < 0.8, "%s mit Stahlwagen, Rest %.2f m, Höhe %.2f" % [way[0], Vector2(p.x - goal.x, p.z - goal.z).length(), p.y])
		f.things.erase(901)
		f.changed.emit()
		await _wait(0.2)
	var last := s.plan.parts[-1].id           # die letzte Lampe fehlt, sonst öffnet sich die Abschlusstafel
	_raise(func(q: Plan.Part) -> bool: return q.id != last)
	await _wait(1.0)
	check(s.stage == Interior.STAGE and s.stage_progress(s.stage).x == s.stage_progress(s.stage).y - 1, "Innenausbau steht")
	for way: Array in [
			["von Tor zu Tor", Vector3(1, 0, 18.6), Vector3(-15, 0, 18.6)],
			["in den Wartesaal", Vector3(-7, 0, 13), Vector3(-7, 0, 2.2)],
			["zwischen den Bänken", Vector3(-7, 0, 5.3), Vector3(-12.6, 0, 5.3)],
			["hinter die Theke", Vector3(-4.2, 0, 3), Vector3(-4.2, 0, -0.2)],
			["hinter der Theke", Vector3(-4.2, 0, -0.1), Vector3(-9.6, 0, -0.1)],
			["Cafétisch", Vector3(-7, 0, 10.4), Vector3(-12.9, 0, 10.4)],
			["in den Fahrkartensaal", Vector3(-7, 0, 21), Vector3(-7, 0, 27.4)],
			["am Schalter vorbei", Vector3(-2.6, 0, 26), Vector3(-2.6, 0, 33)],
			["hinter den Schaltern", Vector3(-2.6, 0, 31.5), Vector3(-12.6, 0, 31.5)]]:
		for back in 2:
			var goal: Vector3 = Station.TO * way[2 - back]
			await _put(Station.TO * way[1 + back] + Vector3.UP * (Station.deck(s, Station.TO * way[1 + back]) + 0.02))
			await walk(goal, 0.4, 8.0)
			var p: Vector3 = game.player.global_position
			check(Vector2(p.x - goal.x, p.z - goal.z).length() < 0.8, "%s %s, Rest %.2f m" % [way[0], "zurück" if back else "hin", Vector2(p.x - goal.x, p.z - goal.z).length()])
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


## Baut alles, was dazugehört und an der Reihe ist
func _raise(wanted: Callable) -> void:
	var s: Site = game.site
	var more := true
	while more:
		more = false
		for q in s.plan.parts:
			if s.is_open(q.id) and wanted.call(q):
				more = true
				while not s.is_done(q.id):
					s.push(1, q.id)
