extends SceneTree
## Prüft den Bahnhof ohne Bild: Bauplan, Spielstand, Robos, Draisine und Baustellenwechsel.
## godot --headless --path . -s tests/station.gd

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FEHLER: ", what)


## Teile lassen sich einzeln und gleichzeitig starten: -s tests/station.gd -- build|track|low|rooms|wood|crew|gates|guests
func _init() -> void:
	var parts := {"build": _whole, "track": _track_first, "low": _low, "rooms": _rooms, "wood": _wood_is_sawn, "crew": _crew, "gates": _gates, "guests": _guests}
	var wanted := OS.get_cmdline_user_args()
	for name: String in parts:
		if wanted.is_empty() or name in wanted:
			parts[name].call()
			print(name, " fertig nach ", Time.get_ticks_msec(), " ms")
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(int(failed > 0))


## Den ganzen Bahnhof einmal bauen, dazu Spielstände
func _whole() -> void:
	var plan := Plan.new(Plan.STATION)
	var by := {}
	var points := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var count := [0, 0, 0, 0, 0, 0, 0]
	var acts := [{}, {}, {}, {}, {}, {}, {}]
	for p in plan.parts:
		by[p.material] = by.get(p.material, 0) + 1
		points[p.stage] += p.total()
		count[p.stage] += 1
		for q in p.steps:
			acts[p.stage][q.act] = acts[p.stage].get(q.act, 0.0) + q.pts
		check(p.stage == Interior.STAGE or p.label in ["Edge stone", "Ballast bed", "Step", "Floor slab", "Threshold", "Forecourt slab", "Lamp post"] or not p.need.is_empty() or p.label in ["Wall stone", "Window sill"] and p.xform.origin.y < 0.5 or not p.need.is_empty(), "%s %d liegt auf nichts" % [p.label, p.id])
		for n in p.need:
			check((n < p.id or p.label in ["Purlin", "Rafter", "Portal beam"]) and plan.parts[n].stage <= p.stage, "%s %d braucht ein späteres Teil" % [p.label, p.id])
		for i in p.steps.size():
			check(p.steps[i].act != Plan.SCREW or not p.screws.is_empty(), "%s ohne Schrauben" % p.label)
			check(p.steps[i].act != Plan.WELD or not p.seams.is_empty(), "%s ohne Naht" % p.label)
			check(p.steps[i].act != Plan.SAW or not p.cut_of(i).is_empty(), "%s ohne Sägelinie" % p.label)
	print("%s Teile, Punkte %s, %s" % [count, points, by])
	print("Hammer, Säge, Schrauben je Abschnitt: ", acts)
	check(by[&"steel"] < 0.2 * plan.parts.size(), "Stahl nur vereinzelt")

	var s := Site.new(plan)
	s.join(1)
	check(is_equal_approx(s.pay(1, 0), Station.WAGES[1]) and is_equal_approx(s.pay(1, 240), Station.WAGES[0]), "eigener Lohn")
	var f := s.field
	check(is_zero_approx(Station.deck(s, Station.TO * Vector3(20, 0, 3))), "noch kein Boden")
	var rolled := -1
	var gone := -1
	var again := []
	var seen := 0
	var lifted := false
	for m in 3:
		s.players[1].bag[m] = 1
	while not s.finished():
		var id := -1
		for p in plan.parts:
			if s.is_open(p.id):
				id = p.id
				break
		check(id >= 0, "Es geht nicht weiter")
		if id < 0:
			break
		var p := plan.parts[id]
		if p.high == 2 and p.stage == Station.STEEL:
			check(s.scaffold(), "Zum Stahldach steht das Gerüst")
			check(p.steps[0].act == Plan.PLACE and s.haul(1, id) > 0.0 and Vector2(p.xform.origin.x - Field.CRANE.x, p.xform.origin.z - Field.CRANE.z).length() < f.crane_far(), "%s %d: Lohn für den Weg, Kran reicht hin" % [p.label, id])
		if p.stage == 2 and not lifted:
			lifted = true
			check(s.scaffold() and not f.call_lift(1, 1), "Aufzug erst nach dem Kauf")
			s.shared["ma"] = true
			check(f.call_lift(1, 1) and int(f.lifts[1]) == 1 and f.call_lift(1, 1) and int(f.lifts[1]) == 0 and f.call_lift(1, 4) and int(f.lifts[1]) == 3 and f.call_lift(1, 4) and int(f.lifts[1]) == 0, "Aufzug hält auf allen Ebenen")
		var to := f.spot(p)
		var path := f.route(World.DEPOT, to)
		check(path[-1].is_equal_approx(to) and path[0] == World.DEPOT, "%s %d: Weg endet falsch" % [p.label, id])
		if p.high == 0:
			check(to.distance_to(p.xform.origin) < (3.4 if p.shape == &"pane" else 2.4) and to.y < 0.6, "%s %d: Robo steht %.1f m weg, Höhe %.2f" % [p.label, id, to.distance_to(p.xform.origin), to.y])
			for i in range(1, path.size()):
				check(absf(path[i].y - path[i - 1].y) < 0.56, "%s %d: Stufe von %.2f m" % [p.label, id, absf(path[i].y - path[i - 1].y)])
				check(not Field.leaps(path[i - 1], path[i]), "%s %d: Der Robo springt, wo er steigen kann" % [p.label, id])
		seen += 1
		while not s.is_done(id):
			s.push(1, id, 2.0)
		f._roll_out()
		if f.has_car() and rolled < 0:
			rolled = id
		if rolled >= 0 and gone < 0 and not f.has_car():
			gone = id
		if gone >= 0 and f.has_car():
			again = [again[0] if again else id, id]
			check(f.car_track() == 3 and Station.track_done(s, 3) and not f.freight.usable(3), "Draisine steht auf Gleis 4")
	print("%d Teile gebaut, Draisine nach Teil %d (%s), Kasse %.0f" % [seen, rolled, plan.parts[rolled].label, s.money])
	check(plan.parts[rolled].label == "Track section" and s.stage_progress(0).x == 112 and gone >= 0 and plan.parts[gone].area <= 2 and not f.has_car(), "Draisine kommt mit dem letzten Gleisstück und geht mit Bahnsteig 1 (Teil %d)" % gone)
	check(again.size() == 2 and plan.parts[again[0]].stage == 3 and plan.parts[again[1]].stage == 4 and range(4).all(func(k: int) -> bool: return f.freight.usable(k)), "Für Bahnsteig 3 kommt sie wieder, danach sind vier Gleise frei")
	for q: Array in [[12, 0.20], [22, 0.20], [26, 0.20], [28.2, Station.HIGH], [31, Station.TOP]]:
		check(is_equal_approx(Station.deck(s, Station.TO * Vector3(20, 0, q[0])), q[1]), "Höhe bei %s" % q[0])
	check(is_equal_approx(Station.deck(s, Station.TO * Vector3(20, 0, 3)), Station.TOP) and is_equal_approx(Station.deck(s, Station.TO * Vector3(20, 0, 19.8)), Station.HIGH) and is_equal_approx(Station.deck(s, Station.TO * Vector3(20, 0, 8)), 0.20), "Höhen stimmen")

	# Bis zur letzten Deko, auch ganz ohne Muttern
	var purse := s.money
	s.money = 0.0
	for k in Freight.SPOTS.size():
		check(f.freight.order_deco(1, k, Freight.choices(k)[-1]), "Deko %d bestellt" % k)
	var minutes := 0.0
	while minutes < 20.0 and not f.freight.pieces.values().all(func(q: Dictionary) -> bool: return q.state == Freight.PLACED):
		f.freight.tick(0.5)
		minutes += 0.5 / 60.0
		for k: int in f.freight.pieces:
			if f.freight.take_deco(1, k):
				check(f.freight.put_deco(1, f.freight.pieces[k].spot), "Deko %d steht" % k)
	check(f.freight.pieces.size() == 14 and minutes < 20.0, "Alle Deko steht nach %.1f min Fahrzeit" % minutes)
	print("Alle Deko geliefert nach %.1f min" % minutes)
	f.freight.pieces.clear()
	f.freight.trains.clear()
	s.money = purse
	s.players[1].bag = [5, 5, 5]
	var copy := Site.new(Plan.new(Plan.STATION))
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.finished() and not copy.field.has_car(), "Spielstand lädt")
	check(_same(JSON.parse_string(JSON.stringify(copy.to_dict())), JSON.parse_string(JSON.stringify(s.to_dict()))), "Spielstand bleibt gleich")
	# In Ständen bis Version 7 stehen die damaligen Punkte
	var then: Array = plan.parts.map(func(p: Plan.Part) -> float: return p.last if p.last > 0.0 else p.total())
	# Spielstand von vor dem Empfangsgebäude: 580 Teile, manche mit anderen Arbeitsgängen
	var old: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	old.plan = 4
	old.done = then.slice(0, 580)
	for i in 580:
		if plan.parts[i].prior > 0.0:
			old.done[i] = plan.parts[i].prior
	var later := Site.new(Plan.new(Plan.STATION))
	check(later.from_dict(old) and later.stage == 2 and later.stage_progress(1).x == later.stage_progress(1).y and not later.finished(), "Spielstand mit fertigen Bahnsteigen lädt und geht beim Empfangsgebäude weiter")
	# Version 5: Steine über den Fenstern und Giebel waren ohne Schräge fertig
	old = JSON.parse_string(JSON.stringify(s.to_dict()))
	old.plan = 5
	old.done = then.slice(0, 1392)
	for p in plan.parts:
		if p.held > 0.0:
			old.done[p.id] = p.held
	later = Site.new(Plan.new(Plan.STATION))
	check(later.from_dict(old) and later.stage == 3 and later.stage_progress(Interior.STAGE).x == 0, "Fertiger Bahnhof aus Version 5 geht mit Gleis 2 weiter")
	# Version 7: fertiges Empfangsgebäude mit offenem Tor. Pfeiler und Oberlichter kamen dazu und sind gleich fertig.
	old = JSON.parse_string(JSON.stringify(s.to_dict()))
	old.plan = 7
	old.done = then.slice(0, 1622)
	for p in plan.parts:
		if p.stage == Interior.STAGE and p.id < 1622:
			old.done[p.id] = 0.0
	later = Site.new(Plan.new(Plan.STATION))
	check(later.from_dict(old) and later.stage == 3 and later.is_done(plan.first("Lamp post", 1)) and later.is_done(plan.first("Fanlight pane", 2)), "Fertiges Gebäude aus Version 7 geht mit Gleis 2 weiter")
	# Version 9: Innenausbau angefangen, halb oder ganz fertig. Er bleibt, dazwischen kommen die neuen Gleise.
	var known := plan.parts.filter(func(p: Plan.Part) -> bool: return p.since <= 9).size()
	for share: int in [0, 1, 115, 230]:
		old = JSON.parse_string(JSON.stringify(s.to_dict()))
		old.plan = 9
		old.done = old.done.slice(0, known)
		var left := share
		for p in plan.parts:
			if p.id < known and p.past > 0.0:
				old.done[p.id] = p.past
			if p.stage == Interior.STAGE:
				old.done[p.id] = p.total() if left > 0 else 0.0
				left -= 1
		old.field = [[], [], [false, 0], [], [0, 0], [[[1, 6, Freight.PLACED, 4, 0, 0, 0, 0, 0], [2, 7, Freight.RIDING, 5, 0, 0, 0, 0, 0]], [[0, 2, Freight.ARRIVE]]]]
		later = Site.new(Plan.new(Plan.STATION))
		later.join(1)
		check(later.from_dict(JSON.parse_string(JSON.stringify(old))) and later.stage == 3 and later.stage_progress(Interior.STAGE).x == share and later.stage_progress(3).x == 0, "Version 9 mit %d Teilen innen lädt" % share)
		check(later.field.freight.open() and later.field.freight.pieces.size() == 2 and later.field.freight.usable(0) and not later.field.freight.usable(1), "Deko und Zug bleiben")
		var guard := 0
		while not later.finished() and guard < 5000:
			guard += 1
			for p in plan.parts:
				if later.is_open(p.id):
					while not later.is_done(p.id):
						later.push(1, p.id, 5.0)
			later.field._roll_out()
		check(later.finished() and range(4).all(func(k: int) -> bool: return later.field.freight.usable(k)), "und lässt sich zu Ende bauen, danach vier Gleise frei")
	# Version 10: alles fertig, die Laterne geschraubt, eine zweite halb. Danach fehlt nur das Stahldach, das Gerüst steht wieder.
	known = plan.parts.filter(func(p: Plan.Part) -> bool: return p.since <= 10).size()
	check(known == 2226, "Alle früheren Teile behalten ihre Nummer")
	old = JSON.parse_string(JSON.stringify(s.to_dict()))
	old.plan = 10
	old.done = plan.parts.slice(0, known).map(func(p: Plan.Part) -> float: return p.past if p.past > 0.0 else p.total())
	later = Site.new(Plan.new(Plan.STATION))
	check(later.from_dict(JSON.parse_string(JSON.stringify(old))) and later.stage == Station.STEEL and later.stage_progress(Station.STEEL).x == 0 and later.scaffold() and later.field.freight.open(), "Fertiger Bahnhof aus Version 10 bekommt das Stahldach")
	check(range(4).all(func(k: int) -> bool: return later.field.freight.usable(k)), "Züge fahren weiter")
	var lamp := plan.first("Lantern", 1)
	old.done[lamp] = plan.parts[lamp].past * 0.5
	old.turns = {str(lamp): [1, 1, 1, 1, 0, 0, 0, 0]}
	later = Site.new(Plan.new(Plan.STATION))
	later.join(1)
	check(later.from_dict(JSON.parse_string(JSON.stringify(old))) and later.stage == 1 and later.is_open(lamp) and absf(later.done[lamp] - plan.parts[lamp].total() * 0.5) < 0.01 and Array(later.turns(lamp)) == [1.0, 1.0, 0.0, 0.0], "Halb geschraubte Laterne ist halb geschweißt")
	later.push(1, lamp, 9.0)
	later.push(1, lamp, 9.0)
	later.push(1, lamp, 9.0)
	check(later.stage == Station.STEEL and later.scaffold(), "und lässt sich fertig schweißen")
	var slants := plan.parts.filter(func(p: Plan.Part) -> bool: return p.kin() == &"stone" and not p.cuts.is_empty())
	check(slants.size() == 32 and slants.all(func(p: Plan.Part) -> bool: return p.cuts[0].has("waste")), "Stein wird nur schräg gesägt: %d" % slants.size())
	var house := Site.new(Plan.new())
	check(not house.from_dict(s.to_dict()) and not s.from_dict(house.to_dict()), "Bahnhof und Haus lassen sich nicht verwechseln")
	house.replan(Plan.new(Plan.STATION))
	check(house.from_dict(copy.to_dict()), "Nach dem Wechsel lädt der Bahnhof")
	check(is_equal_approx(Site.new(Plan.new()).done.size(), 249), "Haus unverändert")


