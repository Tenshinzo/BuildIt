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
	var by := [0.0, 0.0, 0.0, 0.0, 0.0]
	for p in plan.parts:
		for s in p.steps:
			by[s.act] += s.pts
			if s.act == Plan.SCREW:
				check(not p.screws.is_empty(), "%s %d hat Schraubarbeit ohne Schrauben" % [p.label, p.id])
			if s.act == Plan.SAW:
				check(not p.cut_of(p.steps.find(s)).is_empty(), "%s %d hat Sägearbeit ohne Linie" % [p.label, p.id])
		for n in p.need:
			check(n < p.id and plan.parts[n].stage <= p.stage, "%s %d braucht ein späteres Teil" % [p.label, p.id])
	print("%d Teile, %.0f Punkte, Hammer/Säge/Schrauben/Einsetzen/Schweißen %s" % [plan.parts.size(), plan.total_points(), by])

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
	_steel(plan)
	_later(plan)
	_heavy(plan)
	_crates(plan)
	_day()
	_texts()
	_shock()
	# Ein grober Durchlauf: schätzt die Spielzeit und beweist, dass das Haus fertig wird
	for perfect: float in [0.0, 0.6]:
		_playthrough(plan, perfect)
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(1 if failed else 0)


## Schwere Teile in zwei Gängen, alte Spielstände und die Stufen der Werkbank
func _heavy(plan: Plan) -> void:
	var stone := -1
	var beam := -1
	for p in plan.parts:
		if stone < 0 and p.material == &"stone" and p.cuts.size() == 1:
			stone = p.id
		if beam < 0 and p.cuts.size() == 2:
			beam = p.id
	check(plan.parts[stone].steps[0].act == Plan.HAMMER and plan.parts[stone].steps[1].act == Plan.SAW, "Eckstein: erst hämmern, dann sägen")
	var q := plan.parts[beam]
	check(q.cut_of(0).dir == -q.cut_of(1).dir and q.cut_of(2).is_empty(), "Balken: ein Schnitt an jedem Ende")
	var s := Site.new(plan)
	s.join(1)
	var d := s.to_dict()
	d.plan = 2
	d.done.resize(plan.parts.filter(func(p: Plan.Part) -> bool: return p.since < 4).size())
	d.done[stone] = plan.parts[stone].was
	d.done[beam] = q.was * 0.5
	check(s.from_dict(JSON.parse_string(JSON.stringify(d))), "Spielstand mit altem Bauplan lädt")
	check(s.is_done(stone) and is_equal_approx(s.done[beam], q.total() * 0.5), "Fertiges bleibt fertig, Angefangenes behält seinen Anteil")
	s.join(2)
	for id: String in ["h2", "h3", "s2", "s3", "d2", "d3", "t0"]:
		s._own(1, id)
	check(Bench.level_for(s, [1]) == 0, "Mit 7 Upgrades noch die erste Werkbank")
	s._own(1, "tk")
	check(Bench.level_for(s, [1]) == 1 and Bench.level_for(s, [1, 2]) == 0, "Eine Stufe je 8 Upgrades im Schnitt")
	check(s.coffee(2), "Kaffee gehört allen")


