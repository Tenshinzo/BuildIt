extends "res://tests/net.gd"
## Mehrspieler am Bahnhof: Der Gast wählt nichts, er landet auf der Baustelle des Hosts. Beide fahren die Draisine.
## godot --headless --path . -- run=visit user=host   und gleichzeitig   user=mia


func _host() -> void:
	for f in ["open", "in", "called", "rode", "left"]:
		DirAccess.remove_absolute("user://flag_" + f)
	game.start.player_name = "Tristan"
	game.start.play.emit({"new": "Testhaus", "kind": Plan.STATION})
	var s: Site = game.site
	check(game.plan.kind == Plan.STATION, "Der Host baut am Bahnhof")
	check(s.plan == game.plan and game.views.size() == game.plan.parts.size(), "%d Teile stehen da" % game.views.size())
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return seen("in"), "Mia ist da", 40.0)
	check(not s.field.has_car(), "Ohne Gleis keine Draisine")
	for p in s.plan.parts:
		if p.stage == 0 and p.label in ["Ballast", "Ballast bed", "Sleeper", "Track section"]:
			while not s.is_done(p.id):
				s.push(game.player.pid, p.id)
	await until(func() -> bool: return s.field.has_car(), "Gleis fertig, Draisine da")
	await until(func() -> bool: return seen("called"), "Mia hat sie losgeschickt")
	await until(func() -> bool: return s.field.lifts[0], "Der Host weiß davon")
	await until(func() -> bool: return seen("rode"), "Mia ist gefahren", 25.0)
	check(game.gear._car.x > 0.99, "Auch hier steht sie am anderen Ende")
	# Dach drauf: Beide sehen den Zug, Mia bestellt, holt ab und stellt auf
	for p in s.plan.parts:
		if p.stage < 3 or p.label == "Pedestal":
			s.done[p.id] = p.total()
			s.part_changed.emit(p.id)
	s.money = 5000
	s._check_stage()
	await until(func() -> bool: return game.arrival.running, "Zwischensequenz beim Host")
	game.arrival.running = false
	var f := s.field.freight
	await until(func() -> bool: return f.at_spot(5) >= 0, "Mia hat bestellt", 25.0)
	var id := f.at_spot(5)
	check(s.money >= 5000, "Deko kostet nichts")
	await until(func() -> bool: return f.pieces[id].state == Freight.LOOSE and f.pieces[id].by > 1, "Mia trägt", 30.0)
	await wait(0.5)
	check(not f.take_deco(game.player.pid, id), "Der Host kann es ihr nicht wegnehmen")
	var mia: Mate = game.net.mates.values()[0]
	check(mia.robot.haul and game.railway._pieces[id].node.global_position.distance_to(mia.global_position) < 2.0, "Der Host sieht es in ihren Armen")
	flag("saw")
	await until(func() -> bool: return f.pieces[id].state == Freight.PLACED, "Es steht")
	await until(func() -> bool: return f.pieces.size() > 1 and f.pieces.values()[1].by > 1, "Mia hält das zweite", 60.0)
	game.save()
	await until(func() -> bool: return seen("left"), "Mia ist weg")
	await until(func() -> bool: return f.pieces.values().all(func(q: Dictionary) -> bool: return q.by == 0), "Was sie trug, steht jetzt da", 20.0)


func _mia() -> void:
	game.start.player_name = "Mia"
	check(game.plan.kind == Plan.HOUSE, "Mia kommt vom kleinen Haus")
	await _join_in()
	var s: Site = game.site
	await until(func() -> bool: return game.plan.kind == Plan.STATION and s.stage == 0, "Mia steht am Bahnhof, zuerst kommt das Gleis")
	check(s.plan == game.plan and game.views.size() == game.plan.parts.size(), "alle Teile da")
	flag("in")
	await until(func() -> bool: return s.field.has_car() and not game.gear._car.is_empty(), "Draisine ist auch bei Mia da")
	var p: Player = game.player
	var at := Station.car_at(false) + Vector3(0.1, Station.CAR_DECK + 0.05, 0.9)
	p.global_position = at
	p.velocity = Vector3.ZERO
	await wait(0.5)
	s.field.call_lift(p.pid, 0)
	flag("called")
	await until(func() -> bool: return game.gear._car.x > 0.99, "Draisine ist am anderen Ende", 25.0)
	await wait(0.3)
	var off := p.global_position - at - (Station.car_at(true) - Station.car_at(false))
	check(off.length() < 0.6, "Mia ist mitgefahren, %s verrutscht" % off)
	flag("rode")
	await until(func() -> bool: return game.arrival.running, "Zwischensequenz bei Mia", 30.0)
	game.arrival.running = false
	await wait(0.5)
	var f := s.field.freight
	check(f.order_deco(p.pid, 5, Freight.choices(5)[0]), "bestellt")
	await until(func() -> bool: return f.trains.has(0) and f.trains[0].t >= Freight.ARRIVE, "Zug ist da", 25.0)
	var id := f.at_spot(5)
	check(f.take_deco(p.pid, id), "abgeholt")
	await until(func() -> bool: return f.carried(p.pid) == id and p.bearing, "in Mias Armen")
	await until(func() -> bool: return seen("saw"), "Host hat es gesehen")
	check(f.put_deco(p.pid, 5), "aufgestellt")
	await until(func() -> bool: return f.pieces[id].state == Freight.PLACED, "steht am Platz")
	f.order_deco(p.pid, 6, Freight.choices(6)[0])
	await until(func() -> bool: return f.trains.has(0) and f.at_spot(6) == f.trains[0].piece and f.trains[0].t >= Freight.ARRIVE, "zweiter Zug ist da", 45.0)
	f.take_deco(p.pid, f.at_spot(6))
	await until(func() -> bool: return p.bearing, "zweites in den Armen")
	await wait(2.0)
	flag("left")
