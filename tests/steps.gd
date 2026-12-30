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
	_raise(func(q: Plan.Part) -> bool: return q.label not in ["Gable", "Ceiling beam", "Rafter", "Purlin", "Roof boarding", "Eaves board", "Ridge boards"] and q.stage != Station.STEEL)
	await _wait(0.5)
	check(is_equal_approx(f.things[900].at.origin.y, Station.TOP), "Kiste steht auf dem neuen Boden")
	f.things.erase(900)
	f.changed.emit()
	for way: Array in [
			["Haupteingang", Vector3(4, 0, 17), Vector3(-4, 0, 17)],
			["Haupteingang am Pfosten", Vector3(3, 0, 16.0), Vector3(-3, 0, 16.0)],
			["Hinterausgang", Vector3(-10, 0, 17), Vector3(-18, 0, 17)],
			["Hinterausgang schräg", Vector3(-11, 0, 17.9), Vector3(-17, 0, 17.0)],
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
	await _doors()
	# Stahldach: mit einem Träger in den Händen über die Treppentürme auf die Bahnsteigdächer, vom Gerüst auf das Gebäudedach
	_raise(func(q: Plan.Part) -> bool: return q.stage < Station.STEEL)
	await _wait(0.5)
	game.arrival.running = false
	await _wait(1.0)
	check(s.stage == Station.STEEL and game.yard._scaffold != null, "Gerüst steht zum Stahldach wieder")
	check(s.pane_take(1, Site.BEAM), "Träger in den Händen")
	for t: Vector3 in Station.TOWERS:
		await _put(Station.TO * Vector3(t.x + t.y * 5.4, 0, t.z) + Vector3.UP * (Station.TOP + 0.02))
		for x: float in [0.6, -2.0]:
			await walk(Station.TO * Vector3(t.x + t.y * x, 0, t.z), 0.4, 9.0)
		var p: Vector3 = game.player.global_position
		var goal := Station.TO * Vector3(t.x - t.y * 2.0, 0, t.z)
		check(Vector2(p.x - goal.x, p.z - goal.z).length() < 0.8 and p.y > 3.2, "Treppenturm %s, Höhe %.2f, Rest %.2f" % [t, p.y, Vector2(p.x - goal.x, p.z - goal.z).length()])
	s.pane_return(1)
	var last: int = s.plan.parts.filter(func(q: Plan.Part) -> bool: return q.stage == Interior.STAGE)[-1].id           # die letzte Lampe fehlt, sonst öffnet sich die Abschlusstafel
	_raise(func(q: Plan.Part) -> bool: return q.id != last)
	await _wait(0.5)
	game.arrival.running = false      # die Zwischensequenz hält den Spieler sonst fest
	await _wait(1.0)
	check(s.stage == Interior.STAGE and s.stage_progress(s.stage).x == s.stage_progress(s.stage).y - 1, "Innenausbau steht")
	for way: Array in [
			["von Tor zu Tor", Vector3(1, 0, 18.1), Vector3(-15, 0, 18.1)],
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


## Beide Tore gehen zu und auf. Zu ist zu, und wer in der Tür steht, wird nicht eingeklemmt.
func _doors() -> void:
	var f: Field = game.site.field
	for nr in 2:
		var x: float = [0.0, -14.0][nr]
		var outside := Station.TO * Vector3(x + [3.0, -3.0][nr], 0, 17)
		var inside := Station.TO * Vector3(x + [-3.0, 3.0][nr], 0, 17)
		await _put(outside + Vector3.UP * (Station.deck(game.site, outside) + 0.02))
		check(not f.doors[nr] and f.swing(1, nr) and f.doors[nr], "Tor %d schließt" % nr)
		await _wait(2.0)
		await walk(inside, 0.4, 3.0)
		var left: float = (Station.TO.affine_inverse() * game.player.global_position).x - x
		check(left * [1.0, -1.0][nr] > -0.45, "Tor %d zu: niemand geht durch, x %.2f" % [nr, left])
		f.swing(1, nr)
		await _wait(2.0)
		await walk(inside, 0.4, 7.0)
		check(Vector2(game.player.global_position.x - inside.x, game.player.global_position.z - inside.z).length() < 0.8, "Tor %d wieder offen" % nr)
		var middle := Station.TO * Vector3(x + [-0.45, 0.45][nr], 0, 17)      # mitten im Schwenk stehen bleiben
		await _put(middle + Vector3.UP * (Station.deck(game.site, middle) + 0.02))
		f.swing(1, nr)
		await _wait(2.5)
		await walk(inside, 0.4, 7.0)
		check(Vector2(game.player.global_position.x - inside.x, game.player.global_position.z - inside.z).length() < 0.8, "Tor %d: aus dem Türrahmen kommt man heraus" % nr)
		f.swing(1, nr)
		await _wait(2.0)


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