## Kisten tragen, Drohnen abbestellen, Robos holen aus der näheren Kiste und springen höchstens einmal je Höhenwechsel
func _crates(plan: Plan) -> void:
	var s := Site.new(plan)
	s.join(1)
	s.crew = [1]
	for id: String in ["vk", "vx", "vb", "r1", "rk", "rh"]:
		s._own(1, id)
	var f := s.field
	f.place(1, Field.CRATE, Transform3D(Basis(), Vector3(5.5, 0, 0)))
	var id: int = f.things.keys()[0]
	f.things[id].bag = [40, 0, 0]
	f.set_auto(1, id, false)
	f._refill = 0.0
	f.tick(0.1)
	check(f.drones.is_empty(), "Drohnen lassen die abbestellte Kiste aus")
	f.set_auto(1, id, true)
	f._refill = 0.0
	f.tick(0.1)
	check(f.drones.size() == 1, "Und füllen sie sonst nach")
	check(f.grab(1, id) and f.hauling(1) == id and s.busy(1), "Volle Kiste lässt sich tragen")
	for i in 60:
		f.tick(0.1)
	check(f.load_of(id) == 50, "Die Drohne liefert auch in die getragene Kiste: %d" % f.load_of(id))
	check(f.things[id].bag == [40, 5, 5], "und bringt nur, was fehlt: %s" % [f.things[id].bag])
	for i in 20:
		var empty := [0, 0, 0]
		Field.even_out(empty, 10)
		empty.sort()
		check(empty == [3, 3, 4], "leere Kiste: %s" % [empty]) if i == 0 or empty != [3, 3, 4] else null
	var short := [9, 9, 2]
	Field.even_out(short, 10)
	check(short == [10, 10, 10], "das meiste geht zu dem, was fehlt: %s" % [short])
	f.things[id].bag = [40, 5, 5]
	check(f.let_go(1, Transform3D(Basis(), Vector3(5.5, 0, 1.0))) and f.load_of(id) == 50, "Abgestellt mit Inhalt")
	var again := Site.new(plan)
	f.set_auto(1, id, false)
	check(again.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and not again.field.things[id].auto, "Einstellung wird gespeichert")
	var part := -1
	for p in plan.parts:
		if p.label == "Foundation stone" and p.xform.origin.x > 2.0:
			part = p.id
	var b: Dictionary = f.bots.values()[0]
	b.state = Field.WORK
	b.path = PackedVector3Array([f.spot(plan.parts[part])])
	f._fetch(b, plan.parts[part])
	check(b.from == id, "Robo geht zur näheren Kiste")
	var had: int = f.things[id].bag[0]
	check(f._collect(b) == Field.BOT_LOAD and f.things[id].bag[0] == had - Field.BOT_LOAD, "Und nimmt dort Material heraus")
	f.things[id].bag[0] = 0
	f._fetch(b, plan.parts[part])
	check(b.from == -1, "Leere Kisten lässt er aus")
	for p in plan.parts:
		var path := f.route(World.DEPOT, f.spot(p))
		var air := 0
		for i in range(1, path.size()):
			air += int(Field.leaps(path[i - 1], path[i]))
			var mid := Field.along(PackedVector3Array([path[i - 1], path[i]]), 0.001)[0]
			check(mid.distance_to(path[i - 1]) < 0.1, "Weg ohne Sprungstelle")
		check(air <= (2 if f._inside(p) or p.stage >= 3 else 1), "%s: %d Sprünge auf dem Weg vom Lager" % [p.label, air])


## Die Texte der Werkzeuge nennen das Tempo gegenüber der Stufe davor.
## Stoßwelle und Kettenimpuls erreichen auch große Platten, deren Mitten weiter als 1,5 m auseinander liegen.
func _shock() -> void:
	for q: Array in [[Plan.STATION, "Floor slab"], [Plan.HOUSE, "Slate tiles"], [Plan.HOUSE, "Ridge cap"]]:
		var s := Site.new(Plan.new(q[0]))
		s.join(1)
		s.players[1].bag[Plan.HAMMER] = 50
		var ids := []
		for p in s.plan.parts:
			if p.label == q[1]:
				ids.append(p.id)
		for p in s.plan.parts:
			if p.stage < s.plan.parts[ids[0]].stage or p.id < ids[0] or not ids.has(p.id):
				if p.stage <= s.plan.parts[ids[0]].stage:
					s.done[p.id] = p.total()
		s._check_stage()
		var id: int = ids.filter(func(i: int) -> bool: return s.is_open(i))[1]
		var sum := func() -> float: return ids.reduce(func(a: float, i: int) -> float: return a + s.done[i], 0.0)
		var alone: float = s.work(1, id, Plan.HAMMER, 0.05)
		check(alone > 0.0 and absf(sum.call() - alone) < 0.001, "%s: ohne Upgrade nur das eine Teil" % q[1])
		s.players[1].up["hw"] = true
		var before: float = sum.call()
		var own: float = s.work(1, id, Plan.HAMMER, 0.05)
		var extra: float = (sum.call() - before - own) / own
		check(extra > 0.19, "%s: Stoßwelle bringt %.0f %% dazu" % [q[1], extra * 100.0])
		s.players[1].up.erase("hw")
		s.players[1].up["hk"] = true
		s.done[id] = s.plan.parts[id].total() - 0.01
		before = sum.call()
		s.work(1, id, Plan.HAMMER, 0.05)
		check(sum.call() - before > 0.1, "%s: Kettenimpuls trifft Nachbarn" % q[1])


