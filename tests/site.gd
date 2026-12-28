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
	var by := [0.0, 0.0, 0.0]
	for p in plan.parts:
		for s in p.steps:
			by[s.act] += s.pts
			if s.act == Plan.SCREW:
				check(not p.screws.is_empty(), "%s %d hat Schraubarbeit ohne Schrauben" % [p.label, p.id])
			if s.act == Plan.SAW:
				check(not p.cut.is_empty(), "%s %d hat Sägearbeit ohne Linie" % [p.label, p.id])
		for n in p.need:
			check(n < p.id and plan.parts[n].stage <= p.stage, "%s %d braucht ein späteres Teil" % [p.label, p.id])
	print("%d Teile, %.0f Punkte, Hammer/Säge/Schrauben %s" % [plan.parts.size(), plan.total_points(), by])

	check(site.work(1, 0, Plan.HAMMER, 1.0) == 0.0, "ohne Material darf nichts gehen")
	check(site.take(1, 0, 99) == 30, "Tasche fasst 30")
	check(site.take(1, 1) == 0, "volle Tasche nimmt nichts mehr")
	check(site.work(1, 0, Plan.SAW, 1.0) == 0.0, "falsches Werkzeug")
	check(is_equal_approx(site.work(1, 0, Plan.HAMMER, 1.0), 1.0), "1 Punkt pro Sekunde")
	check(site.players[1].bag[0] == 29, "ein Stück verbraucht")
	check(is_equal_approx(site.money, 1.0), "1 Euro pro Punkt")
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

	# Ein grober Durchlauf: schätzt die Spielzeit und beweist, dass das Haus fertig wird
	for perfect: float in [0.0, 0.6]:
		_playthrough(plan, perfect)
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(1 if failed else 0)


func _playthrough(plan: Plan, quality: float) -> void:
	var s := Site.new(plan)
	s.join(1)
	var t := 0.0
	var working := 0.0
	var trips := 0
	var wish := ["m0", "h2", "s2", "d2", "v0", "t0", "e1", "m1"]
	while not s.finished() and t < 20000.0:
		var target := -1
		for p in plan.parts:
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
				wish.pop_front()
				t += 2.0
			continue
		t += 1.2       # zum nächsten Teil gehen und zielen
		while s.is_open(target) and s.supplied(1, s.act(target)):
			if s.work(1, target, s.act(target), 0.25, quality) <= 0.0:
				break
			t += 0.25
			working += 0.25
	check(s.finished(), "Haus wird fertig")
	print("Timing %.0f %%: %.1f min gesamt, %.1f min Arbeit, %d Wege zum Lager, %.0f Euro übrig" % [quality * 100, t / 60, working / 60, trips, s.money])