## Gleich bis auf die letzten Stellen der Zahlen
func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k: Variant) -> bool: return b.has(k) and _same(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _same(a[i], b[i]))
	return absf(a - b) < 1e-6 if a is float and b is float else a == b


## Erst das Gleis: Die Draisine kommt, wenn es ganz liegt, und geht, wenn Bahnsteig 1 fertig ist.
func _track_first() -> void:
	var plan := Plan.new(Plan.STATION)
	check(plan.parts[Station.SECOND].label == "Edge stone" and plan.parts[Station.SECOND - 1].label == "Track section", "Nummer von Bahnsteig 2")
	var s := Site.new(plan)
	s.join(1)
	var rails := plan.parts.filter(func(p: Plan.Part) -> bool: return p.stage == 0 and p.shape == &"rails")
	for p: Plan.Part in [rails[0], rails[-1]]:
		for q in p.need:
			s.done[q] = plan.parts[q].total()
		var got := [0.0]
		var hear := func(kind: String, amount: float) -> void: got[0] += amount if kind == "steel" else 0.0
		s.paid.connect(hear)
		var had := s.money
		check(s.pane_take(1, Site.BEAM) and s.pane_set(1, p.id), "Gleisstück eingesetzt")
		s.paid.disconnect(hear)
		print("Gleisstück bei %.0f m bringt %.2f, davon für den Weg %.2f" % [p.xform.origin.x, s.money - had, got[0]])
		check(got[0] > 0.0 and is_equal_approx(got[0], s.haul(1, p.id)) and absf(s.money - had - got[0] - s.pay(1, p.id)) < 0.001, "Der Weg mit dem Stahl wird bezahlt")
	check(s.haul(1, rails[-1].id) > s.haul(1, rails[0].id) * 2.0, "Weiter weg bringt mehr")
	s.done.fill(0.0)
	s.turned.clear()
	var f := s.field
	check(not s.is_open(0) and s.is_open(plan.first("Ballast bed", 0)), "Zuerst das Gleis")
	var last := Station.SECOND - 1
	for p in plan.parts:
		if p.stage == 0 and p.id < last:
			s.done[p.id] = p.total()
	f._roll_out()
	check(not f.has_car(), "Ein Stück fehlt noch: keine Draisine")
	s.done[last] = plan.parts[last].total()
	s._check_stage()
	f._roll_out()
	check(f.has_car() and s.stage == 1, "Gleis fertig: Draisine da")
	var car: int = f.things.keys()[0]
	s.players[1].bag = [5, 5, 5]
	check(f.fill(1, car, 1, 3) == 3 and f.unload(1, car, 1, 1) == 1 and f.load_of(car) == 2, "Kiste auf der Draisine")
	check(not f.grab(1, car) and f.call_lift(1, 0) and f.lifts[0] and not f.call_lift(1, 1), "Hebel")
	var copy := Site.new(Plan.new(Plan.STATION))
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.field.has_car() and copy.field.lifts[0], "Draisine bleibt im Spielstand")
	for p in plan.parts:             # Bahnsteig 1 bis auf eine Bank, Bahnsteig 2 noch gar nicht
		if p.stage == 1 and p.area <= 2 and p.id != 239:
			s.done[p.id] = p.total()
	f._roll_out()
	check(f.has_car(), "Bahnsteig 1 fast fertig: Draisine noch da")
	s.done[239] = plan.parts[239].total()
	var on := [true]
	f.riding = func() -> bool: return on[0]
	f._roll_out()
	check(f.has_car(), "Sie wartet, bis niemand mehr darauf steht")
	on[0] = false
	f._roll_out()
	check(not f.has_car() and f.things.size() == 1 and f.things[car].kind == Field.CRATE and f.load_of(car) == 2 and not f.lifts[0], "Danach ist das Gleis frei, die Ladung steht in einer Kiste")
	# Version 7: Draisine nach fünf Stücken, das Gleis noch halb, manches anders lang
	var before := s.to_dict()
	before.plan = 7
	before.done = before.done.slice(0, 1622)
	for i in 1622:
		before.done[i] = 0.0 if i > 340 or i < 240 else (plan.parts[i].last if plan.parts[i].last > 0.0 else plan.parts[i].total())
	before.done[0] = plan.parts[0].last * 0.5
	before.field = [[[7, Field.CAR, 0, 0.0, 0.0, 0.0, 0.0, 4, 0, 0, true]], [], [true, 0]]
	var half := Site.new(Plan.new(Plan.STATION))
	check(half.from_dict(JSON.parse_string(JSON.stringify(before))) and half.stage == 0 and range(240, 341).all(func(i: int) -> bool: return half.is_done(i)) and absf(half.done[0] - plan.parts[0].total() * 0.5) < 0.01, "Halbes Gleis aus Version 7 lädt")
	half.field._roll_out()
	check(not half.field.has_car() and half.field.load_of(7) == 4, "Ihre Ladung bleibt erhalten")
	# Spielstand aus der alten Reihenfolge: Bahnsteig 1 fertig, vom Gleis nur der Anfang
	var old := s.to_dict()
	old.plan = 5
	old.done = old.done.slice(0, 1392)
	for i in Station.SECOND:
		old.done[i] = plan.parts[i].total() * (3.0 if i >= 240 else 1.0) if i < 270 else 0.0
	old.field = []
	var t := Site.new(Plan.new(Plan.STATION))
	check(t.from_dict(JSON.parse_string(JSON.stringify(old))) and t.stage == 0 and t.is_done(0) and t.is_done(239) and t.is_done(269) and not t.field.has_car(), "Alter Spielstand: Bahnsteig 1 bleibt, das Gleis fehlt noch")
	for i in range(240, Station.SECOND):
		while not t.is_done(i):
			t.push(1, i, 2.0)
	check(t.stage == 1 and t.stage_progress(1).x == 240 and t.is_open(Station.SECOND), "danach geht es mit Bahnsteig 2 weiter")