func _texts() -> void:
	for act in 3:
		for t in 4:
			var u := Upgrades.find(Site.TOOL_UPGRADE[act][t])
			var more := roundi((Site.RATE[act][t + 1] / Site.RATE[act][t] - 1.0) * 100.0)
			check(u.text.contains(" %d%% faster" % more), "%s: %d %% schneller" % [u.name, more])
	for u in Upgrades.LIST:
		if u.text.contains("points of work") or u.text.contains("€"):
			check(false, "Unklarer Text: %s" % u.text)


## Licht und Uhr laufen ohne Sprung
func _day() -> void:
	var worst := 0.0
	for i in 2000:
		worst = maxf(worst, absf(World.daylight(i / 2000.0) - World.daylight((i + 1) / 2000.0)))
	check(worst < 0.03 and World.daylight(0.5) == 1.0 and World.daylight(0.0) == 0.0, "Tageslicht ändert sich fließend: %.3f" % worst)
	var s := Site.new(Plan.new())
	s.clock = 0.70
	s.skip = Site.SKIP
	for i in 60:
		var was := s.clock
		s.pass_time(0.1)
		check(s.clock - was < 0.003, "Vorspulen läuft als Zeitraffer")
	check(absf(s.clock - 0.70 - Site.SKIP) < 0.02, "Zwei Stunden später: %.3f" % s.clock)
	s.set_time(s.clock + 0.004)
	check(absf(s.skip - 0.004) < 0.0001, "Uhr des Hosts wird sanft übernommen")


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
	check(s.buy(1, "eg") and s.buy(1, "eg") and s.gold == 2 and s.price(1, "eg") > 0.0, "Mehrfach kaufbar")
	for id in ["vk", "r1", "rs", "rd", "rk", "rh", "rc"]:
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
	check(copy.from_dict(data) and copy.field.load_of(crate) == 6 and copy.gold == 2, "Geräte bleiben gespeichert")
	# Spielstand bis 0.3.1 mit Schubkarre: Preis zurück, Inhalt in einer Kiste
	for free: bool in [false, true]:
		var old: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
		old.shared.append("vs")
		if free:
			old.field[0] = []
		old.field[0].append([77, 1, 1, 9.0, 0.0, 9.0, 0.5, 30, 40, 20, true])
		var was: float = old.money
		check(copy.from_dict(old) and copy.money == was + 200.0 and not copy.shared.has("vs"), "Preis der Schubkarre gutgeschrieben")
		check(copy.field.count(Field.CRATE) == 1 and copy.field.things.size() == 1 and copy.field.load_of(copy.field.things.keys()[0]) == (90 if free else 96) and copy.field.hauling(1) < 0, "Ihr Inhalt liegt in der Kiste")
		check(copy.from_dict(JSON.parse_string(JSON.stringify(copy.to_dict()))) and copy.money == was + 200.0, "Aber nur einmal")
	for key in ["field", "wage"]:
		data.erase(key)
	data.erase("gold")
	var two := Site.new(plan)
	two.join(1)
	two.join(2)
	two._own(1, "h2")
	two.money = 50.0
	check(two.price(2, "h2") == 50.0 and two.price(1, "h2") == 60.0 and two.price(2, "s2") == 60.0 and two.price(2, "e1") == 50.0, "Was ein Mitspieler schon hat, kostet ein Viertel weniger")
	two._own(1, "h4")
	two.shared["er"] = true
	check(two.price(2, "h4") == 315.0, "Regular customer kommt noch dazu")
	two.shared.erase("er")
	check(two.buy(2, "h2") and two.money == 0.0 and two.has(2, "h2"), "Der Rabatt gilt auch beim Kaufen")
	# Bis 0.4.0 kaufte jeder seinen Lohn selbst: Es gilt für alle, doppelt Gekauftes kommt zurück
	var alone: Dictionary = JSON.parse_string(JSON.stringify(data))
	alone.shared = []
	alone.money = 100.0
	alone.players = {}
	for who in [["1", ["e1", "e2", "eg", "ik", "wt", "sn"], 1], ["2", ["e1", "er", "eg", "ik", "ea", "il", "sn"], 2]]:
		alone.players[who[0]] = {"up": who[1], "bag": [0, 0, 0], "left": [0, 0, 0], "gold": who[2]}
	check(copy.from_dict(alone) and copy.has(1, "e2") and copy.has(2, "e2") and copy.gold == 3 and copy.has(1, "er") and copy.has(1, "ea") and copy.has(2, "wt"), "Lohn gilt nach dem Laden für alle")
	check(copy.money == 100.0 + 45.0 + 72.0 + 200.0 + 90.0 + 90.0, "Doppelt gekaufter Lohn kommt zurück")
	check(is_equal_approx(copy.pay(1, 0), copy.pay(2, 0)) and is_equal_approx(copy.pay(1, 0), Site.PAY[0] * plan.pay * 1.40), "Alle verdienen gleich viel")
	check(copy.from_dict(JSON.parse_string(JSON.stringify(copy.to_dict()))) and copy.money == 597.0 and copy.gold == 3, "Aber nur einmal zurück")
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
	old.done.resize(plan.parts.filter(func(p: Plan.Part) -> bool: return p.since < 4).size())
	check(copy.from_dict(old) and copy.is_done(glass.id), "alter Spielstand lädt, Glas bleibt fertig")


