extends SceneTree
## Prüft Bestellen, Liefern und Aufstellen der Deko ohne Bild.
## godot --headless --path . -s tests/freight.gd

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FEHLER: ", what)


func _run(s: Site, seconds: float) -> void:
	for i in ceili(seconds * 10.0):
		s.field.freight.tick(0.1)


func _init() -> void:
	var plan := Plan.new(Plan.STATION)
	var s := Site.new(plan)
	s.join(1)
	s.join(2)
	var f := s.field.freight
	s.money = 0
	check(not f.open() and not f.order_deco(1, 4, 0), "Bestellen vor dem Dach")
	for p in plan.parts:
		if p.stage < Station.ROOFED:
			s.done[p.id] = p.total()
	s._check_stage()
	check(s.stage == Station.ROOFED and f.open() and f.usable(0) and not f.usable(1), "Nach dem Dach ist der Bahnhof offen")
	check(not f.ready(0) and f.ready(4), "Ein Sockel zählt erst, wenn er steht")
	for p in plan.parts:
		if p.label != "Track section" or p.stage == 0:
			s.done[p.id] = p.total()
	for k in Freight.SPOTS.size():
		check(f.ready(k) and (Freight.choices(k).size() > 1 or Freight.SPOTS[k].kind == Decor.HANGING), "Platzhalter %d hat Auswahl" % k)
	_room(plan)

	# Zwei Bestellungen, ein Gleis
	var big: int = Freight.choices(4)[0]
	var money := s.money
	check(f.order_deco(1, 4, big) and s.money == money, "bestellt, ohne Muttern")
	check(not f.order_deco(2, 4, big), "derselbe Platz nicht zweimal")
	check(f.order_deco(2, 5, Freight.choices(5)[1]), "zweites Stück")
	check(not f.order_deco(1, 6, Freight.choices(0).filter(func(i: int) -> bool: return i not in Freight.choices(6))[0]), "Statue passt nicht auf den Boden")
	_run(s, 1.0)
	check(f.pieces[1].state == Freight.RIDING and f.pieces[2].state == Freight.WAITING, "ein Zug je Gleis")
	check(not f.take_deco(1, 1), "vom fahrenden Zug nehmen")
	_run(s, 60.0)
	check(f.trains[0].t == Freight.ARRIVE, "Er wartet auf die Abholung")

	# Speichern mit wartendem Zug
	var t := Site.new(plan)
	t.join(1)
	t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(t.field.freight.pieces.size() == 2 and t.field.freight.trains.has(0) and t.field.freight.take_deco(1, 1), "Der wartende Zug steht im Spielstand")

	check(f.take_deco(1, 1) and f.carried(1) == 1 and s.busy(1), "abgeholt")
	check(not f.take_deco(2, 1) and not f.take_deco(1, 2), "nur einer trägt es, und nur eines")
	# Speichern beim Tragen
	t = Site.new(plan)
	t.join(1)
	t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var q: Dictionary = t.field.freight.pieces[1]
	check(q.by == 0 and q.state == Freight.LOOSE and absf((Station.TO.affine_inverse() * q.at.origin).z - Freight.TRACKS[0].x) > 2.0, "Getragenes steht nach dem Laden auf dem Bahnsteig")
	_run(s, Freight.END - Freight.ARRIVE + 1.0)
	check(f.pieces[2].state == Freight.RIDING, "Danach kommt der nächste Zug")

	# Abstellen auf dem Gleis, Träger geht
	check(f.drop_deco(1, Transform3D(Basis(), Station.TO * Vector3(30, 0.3, 8.0))), "abgestellt")
	check(absf((Station.TO.affine_inverse() * f.pieces[1].at.origin).z - 8.0) > 2.0, "nichts bleibt auf dem Gleis")
	check(f.take_deco(2, 1), "wieder genommen")
	s.field.drop_of(2, Vector3(3, 0, 3))
	check(f.pieces[1].by == 0, "Wer geht, lässt es stehen")
	# Tauschen: das Stück für Platz 4 auf Platz 5
	f.take_deco(1, 1)
	check(f.put_deco(1, 5) and f.pieces[1].state == Freight.PLACED and f.pieces[1].spot == 5 and f.pieces[2].spot == 4, "Plätze getauscht")
	_run(s, 20.0)
	check(f.take_deco(1, 2) and not f.takes(5, 2) and f.put_deco(1, 4), "zweites Stück steht")
	check(f.take_deco(1, 1) and f.put_deco(1, 6), "umstellen")
	_run(s, 30.0)
	check(f.trains.is_empty(), "Gleis wieder frei")
	# Alle Gleise fertig: vier Züge auf einmal, nie mehr
	for p in plan.parts:
		s.done[p.id] = p.total()
	s._check_stage()
	for k in Freight.SPOTS.size():
		if f.at_spot(k) < 0:
			check(f.order_deco(1, k, Freight.choices(k)[0]), "Platz %d bestellt" % k)
	_run(s, 20.0)
	check(f.trains.size() == 4 and f.trains.values().all(func(v: Dictionary) -> bool: return v.t == Freight.ARRIVE), "vier Züge stehen da")
	for k in 4:
		var q2 := Station.TO.affine_inverse() * Freight.beside(k).origin
		check(is_equal_approx(Station.deck(s, Freight.beside(k).origin), Station.HIGH if absf(q2.z - Freight.TRACKS[k].x) < 2.6 else Station.TOP), "Neben Gleis %d ist Bahnsteig" % (k + 1))
	for i in 40:
		_run(s, 18.0)
		for id: int in f.pieces:
			if f.take_deco(1, id) and not f.put_deco(1, f.pieces[id].spot):
				check(false, "Stück %d passt nicht an seinen Platz" % id)
	check(f.pieces.size() == Freight.SPOTS.size() and f.pieces.values().all(func(v: Dictionary) -> bool: return v.state == Freight.PLACED), "Alles steht")

	# Kaputte Spielstände
	for bad: Variant in [null, 5, [], [1, 2], [[["a", {}, 1, 1, 1, 1, 1, 1, 1], [1, 99, 0, 0, 0, 0, 0, 0, 0], [1, 1, 1, 5, 0, NAN, 0, 0, 0], [3, 0, 1, 4, 0, 1e9, 0, 0, 0]], [["x", [], 1], [9, 1, 1], [0, 77, 3.0]]]]:
		f.unpack(bad, false)
	check(f.pieces.size() == 1 and f.pieces[3].state == Freight.WAITING and f.t_leaving(0), "Kaputtes fliegt hinaus")
	_run(s, 40.0)
	check(f.pieces[3].state == Freight.RIDING, "und es geht weiter")

	# Gast bittet den Host
	var g := Site.new(plan)
	g.from_dict(s.to_dict())
	g.remote = func(what: StringName, a: Array) -> void: s.request(2, what, a)
	g.field.freight.take_deco(2, 3)
	check(f.carried(2) == 3, "Bitte eines Gasts")
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(int(failed > 0))


## Kein Platzhalter steckt in einem Bauteil oder im Weg durch ein Tor.
func _room(plan: Plan) -> void:
	for k in Freight.SPOTS.size():
		var at := Freight.spot_at(plan, k)
		for i: int in Freight.choices(k):
			var size: Vector3 = Decor.LIST[i].size
			var box := at * AABB(Vector3(-size.x * 0.5, 0.06, -size.z * 0.5), Vector3(size.x, size.y - 0.06, size.z))
			for p in plan.parts:
				if p.stage >= 2 and (p.xform * AABB(-p.size * 0.5, p.size)).intersects(box.grow(-0.02)):
					check(false, "%s auf Platz %d steckt in %s %d" % [Decor.LIST[i].name, k, p.label, p.id])