## Holz entsteht überall durch Sägen, Schrauben befestigt es nur
## Im fertigen Innenausbau führt kein Weg der Robos durch Wände oder Möbel.
func _rooms() -> void:
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	for p in s.plan.parts:
		s.done[p.id] = p.total()
	s._check_stage()
	var inv := Station.TO.affine_inverse()
	var solid := s.plan.parts.filter(func(p: Plan.Part) -> bool: return p.stage == Interior.STAGE and p.solid).map(func(p: Plan.Part) -> AABB: return (inv * p.xform) * AABB(p.size * -0.5, p.size)).filter(func(b: AABB) -> bool: return b.position.y < 1.5)
	var spots := [Station.TO * Vector3(1.5, 0, 17)]
	for p in s.plan.parts:
		if p.stage == Interior.STAGE and s.field.height(p, p.steps[0].act) == 0 and p.label != "Partition stone":
			spots.append(Station.spot(s, p, 0))
	var bad := 0
	var n := 0
	for i in spots.size():
		for far: int in [1, 23, 71]:
			var way := s.field.route(spots[i], spots[(i + far) % spots.size()])
			n += 1
			var whole := Field.length(way, false)
			var at := 0.4
			while at < whole - 0.4:
				var q: Vector3 = inv * Field.along(way, at, false)[0]
				if solid.any(func(b: AABB) -> bool: return b.grow(0.05).has_point(Vector3(q.x, clampf(1.0, b.position.y, b.end.y), q.z))):
					bad += 1
					break
				at += 0.1
	check(bad == 0, "%d von %d Wegen der Robos gehen durch Möbel" % [bad, n])