func _steel(plan: Plan) -> void:
	var s := Site.new(plan)
	s.join(1)
	s.join(2)
	# Ein fertiges Haus aus Version 0.3.1 bekommt den Unterstand als offenen Abschnitt
	var old: Dictionary = s.to_dict()
	var before := plan.parts.filter(func(p: Plan.Part) -> bool: return p.since < 4)
	old.plan = 3
	old.done = before.map(func(p: Plan.Part) -> float: return p.total())
	check(s.from_dict(JSON.parse_string(JSON.stringify(old))) and s.stage == 4 and not s.finished(), "fertiges Haus von früher lädt, der Unterstand ist offen")
	old.done.append(1.0)
	check(not Site.new(plan).from_dict(old), "falsche Länge lädt nicht")
	var post := before.size()
	check(plan.parts[post].label == "Steel post" and s.is_open(post) and s.act(post) == Plan.PLACE, "Stütze ist offen")
	s.pane_take(1)
	check(not s.pane_set(1, post), "Glas passt nicht in Stahl")
	s.pane_drop(1, Transform3D())
	s.pane_take(1, Site.PLATE)
	check(not s.pane_set(1, post), "Platte auch nicht")
	s.pane_drop(1, Transform3D())
	s.pane_take(1, Site.BEAM)
	check(not s.can_hold(1, Site.BEAM), "ein Träger auf einmal")
	s._own(1, "wx")
	check(s.pane_take(1, Site.BEAM) and s.panes[s.carrying(1)].n == 2, "mit Exoskelett zwei")
	var beam := post + 2
	check(plan.parts[beam].label == "Steel beam" and not s.is_open(beam), "Träger erst auf fertigen Stützen")
	s.players[1].bag[0] = 0
	check(s.pane_set(1, post) and s.act(post) == Plan.HAMMER and not s.costs(post), "Stütze steht und will den Hammer")
	s.pane_drop(1, Transform3D())
	for i in 200:
		s.work(1, post, Plan.HAMMER, 1.0)
	check(s.is_done(post) and s.players[1].bag[0] == 0, "eingeschlagen, ohne Stein")
	s.push(1, post + 1)
	while not s.is_done(post + 1):
		s.push(1, post + 1)
	post = beam
	s.pane_take(1, Site.BEAM)
	s.pane_take(1, Site.BEAM)
	check(s.weld(1, post, 0, 1.0) == 0.0, "vor dem Einsetzen wird nicht geschweißt")
	check(s.pane_set(1, post) and s.act(post) == Plan.WELD and s.panes[s.carrying(1)].n == 1, "eingesetzt, einer bleibt in der Hand")
	check(s.weld(1, post, 0, 1.0) == 0.0, "mit vollen Händen auch nicht")
	s.pane_drop(1, Transform3D())
	s.weld(1, post, 2, 0.5)
	s.weld(2, post, 1, 0.5)
	var t := s.turns(post)
	check(t[0] == 0.0 and t[1] > 0.0 and is_equal_approx(t[1], t[2]) and t[3] == 0.0, "zwei Spieler an zwei Nähten: %s" % t)
	var copy := Site.new(plan)
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.turns(post) == t, "Nähte im Spielstand")
	check(not s.spot_weld(1, post, 0), "Punktschweißen erst mit Upgrade")
	s._own(1, "wp")
	s._own(1, "wd")
	check(s.spot_weld(1, post, 0) and s.turns(post)[0] == 1.0 and s.turns(post)[1] == 1.0, "Punktschweißen, die Doppelnaht nimmt die andere Seite mit")
	check(s.weld(1, post, 0, 1.0) == 0.0 and s.weld(1, post, 9, 1.0) == 0.0 and s.weld(1, post, -1, 1.0) == 0.0, "fertige und falsche Nähte")
	for i in 60:
		for k in 4:
			s.weld(2, post, k, 0.2, 1.0)
	check(s.is_done(post), "Träger fertig")
	# Wagen
	var f := s.field
	s._own(1, "wl")
	check(f.place(1, Field.CART, Transform3D(Basis(), Vector3(9, 0, 9))) and f.count(Field.CART) == 1, "Wagen")
	var cart: int = f.things.keys()[-1]
	for i in Field.CART_ROOM + 1:
		s.pane_take(2, Site.PLATE if i % 2 else Site.BEAM)
		check(f.stow(2, cart) == (i < Field.CART_ROOM), "Aufladen %d" % i)
	s.pane_drop(2, Transform3D())
	check(f.things[cart].bag[0] == 3 and f.things[cart].bag[1] == 3 and f.fill(2, cart, 0, 5) == 0 and f.unload(2, cart, 0, 5) == 0, "drei und drei, Steine gehören nicht darauf")
	check(f.grab(2, cart) and s.busy(2) and not f.stow(2, cart), "schieben")
	check(not f.rack_cart(2, Site.BEAM, 1) and f.rack_cart(2, Site.BEAM, -1) and f.load_of(cart) == 5 and f.rack_cart(2, Site.BEAM, 1) and f.load_of(cart) == 6 and not f.rack_cart(1, Site.BEAM, 1) and not f.rack_cart(2, Site.GLASS, -1), "am Gestell gleich auf den Wagen laden")
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.field.things[cart].bag == f.things[cart].bag, "Wagen im Spielstand")
	copy.forget_carried()
	check(copy.field.things[cart].by == 0, "und niemand schiebt ihn nach dem Laden")
	check(f.let_go(2, Transform3D(Basis(), Vector3(8, 0, 8))) and f.unstow(2, cart, Site.PLATE) and s.holds(2) == Site.PLATE and f.things[cart].bag[1] == 2, "abladen")
	s.pane_drop(2, Transform3D())
	# Kran
	var at := Transform3D(Basis(), Vector3(5, 0, 8))
	check(not f.set_crane(1, at), "ohne Kran keine Stelle")
	s._own(1, "wk")
	check(not f.set_crane(1, Transform3D(Basis(), Vector3(90, 0, 0))) and f.set_crane(1, at), "Stelle nur in Reichweite")
	for kind: StringName in [Plan.HOUSE, Plan.STATION]:
		_crane_reach(kind)
	s.panes.clear()
	f.things.clear()
	for i in 115:
		s.tick(0.1)
	check(f.waiting() == 1 and s.panes.values()[0].kind == Site.BEAM, "erster Träger nach 11 Sekunden: %d" % f.waiting())
	for i in 200:
		s.tick(0.1)
	check(f.waiting() == 2, "der nächste nach 20: %d" % f.waiting())
	s._own(1, "wc")
	s._own(1, "wg")
	for i in 260:
		s.tick(0.1)
	check(f.waiting() == 2 and f.gaps(at.origin) == [0, 0, 0], "nur zwei Pfosten passen jetzt, mehr kommt nicht: %d" % f.waiting())
	check(f.crane_note() != "", "und er sagt, warum")
	check(f.missing(Vector3(-20, 0, 25)) < 0, "weit weg vom Bau fehlt nichts")
	check(f.set_crane(1, Transform3D(Basis(), Vector3(6, 0, 8.5))) and f.crane.is_empty(), "nahe der alten Stelle: entfernt")
	s.tick(0.1)
	check(f.set_crane(1, at) and f.set_crane(1, Transform3D(Basis(), at.origin + Vector3(4, 0, 0))) and f.crane.at.origin.x == 9.0, "weiter weg: verschoben")
	f.set_crane(1, Transform3D(Basis(), Vector3(9, 0, 8)))
	f.set_crane(1, at)
	copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(copy.field.crane.at.origin == at.origin, "Kran im Spielstand")
	_crane_order()
	_crane_roofs()
	# Der Robo schweißt allein
	s._own(2, "wr")
	for i in 90:
		for k in [1, 2]:
			if not s.is_done(post + k):
				s.push(1, post + k)
	s.push(1, post + 3)
	check(s.act(post + 3) == Plan.WELD, "zweiter Träger liegt auf")
	for i in 1600:
		s.tick(0.25)
	check(s.is_done(post + 3), "Schweiß-Robo macht den Träger fertig")
	for id: String in ["weld", "stow", "unstow", "rack_cart", "set_crane", "spot_weld"]:
		s.request(1, StringName(id), [9999, -4, NAN, INF])


