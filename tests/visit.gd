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
	finish(1)
	game.start.show_page("friends")
	game.start.invite.emit()
	await until(func() -> bool: return game.net.state == Net.HOST, "Baustelle ist offen")
	flag("open")
	await until(func() -> bool: return seen("in"), "Mia ist da", 40.0)
	check(not s.field.has_car(), "Ohne Gleis keine Draisine")
	for p in s.plan.parts:
		if p.stage == 1 and p.label in ["Ballast", "Ballast bed", "Sleeper", "Track section"]:
			while not s.is_done(p.id):
				s.push(game.player.pid, p.id)
	await until(func() -> bool: return s.field.has_car(), "Gleis fertig, Draisine da")
	await until(func() -> bool: return seen("called"), "Mia hat sie losgeschickt")
	await until(func() -> bool: return s.field.lifts[0], "Der Host weiß davon")
	await until(func() -> bool: return seen("rode"), "Mia ist gefahren", 25.0)
	check(game.gear._car.x > 0.99, "Auch hier steht sie am anderen Ende")
	game.save()
	await until(func() -> bool: return seen("left"), "Mia ist weg")


func _mia() -> void:
	game.start.player_name = "Mia"
	check(game.plan.kind == Plan.HOUSE, "Mia kommt vom kleinen Haus")
	await _join_in()
	var s: Site = game.site
	await until(func() -> bool: return game.plan.kind == Plan.STATION and s.stage == 1, "Mia steht am Bahnhof, Bahnsteig 1 ist fertig")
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
	var packed: int = game.views.filter(func(v: PartView) -> bool: return v.pile.has(v.part.id)).size()
	check(packed == s.plan.parts.filter(func(q: Plan.Part) -> bool: return s.is_done(q.id)).size(), "%d fertige Teile sind zusammengefasst" % packed)
	await until(func() -> bool: return game.gear._car.x > 0.99, "Draisine ist am anderen Ende", 25.0)
	await wait(0.3)
	var off := p.global_position - at - (Station.car_at(true) - Station.car_at(false))
	check(off.length() < 0.6, "Mia ist mitgefahren, %s verrutscht" % off)
	flag("rode")
	await wait(1.0)
	flag("left")