func _wood_is_sawn() -> void:
	for kind: StringName in [Plan.HOUSE, Plan.STATION, Plan.BIRDHOUSE, Plan.TEST]:
		var plan := Plan.new(kind)
		for p in plan.parts:
			if p.kin() == &"oak":
				check(p.steps[0].act == Plan.SAW and not p.cut_of(0).is_empty(), "%s %d entsteht nicht durch Sägen" % [p.label, p.id])
			if p.shape in [&"glass", &"pane"]:           # Schrauben neben dem sichtbaren Glas, im Holz
				var pane := Shapes.body(p).get_aabb().grow(0.006)
				check(p.screws.all(func(x: Transform3D) -> bool: return absf(x.origin.x) > pane.end.x and x.origin.z > 0.03), "%s %d: Schraube im Glas" % [p.label, p.id])
	# Dachstuhl: Jedes Sparrenpaar sitzt über einem Balken, die beiden äußeren auf den Giebeln
	var roof := Plan.new(Plan.STATION)
	var at := func(label: String) -> Array: return roof.parts.filter(func(p: Plan.Part) -> bool: return p.label == label).map(func(p: Plan.Part) -> float: return snappedf(p.xform.origin.z, 0.01))
	var beams: Array = at.call("Ceiling beam")
	var rafters: Array = at.call("Rafter")
	check(beams.size() == 15 and rafters.size() == 34 and beams.all(func(z: float) -> bool: return rafters.count(z) == 2) and rafters.filter(func(z: float) -> bool: return z not in beams).size() == 4, "Sparren und Balken im selben Raster")
	# Spielstand mit halbem Dach: Sparren und Schiefer einer Seite liegen schon, Giebel, Pfetten und Balken der anderen fehlen
	var half := Site.new(Plan.new(Plan.STATION))
	half.join(1)
	var second: int = half.plan.parts.filter(func(p: Plan.Part) -> bool: return p.label in ["Roof boarding", "Eaves board"])[75].id
	for p in half.plan.parts:
		if p.id <= second and p.label != "Gable":
			half.done[p.id] = p.total()
	half._check_stage()
	var going := true
	while going:
		going = false
		for p in half.plan.parts:
			while half.is_open(p.id):
				half.push(1, p.id, 2.0)
				going = true
	check(half.finished(), "Halbes Dach aus einem alten Spielstand lässt sich fertig bauen")
	# Was auf einem schräg gesägten Stein liegt, kommt erst, wenn der Stein fertig ist
	for kind: StringName in [Plan.HOUSE, Plan.STATION]:
		var plan := Plan.new(kind)
		var pairs := 0
		for low in plan.parts:
			if low.kin() != &"stone" or low.cuts.is_empty():
				continue
			var box := (low.xform * Shapes.body(low, true).get_aabb())
			box.size.y += 0.03
			for p in plan.parts:
				if p.kin() == &"oak" and p.stage == low.stage and p.xform.origin.y > box.position.y and box.intersects(p.xform * AABB(-p.size * 0.5, p.size)):
					pairs += 1
					var over := _relies(plan, p.id, low.id)
					check(over or _relies(plan, low.id, p.id), "%s %d wartet nicht auf %s %d" % [p.label, p.id, low.label, low.id])
		print("%s: %d Holzteile an schräg gesägtem Stein" % [kind, pairs])
	# Der Torbalken wurde früher nur geschraubt, 60 Punkte. Halb fertig bleibt er halb fertig.
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	var beam := s.plan.first("Portal beam", 2)
	for p in s.plan.parts:
		if p.id < beam or p.stage == 1 or p.id in s.plan.parts[beam].need:
			s.done[p.id] = p.total()
	s._check_stage()
	for share: float in [0.5, 0.8, 1.0]:
		s.done[beam] = 60.0 * Station.EFFORT.building * share
		var t := Site.new(Plan.new(Plan.STATION))
		check(t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and t.is_done(beam) == (share == 1.0) and absf(t.done[beam] - s.done[beam]) < 0.01, "Torbalken zu %.0f %%" % (share * 100.0))
		t.join(1)
		check(t.act(beam) == {0.5: Plan.SAW, 0.8: Plan.SCREW}.get(share, -1), "Torbalken zu %.0f %%: Arbeitsgang %d" % [share * 100.0, t.act(beam)])
		while not t.is_done(beam):
			t.push(1, beam, 2.0)