## Der Kran erreicht rund um jedes Glas- und Stahlteil auch die Seite, die am weitesten weg ist, und liefert dann dafür.
## Von der Mitte jedes Bahnsteigdachs aus, auch zwei Meter daneben, gehört aller Stahl dieses Dachs dazu
func _crane_roofs() -> void:
	var roofs := {}
	var plan := Plan.new(Plan.STATION)
	for p in plan.parts:
		if p.label not in ["Canopy rail", "Canopy plate"]:
			continue
		var o := p.xform.origin
		var key := ""
		for k: String in roofs:
			for q: Vector3 in roofs[k]:
				if absf(q.z - o.z) < 3.0 and absf(q.x - o.x) < 4.1:
					key = k
		if key == "":
			key = str(roofs.size())
			roofs[key] = []
		roofs[key].append(o)
	var sizes := []
	for k: String in roofs:
		var box := AABB(roofs[k][0], Vector3.ZERO)
		for o: Vector3 in roofs[k]:
			box = box.expand(o)
		var far := 0.0
		for o: Vector3 in roofs[k]:
			for aside: float in [-2.0, 0.0, 2.0]:
				var mid := box.get_center() + Vector3(aside, 0, 0)
				far = maxf(far, Vector2(o.x - mid.x, o.z - mid.z).length())
				if not Field._near(o, mid):
					far = 999.0
		sizes.append("%d Teile bis %.1f m" % [roofs[k].size(), far])
		check(far < Field.CRANE_NEED, "Dach %s ganz erkannt" % k)
	check(roofs.size() > 2, "Bahnsteigdächer: %s" % ", ".join(sizes))


