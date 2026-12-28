extends SceneTree
## Prüft Bauplan und Spielregeln ohne Bild:
## godot --headless --path . -s tests/site.gd

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FEHLER: ", what)


func _init() -> void:
	var plan := Plan.new()
	var site := Site.new(plan)
	site.join(1)
	var by := [0.0, 0.0, 0.0, 0.0]
	for p in plan.parts:
		for s in p.steps:
			by[s.act] += s.pts
			if s.act == Plan.SCREW:
				check(not p.screws.is_empty(), "%s %d hat Schraubarbeit ohne Schrauben" % [p.label, p.id])
			if s.act == Plan.SAW:
				check(not p.cut_of(p.steps.find(s)).is_empty(), "%s %d hat Sägearbeit ohne Linie" % [p.label, p.id])
		for n in p.need:
			check(n < p.id and plan.parts[n].stage <= p.stage, "%s %d braucht ein späteres Teil" % [p.label, p.id])
	print("%d Teile, %.0f Punkte, Hammer/Säge/Schrauben %s" % [plan.parts.size(), plan.total_points(), by])

	check(site.work(1, 0, Plan.HAMMER, 1.0) == 0.0, "ohne Material darf nichts gehen")
	check(site.take(1, 0, 99) == 30, "Tasche fasst 30")
	check(site.take(1, 1) == 0, "volle Tasche nimmt nichts mehr")
	check(site.work(1, 0, Plan.SAW, 1.0) == 0.0, "falsches Werkzeug")
	check(is_equal_approx(site.work(1, 0, Plan.HAMMER, 1.0), 1.0), "1 Punkt pro Sekunde")
	check(site.players[1].bag[0] == 29, "ein Stück verbraucht")
	check(is_equal_approx(site.money, Site.PAY[0]), "Lohn im ersten Abschnitt")
	check(not site.buy(1, "h2"), "ohne Geld kein Kauf")
	var wall := -1
	for p in plan.parts:
		if p.stage == 1:
			wall = p.id
			break
	check(not site.is_open(wall), "Wände erst nach dem Boden")

	# Spielstand hin und zurück, über JSON wie später online
	var copy := Site.new(plan)
	check(copy.from_dict(JSON.parse_string(JSON.stringify(site.to_dict()))), "Spielstand lädt")
	check(JSON.stringify(copy.to_dict()) == JSON.stringify(site.to_dict()), "Spielstand bleibt gleich")

	_glass(plan)
	_later(plan)
	# Ein grober Durchlauf: schätzt die Spielzeit und beweist, dass das Haus fertig wird
	for perfect: float in [0.0, 0.6]:
		_playthrough(plan, perfect)
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(1 if failed else 0)


## Die späteren Upgrades
func _later(plan: Plan) -> void:
	var s := Site.new(plan)
	s.join(1)
	s.crew = [1]
	plan.pay = 0.15
	check(is_equal_approx(s.pay(1, 0), Site.PAY[0] * 0.15), "Lohn je Projekt einstellbar")
	plan.pay = 1.0
	var calm := s.rate(1, 0)
	s._own(1, "tk")
	check(s.coffee(1) and s.rate(1, 0) > calm, "Kaffee macht schneller")
	for i in 400:
		s.tick(1.0)
	check(is_equal_approx(s.rate(1, 0), calm), "Kaffee lässt nach")
	s.money = 9000.0
	s._own(1, "e5")
	check(s.buy(1, "eg") and s.buy(1, "eg") and s.players[1].gold == 2 and s.price(1, "eg") > 0.0, "Mehrfach kaufbar")
	for id in ["vk", "vs", "r1", "rs", "rd", "rk", "rh", "rc"]:
		s._own(1, id)
	s.tick(0.1)
	check(s.field.place(1, Field.CRATE, Transform3D(Basis(), Vector3(2, 0, 6))), "Kiste steht")
	var crate: int = s.field.things.keys()[-1]
	s.take(1, 1, 10)
	check(s.field.fill(1, crate, 1, 99) == 10 and s.field.unload(1, crate, 1, 4) == 4, "Kiste füllen und leeren")
	check(not s.field.place(1, Field.CRATE, Transform3D(Basis(), Vector3(4, 0, 6))) and s.field.count(Field.CRATE) == 1, "Volle Kiste wandert nicht")
	s.request(1, &"take", [0, -5])
	s.request(1, &"grab", [999])
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var copy := Site.new(plan)
	check(copy.from_dict(data) and copy.field.load_of(crate) == 6 and copy.players[1].gold == 2 and copy.field.count(Field.BARROW) == 1, "Geräte bleiben gespeichert")
	for key in ["field", "wage"]:
		data.erase(key)
	data.players["1"].erase("gold")
	check(Site.new(plan).from_dict(data), "Spielstand von früher lädt")
	var mins := 0
	while s.stage < 2 and mins < 240:
		for i in 240:
			s.tick(0.25)
		for p in plan.parts:            # Glas setzt nur ein Mensch ein
			if s.is_open(p.id) and s.act(p.id) == Plan.PLACE:
				s.push(1, p.id)
		mins += 1
	check(s.stage >= 2, "Drei Robos allein bauen Boden und Wände")
	print("   Robos brauchen dafür %d min" % mins)