## Braucht dieses Teil jenes, auch über andere hinweg?
func _relies(plan: Plan, id: int, on: int) -> bool:
	var seen := {}
	var todo := [id]
	while todo:
		var now: int = todo.pop_back()
		for n in plan.parts[now].need:
			if n == on:
				return true
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return false


## Robos allein müssen bauen können, auch oben am Dach.
## Jeder Robo findet ohne Kletterfüße alles, was er vom Boden aus erreicht, und arbeitet auch wirklich daran.
func _low() -> void:
	for act: int in [Plan.HAMMER, Plan.SAW, Plan.SCREW]:
		var s := Site.new(Plan.new(Plan.STATION))
		s.join(1)
		for u: String in ["r1", "rs", "rd"]:
			s.players[1].up[u] = true
		var f := s.field
		f._enlist()
		var b: Dictionary = {}
		for key: String in f.bots:
			if f.bots[key].act == act:
				b = f.bots[key]
		var hit := {}
		while not s.finished():
			var id := -1
			for p in s.plan.parts:
				if s.is_open(p.id):
					id = p.id
					break
			var p := s.plan.parts[id]
			while not s.is_done(id):
				if s.act(id) == act:
					var low := p.high == 0
					if p.high == 1 and act == Plan.SCREW:
						low = p.screws.all(func(x: Transform3D) -> bool: return (p.xform * x.origin).y < Field.ARM)
					elif p.high == 1 and act == Plan.HAMMER:
						low = p.xform.origin.y - p.size.y * 0.5 < Field.ARM
					if low:
						# Nur dieses Teil anbieten: Alle anderen gelten als gerade in Arbeit.
						s._hands.clear()
						for q in s.plan.parts:
							if q.id != id:
								s._hands[q.id] = {1: s.time}
						b.load = 1.0
						b.state = Field.IDLE
						b.path = PackedVector3Array([World.DEPOT])
						f._choose(b)
						check(b.part == id and b.state == Field.GO, "%s %d: Robo für %d geht nicht hin" % [p.label, id, act])
						check(b.path[-1].y < 0.7, "%s %d: Robo steht nicht am Boden" % [p.label, id])
						hit["%d %s" % [p.stage, p.label]] = hit.get("%d %s" % [p.stage, p.label], 0) + 1
						s._hands.clear()
				var step := s.act(id)
				while not s.is_done(id) and s.act(id) == step:
					s.push(1, id, 2.0)
		print("Robo %d vom Boden aus: %s" % [act, hit])