## Geliefert wird nur, was gleich passt, und nie mehr als Lücken da sind
func _crane_order() -> void:
	var s := Site.new(Plan.new(Plan.STATION))
	s.join(1)
	for u: String in ["wk", "wg", "wc"]:
		s._own(1, u)
	var f := s.field
	var sheet: Plan.Part = null
	for p in s.plan.parts:
		if p.label == "Canopy plate":
			sheet = p
			break
	for p in s.plan.parts:          # alles davor steht, von diesem Abschnitt noch nichts
		s.done[p.id] = p.total() if p.stage < sheet.stage else 0.0
	s._check_stage()
	check(s.stage == sheet.stage, "Abschnitt Stahldach")
	var at := Vector3(sheet.xform.origin.x, 0.6, sheet.xform.origin.z)
	var some := func(kind: int) -> Array: return s.plan.parts.filter(func(p: Plan.Part) -> bool: return p.stage == s.stage and s.act(p.id) == Plan.PLACE and p.piece() == kind and Field._near(p.xform.origin, at))
	var rails: Array = some.call(Site.BEAM)
	check(rails.size() > 0 and some.call(Site.PLATE).size() > 0 and f.gaps(at)[Site.PLATE] == 0 and f.missing(at) == Site.BEAM, "Erst Schienen, keine Platten: %s" % [f.gaps(at)])
	f.set_crane(1, Transform3D(Basis(), at))
	for i in 1500:
		s.tick(0.1)
	var here := func(kind: int) -> int: return s.panes.values().filter(func(q: Dictionary) -> bool: return q.kind == kind).size()
	check(here.call(Site.PLATE) == 0 and here.call(Site.BEAM) == mini(Field.CRANE_PILE, f.gaps(at)[Site.BEAM] + here.call(Site.BEAM)), "nur Schienen geliefert: %d" % here.call(Site.BEAM))
	check(f.crane_note() != "", "Er sagt, warum er wartet: %s" % f.crane_note())
	s.panes.clear()
	for p: Plan.Part in rails:          # eingesetzt, aber nicht verschraubt
		s.done[p.id] = p.steps[0].pts
	check(f.missing(at) < 0 and " comes once this is done: " in f.crane_waits(at), "Schienen noch lose: %s" % f.crane_waits(at))
	for i in 300:
		s.tick(0.1)
	check(s.panes.is_empty(), "dann kommt nichts")
	for p: Plan.Part in rails:
		s.done[p.id] = p.total()
	var room: int = f.gaps(at)[Site.PLATE]
	check(room > 0 and f.missing(at) == Site.PLATE, "Schienen fest, jetzt Platten: %d Lücken" % room)
	while f.crane.kind < 0:
		s.tick(0.1)
	var open: Array = some.call(Site.PLATE).filter(func(p: Plan.Part) -> bool: return s.is_open(p.id))
	for p: Plan.Part in open:          # unterwegs füllt jemand alle Lücken
		s.done[p.id] = p.steps[0].pts
	for i in 200:
		s.tick(0.1)
	check(s.panes.is_empty() and f.crane.kind == Site.PLATE and f.crane_note() != "", "Keine Lücke mehr: Last bleibt am Haken. %s" % f.crane_note())
	s.done[open[0].id] = 0.0
	for i in 10:
		s.tick(0.1)
	check(s.panes.size() == 1 and f.gaps(at)[Site.PLATE] == 0, "Lücke wieder da: abgesetzt")
	for i in 300:
		s.tick(0.1)
	check(s.panes.size() == 1, "und kein Stück zu viel")
	check(s.pane_lift(1, s.panes.keys()[0]), "getragen")
	for i in 300:
		s.tick(0.1)
	check(s.panes.size() == 1, "auch nicht, während es jemand trägt")
	s.shared.erase("wg")
	s.panes.clear()
	check(f.missing(at) < 0 and "Vacuum lifter" in f.crane_waits(at), "ohne Sauggreifer keine Platten: %s" % f.crane_waits(at))
	check("Mark another spot" in f.crane_waits(Vector3(-60, 0, 60)), "weit weg: %s" % f.crane_waits(Vector3(-60, 0, 60)))