func _glass(plan: Plan) -> void:
	var s := Site.new(plan)
	s.join(1)
	s.join(2)
	var broken := []
	s.pane_broken.connect(func(id: int, _at: Transform3D) -> void: broken.append(id))
	check(s.pane_take(1) and not s.pane_take(1), "nur eine Scheibe auf einmal")
	check(s.take(1, 0) == 0, "mit Glas in den Händen kein Material")
	check(s.pane_drop(1, Transform3D(Basis(), Vector3(1, 0, 2))) and s.carrying(1) < 0, "abstellen")
	check(s.pane_lift(2, 1) and not s.pane_lift(1, 1), "ein anderer hebt sie auf")
	check(s.pane_break(2, Transform3D()) and broken == [1] and s.panes.is_empty(), "zerbrechen")
	for i in 25:
		s.pane_take(1)
		s.pane_drop(1, Transform3D(Basis(Vector3.UP, 0.5), Vector3(i, 0, 0)))
	check(s.panes.size() == Site.MAX_PANES and s.carrying(1) < 0, "höchstens 20 Scheiben")
	s.pane_lift(2, 5)
	var copy := Site.new(plan)
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.panes.size() == 20 and copy.carrying(2) == 5, "Scheiben im Spielstand")
	copy.forget_carried()
	check(copy.panes.size() == 19, "getragene Scheibe wird beim Laden neu geholt")
	var glass := plan.parts.filter(func(p: Plan.Part) -> bool: return p.shape == &"glass")[0] as Plan.Part
	check(not s.pane_set(2, glass.id), "ohne Rahmen kein Einsetzen")
	while not s.is_open(glass.id):
		for p in plan.parts:
			if s.is_open(p.id) and p.shape != &"glass":
				s.push(1, p.id)
	check(s.pane_set(2, glass.id) and s.act(glass.id) == Plan.SCREW, "eingesetzt, jetzt schrauben")
	# Spielstand aus der ersten Fassung: fertiges Glas bleibt fertig
	var old: Dictionary = s.to_dict()
	old.plan = 1
	old.erase("panes")
	old.done[glass.id] = 8.0
	check(copy.from_dict(old) and copy.is_done(glass.id), "alter Spielstand lädt, Glas bleibt fertig")


## Kauft wie ein vernünftiger Spieler der Reihe nach. So sieht man, ob das Geld zu knapp oder zu reichlich ist.
func _playthrough(plan: Plan, quality: float) -> void:
	var s := Site.new(plan)
	s.join(1)
	var t := 0.0
	var working := 0.0
	var trips := 0
	var wish := ["m0", "h2", "t0", "s2", "d2", "e1", "v0", "h3", "e2", "t1", "s3", "d3", "ta", "m1", "v1", "h4", "e3", "t2", "s4", "d4", "v2", "dg", "sl", "vz", "is", "il"]
	var shopped := PackedStringArray()
	var earned := 0.0
	var ends := PackedStringArray()
	var stage := 0
	while not s.finished() and t < 20000.0:
		if s.stage != stage:
			stage = s.stage
			ends.append("%.0f min mit %d Käufen" % [t / 60.0, shopped.size()])
		var target := -1
		for p in plan.parts:
			if s.is_open(p.id) and s.act(p.id) == Plan.PLACE:
				t += 25.0        # Scheibe holen und einsetzen
				s.push(1, p.id)
			if s.is_open(p.id) and s.supplied(1, s.act(p.id)):
				target = p.id
				break
		if target < 0:
			trips += 1
			t += 14.0
			for m in 3:
				s.put_back(1, m, 99)
			for i in s.capacity(1):
				s.take(1, i % 3)
			while not wish.is_empty() and s.buy(1, wish[0]):
				shopped.append("%s %.0f" % [wish.pop_front(), t / 60.0])
				t += 2.0
			continue
		t += 1.2       # zum nächsten Teil gehen und zielen
		while s.is_open(target) and s.supplied(1, s.act(target)):
			if s.work(1, target, s.act(target), 0.1, quality) <= 0.0:
				break
			t += 0.1
			working += 0.1
	check(s.finished(), "Haus wird fertig")
	check(shopped.size() >= 14 and shopped.size() < Upgrades.LIST.size(), "Geld reicht für vieles, aber nicht für alles: %d Käufe" % shopped.size())
	print("Timing %.0f %%: %.1f min gesamt, %.1f min Arbeit, %d Wege zum Lager, %.0f Euro übrig" % [quality * 100, t / 60, working / 60, trips, s.money])
	print("   Abschnitte: ", ", ".join(ends))
	print("   Käufe mit Minute: ", ", ".join(shopped))