func _crew() -> void:
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	for u: String in ["r1", "rs", "rd", "rk", "rh", "rc", "rz", "h5", "s5", "d5", "h2", "s2", "d2", "wr"]:
		s.players[1].up[u] = true
	for p in s.plan.parts:           # Gleisstücke setzt nur der Spieler ein, Pfähle auch
		if p.stage == 0 or p.label == "Lamp post":
			s.done[p.id] = p.total()
	s._check_stage()
	for i in 60 * 60 * 4:
		s.tick(0.25)
		if s.stage > 1:
			print("Robos schaffen beide Bahnsteige in %d min" % (i / 240))
			return
	check(false, "Robos bleiben stecken bei %s" % s.stage_progress(1))


## Robos laufen nicht durch geschlossene Tore, sie machen sie auf.
func _gates() -> void:
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	for u: String in ["r1", "rs", "rd", "rk", "rh", "rc", "rz"]:
		s.players[1].up[u] = true
	for p in s.plan.parts:
		if p.stage < Interior.STAGE:
			s.done[p.id] = p.total()
	s._check_stage()
	var passed := 0
	for i in 4 * 60 * 40:
		if i % 40 == 0:
			s.field.doors = [true, true]
		s.tick(0.25)
		for b: Dictionary in s.field.bots.values():
			for nr in 2:
				if b.state in [Field.FETCH, Field.GO] and s.field._place_of(b).distance_to(Station.TO * Vector3([-0.3, -13.7][nr], Station.TOP, 17)) < 0.9:
					passed += 1
					check(not s.field.doors[nr], "Robo läuft durch das geschlossene Tor %d" % nr)
	print("Robos waren %d Mal in einem Tor" % passed)
	check(passed > 0, "Kein Robo kam durch ein Tor")


## Besucher gehen in jedem Bauzustand nur auf festem Boden, nie über ein Gleis, und stecken nirgends im Boden.
func _guests() -> void:
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	for upto in 7:
		for half in 2:
			for p in s.plan.parts:
				if p.stage < upto or half and p.stage == upto and p.id % 3:
					s.done[p.id] = p.total()
			s._check_stage()
			for start: int in [2, 3, 4]:
				var at := start
				var last := -1
				var seen := {}
				for i in 160:
					var to := Station.stroll(s, at, last)
					var a := Station.WALKS[at]
					var b := Station.WALKS[to]
					for k in 40:
						var q := a.lerp(b, k / 39.0)
						check(Station.footing(s, q) != INF and Station.TRACKS.all(func(z: float) -> bool: return q.x < 8.0 or absf(q.y - z) > 1.8), "Besucher bei %s" % q)
					last = at
					at = to
					seen[at] = true
				if not half:
					check(seen.size() > 3, "Abschnitt %d: Besucher ab %d kommen nur zu %s" % [upto, start, seen.keys()])
					print("Abschnitt %d ab %d: %d Orte" % [upto, start, seen.size()])