func _crane_reach(kind: StringName) -> void:
	var s := Site.new(Plan.new(kind))
	s.join(1)
	s._own(1, "wk")
	s._own(1, "wg")
	var f := s.field
	var many := 0
	var missed := 0
	var far := 0.0
	for p in s.plan.parts:
		if not p.steps.any(func(q: Dictionary) -> bool: return q.act == Plan.PLACE):
			continue
		var o := p.xform.origin * Vector3(1, 0, 1)
		var out := (o - Field.CRANE * Vector3(1, 0, 1)).normalized() * (Field.CRANE_NEED - 0.5)
		f.crane = {}
		many += 1
		missed += int(not f.set_crane(1, Transform3D(Basis(), o + out)))
		far = maxf(far, o.distance_to(Field.CRANE))
	check(many > 0 and missed == 0, "%s: Kran erreicht alle %d Teile, das fernste nach %.0f m, Reichweite %.0f m" % [kind, many, far, f.crane_far()])


## Kauft wie ein vernünftiger Spieler der Reihe nach. So sieht man, ob das Geld zu knapp oder zu reichlich ist.
func _playthrough(plan: Plan, quality: float) -> void:
	var s := Site.new(plan)
	s.join(1)
	var t := 0.0
	var working := 0.0
	var trips := 0
	var wish := ["m0", "h2", "t0", "s2", "d2", "e1", "v0", "h3", "e2", "t1", "s3", "d3", "ta", "m1", "v1", "h4", "e3", "t2", "s4", "d4", "v2", "dg", "sl", "vz", "is"]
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
			while s.is_open(p.id) and s.act(p.id) == Plan.WELD:
				s.weld(1, p.id, s.open_screw(p.id), 0.1, quality)
				t += 0.1
				working += 0.1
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
	print("Timing %.0f %%: %.1f min gesamt, %.1f min Arbeit, %d Wege zum Lager, %.0f Muttern übrig" % [quality * 100, t / 60, working / 60, trips, s.money])
	print("   Abschnitte: ", ", ".join(ends))
	print("   Käufe mit Minute: ", ", ".join(shopped))
