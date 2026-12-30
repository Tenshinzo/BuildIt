extends "res://tests/gadgets.gd"
## Metall am Haus: Träger holen, einsetzen, mit dem Set anschweißen, Wagen, Kran und Schweiß-Robo.
## godot --path . -- run=metal. Mit Fenster landen Bilder in shots/.


func _ready() -> void:
	var s: Site = game.site
	var p: Player = game.player
	var w: Worker = game.worker
	game.guide.enabled = true
	await _wait(0.5)
	for q in s.plan.parts:
		if q.stage < 4:
			s.done[q.id] = q.total()
	s._check_stage()
	for v: PartView in game.views:
		v.refresh()
	check(s.stage == 4 and not s.finished(), "Nur der Unterstand fehlt noch")
	await look("m_unterstand", Vector3(12.5, 2.2, 9.5), Vector3(6.0, 1.4, 2.0))
	await _wait(1.0)
	check(game.guide.current() == "steel", "Tipp zum ersten Stahlträger: " + game.guide.current())

	# Träger mit F holen und einsetzen
	var rack := World.DEPOT + Yard.STEEL
	await _put(rack + Vector3(1.7, 0, 0))
	await aim(rack + Vector3(0, 0.7, 0))
	await shot("m_gestell")
	await tap(KEY_F)
	check(s.holds(1) == Site.BEAM, "Träger in der Hand")
	check(p.speed() < Player.WALK * 0.71, "Ohne Magnetgriffe geht es langsam")
	var post := first(Plan.PLACE, "Steel post")
	var at := s.plan.parts[post].xform.origin
	await _put(at * Vector3(1, 0, 1) + Vector3(0, 0, 2.0))
	await aim(at)
	await shot("m_tragen")
	check(w.use.get("slot", -1) == post, "Hologramm der Stütze ist anvisiert")
	await tap(KEY_F)
	check(s.act(post) == Plan.HAMMER and s.carrying(1) < 0, "Stütze steht lose auf dem Boden")
	await _wait(0.8)
	var v: PartView = game.views[post]
	check(v.position.y > at.y + Plan.DEEP * 0.7, "Und ragt noch heraus")
	await tap(KEY_1)
	await _wait(0.6)
	await aim(Vector3(at.x, 1.5, at.z))
	check(w.target == post, "Stütze ist mit dem Hammer anvisiert")
	await shot("m_stuetze")
	await hammer(post)
	await _wait(0.3)
	check(s.is_done(post) and v.position.is_equal_approx(at) and s.players[1].bag[0] == 0, "Eingeschlagen, ohne Stein")
	for q in s.plan.parts:
		if q.label == "Steel post":
			s.done[q.id] = q.total()
			game.views[q.id].refresh()

	# Querträger auf die Stützen, dann schweißen
	post = first(Plan.PLACE, "Steel beam")
	at = s.plan.parts[post].xform.origin
	v = game.views[post]
	v.refresh()
	s.hand(1, Site.BEAM)
	await _put(at * Vector3(1, 0, 1) + Vector3(-1.6, 0, 0))
	await aim(at)
	check(w.use.get("slot", -1) == post, "Träger oben ist vom Boden aus zu erreichen")
	await tap(KEY_F)
	check(s.act(post) == Plan.WELD, "Träger liegt auf")
	await _wait(0.5)
	check(v._kit.visible and v._kit.global_position.y < 0.1, "Schweiß-Set steht daneben: %s" % v._kit.global_position)
	await _put(v._kit.global_position + Vector3(-1.0, 0, 0.8))
	await aim(v._kit.global_position + Vector3(0, 0.2, 0))
	await shot("m_set")
	check(w.use.get("weld", -1) == post, "Set ist anvisiert")
	await tap(KEY_F)
	check(w.weld == post and p.welding and not v._kit.visible, "Set in der Hand")

	# Naht von Hand
	var seam := await _go_seam(post)
	check(seam >= 0, "Naht %d ist zu sehen" % seam)
	var t0: float = w.stats.time
	var best := 0.0
	await mouse(true)
	for i in 900:
		if s.turns(post)[seam] >= 1.0:
			break
		_follow(post, seam)
		best = maxf(best, w.accuracy)
		if i == 20:
			await shot("m_naht")
		await get_tree().process_frame
	check(s.turns(post)[seam] >= 1.0, "Naht geschweißt in %.1f s, Genauigkeit %.2f" % [w.stats.time - t0, best])
	check(best > 0.8, "Ruhige Führung bringt den Bonus")
	await mouse(false)
	await shot("m_naht_fertig")

	# Weggehen: das Set steht wieder da, der Fortschritt bleibt
	var had := s.done[post]
	await _put(at * Vector3(1, 0, 1) + Vector3(0, 0, 7.0))
	check(w.weld < 0 and not p.welding and v._kit.visible and s.done[post] == had, "Weggegangen: Set steht wieder am Teil")
	var copy := Site.new(s.plan)
	check(copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))) and copy.turns(post) == s.turns(post), "Nähte bleiben gespeichert")

	# Punktschweißen
	for u: String in ["w4", "w5", "wp"]:
		s._own(1, u)
	await _put(at * Vector3(1, 0, 1) + Vector3(0, 0, 1.6))
	w.take_kit(post)
	seam = await _go_seam(post)
	await mouse(true)
	await mouse(false)
	check(s.turns(post)[seam] >= 1.0, "Punktschweißen mit einem Klick")
	while s.act(post) == Plan.WELD:
		s.weld(1, post, s.open_screw(post), 1.0, 1.0)
	await _wait(0.6)
	check(s.is_done(post) and w.weld < 0 and not p.welding, "Fertig: das Set ist verschwunden")

	# Wagen
	s._own(1, "wm")
	s._own(1, "wx")
	s._own(1, "wl")
	await _put(Vector3(3.0, 0, 12.0))
	await aim(Vector3(3.0, 0.0, 9.8))
	game.gadgets.current = "wl"
	await tap(KEY_F)
	var f := s.field
	check(f.count(Field.CART) == 1, "Wagen abgestellt")
	var cart := -1
	for id: int in f.things:
		if f.things[id].kind == Field.CART:
			cart = id
	f.things[cart].bag = [2, 3, 0]
	f.changed.emit()
	await _wait(0.3)
	await look("m_wagen", Vector3(4.6, 1.7, 12.0), f.things[cart].at.origin + Vector3(0, 0.6, 0))
	await _put(f.things[cart].at.origin + Vector3(0, 0, 2.2))
	await aim(f.things[cart].at.origin + Vector3(-0.3, 0.5, 0.8))
	check(w.use.get("cart", -1) == cart, "Wagen ist anvisiert: %s" % w.use)
	await click()
	check(s.holds(1) == Site.BEAM and f.things[cart].bag[0] == 1, "Träger vom Wagen genommen")
	await click()
	check(s.panes[s.carrying(1)].n == 2 and f.things[cart].bag[0] == 0, "Und den zweiten dazu")
	await right()
	await right()
	check(s.carrying(1) < 0 and f.things[cart].bag[0] == 2, "Beide wieder aufgeladen")
	# Ohne Exoskelett lädt links auf, was man trägt
	s.players[1].up.erase("wx")
	await click()
	check(s.holds(1) == Site.BEAM and f.things[cart].bag[0] == 1, "Einen Träger genommen")
	await click()
	check(s.carrying(1) < 0 and f.things[cart].bag[0] == 2, "Links legt ihn wieder auf den Wagen")
	s.players[1].up["wx"] = true
	# Mit dem Wagen am Gestell: links lädt auf, rechts legt zurück
	var load: int = f.load_of(cart)
	var was: Transform3D = f.things[cart].at
	await tap(KEY_G)
	check(f.pushing(1) == cart, "Wagen wird geschoben")
	await _put(Vector3(Panes.rack(Site.BEAM).origin.x, 0, Panes.rack(Site.BEAM).origin.z) + (World.DEPOT - Panes.rack(Site.BEAM).origin).normalized() * Vector3(3.2, 0, 3.2))
	await aim(Panes.rack(Site.BEAM).origin)
	check(w.use.get("rack", -1) == Site.BEAM, "Gestell ist mit dem Wagen erreichbar: %s" % w.use)
	await click()
	check(f.load_of(cart) == load + 1, "Links lädt einen Träger auf den Wagen")
	await right()
	check(f.load_of(cart) == load, "Rechts legt ihn zurück")
	await tap(KEY_G)
	f.things[cart].at = was
	f.changed.emit()
	await _wait(0.2)
	# Dasselbe am Gestell: links zwei nehmen, rechts beide zurück
	var stand := Panes.rack(Site.BEAM).origin
	await _put(Vector3(stand.x, 0, stand.z) + (World.DEPOT - stand).normalized() * Vector3(1.6, 0, 1.6))
	await aim(stand)
	check(w.use.get("rack", -1) == Site.BEAM, "Stahlgestell ist anvisiert: %s" % w.use)
	await click()
	await click()
	check(s.carrying(1) >= 0 and s.panes[s.carrying(1)].n == 2, "Zwei Träger vom Gestell")
	await click()
	check(s.panes[s.carrying(1)].n == 2, "Ein dritter geht nicht")
	await right()
	check(s.carrying(1) >= 0 and s.panes[s.carrying(1)].n == 1, "Rechts legt einen zurück")
	print("        ", game.hud._hint())
	await right()
	check(s.carrying(1) < 0, "Noch einmal rechts: beide sind zurück")
	await _put(f.things[cart].at.origin + Vector3(0, 0, 2.2))
	await aim(f.things[cart].at.origin + Vector3(-0.3, 0.5, 0.8))
	await tap(KEY_G)
	check(f.pushing(1) == cart and p.pushing, "Wagen wird geschoben")
	await _wait(0.3)
	await shot("m_schieben")
	key(KEY_W, true)
	await _wait(1.0)
	key(KEY_W, false)
	await tap(KEY_G)
	check(f.pushing(1) < 0 and f.things[cart].at.origin.y < 0.2, "Und losgelassen bei %s" % f.things[cart].at.origin)

	# Kran
	for u: String in ["wk", "wg"]:
		s._own(1, u)
	f.things[cart].bag = [0, 0, 0]
	await _put(Vector3(4.5, 0, 8.5))
	await aim(Vector3(5.5, 0.0, 6.5))
	game.gadgets.current = "wk"
	await tap(KEY_F)
	check(not f.crane.is_empty(), "Kran hat eine Stelle")
	await _wait(3.0)
	await look("m_kran", Vector3(16, 3.0, 26.0), Vector3(-3, 9.0, 18.0))
	await _wait(4.0)
	await look("m_kran_last", Vector3(9.0, 1.7, 11.0), Vector3(5.5, 2.5, 6.5))
	await _wait(6.0)
	check(f.waiting() == 1, "Kran hat geliefert: %d" % f.waiting())
	await look("m_kran_da", Vector3(8.0, 1.7, 9.0), Vector3(5.5, 0.3, 6.5))
	for i in 700:
		s.tick(0.1)
	await _put(Vector3(4.5, 0, 9.5))
	await aim(f.crane.at.origin + Vector3(0.6, 0, 0.9))
	check("Remove" in game.gadgets.hint(), "Hinweis zum Entfernen: %s" % game.gadgets.hint())
	await tap(KEY_F)
	check(f.crane.is_empty(), "Nahe der alten Stelle: Markierung ist weg")
	f.set_crane(1, Transform3D(Basis(), Vector3(5.5, 0, 6.5)))
	check(f.waiting() == 1 and f.gaps(f.crane.at.origin) == [0, 0, 0], "Es liegt nur da, was jetzt passt: %d" % f.waiting())
	for i in 120:
		s.tick(0.1)
	await _wait(0.8)
	check(game.gear._crane.note.text != "", "Am Zeichen steht, warum er wartet: %s" % game.gear._crane.note.text)

	# Schweiß-Robo, dann das Dach
	s._own(1, "wr")
	for q in s.plan.parts:
		if q.label == "Steel post" and not s.is_done(q.id):
			s.done[q.id] = q.total()
			game.views[q.id].refresh()
	s._check_stage()
	var beam := first(Plan.PLACE, "Steel beam")
	check(beam >= 0, "Der zweite Träger ist frei")
	s.done[beam] = 1.0
	game.views[beam].refresh()
	await _put(Vector3(11.0, 0, 6.5))
	for i in 60:
		if f.bots.values().any(func(b: Dictionary) -> bool: return b.act == Plan.WELD and b.state == Field.WORK):
			break
		await _wait(0.5)
	await _wait(1.0)
	await look("m_robo", Vector3(10.5, 1.8, 6.0), s.plan.parts[beam].xform.origin + Vector3(0, -0.6, 0))
	for i in 100:
		if s.is_done(beam):
			break
		await _wait(0.5)
	check(s.is_done(beam), "Schweiß-Robo macht den Träger allein fertig")
	for q in s.plan.parts:
		if q.label == "Steel beam":
			s.done[q.id] = q.total()
			game.views[q.id].refresh()
	s._check_stage()
	var plate := first(Plan.PLACE, "Roof plate")
	s.done[plate] = 1.0
	game.views[plate].refresh()
	await _wait(0.4)
	await _put(s.plan.parts[plate].xform.origin * Vector3(1, 0, 1) + Vector3(-0.2, 0, 0.9))
	w.take_kit(plate)
	seam = await _go_seam(plate)
	check(seam >= 0, "Dachnaht ist vom Boden aus zu sehen")
	await mouse(true)
	for i in 200:
		_follow(plate, seam)
		await get_tree().process_frame
	await shot("m_dachnaht")
	check(s.turns(plate)[seam] > 0.1, "Und zu schweißen: %.2f" % s.turns(plate)[seam])
	await mouse(false)
	w.stop_weld()
	for q in s.plan.parts:
		s.done[q.id] = q.total()
	for i in 4:
		s.pane_break(0, Transform3D())
	for v2: PartView in game.views:
		v2.refresh()
	s._check_stage()
	check(s.finished(), "Haus mit Unterstand fertig")
	await look("m_fertig", Vector3(12.5, 2.2, 9.5), Vector3(6.0, 1.4, 2.0))
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


## So hinstellen und hinschauen, dass eine offene Naht unter dem Fadenkreuz ist
func _go_seam(id: int) -> int:
	var s: Site = game.site
	var v: PartView = game.views[id]
	for i in s.plan.parts[id].seams.size():
		if s.turns(id)[i] >= 1.0:
			continue
		var x := v.weld_spot(i)
		var out := x.basis.z * Vector3(1, 0, 1)
		await _put(x.origin * Vector3(1, 0, 1) + (out.normalized() * 1.1 if out.length() > 0.3 else Vector3(0.5, 0, 0.5)))
		await aim(v.weld_spot(i).origin)
		if game.worker.weld_at.get("seam", -1) == i:
			return i
	return -1


func _follow(id: int, seam: int) -> void:
	game.player.face(game.views[id].weld_spot(seam).origin)
