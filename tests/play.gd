extends Node
## Ein Testspieler, der über echte Tasten und Mausklicks spielt: Tutorial, Lager, alle drei Werkzeuge,
## Werkbank, danach das Gerüst. Alles läuft im Zeitraffer.
## godot --path . -- run=play

var game: Node
var fails := 0
var keys := {}
var tips: Array[String] = []
var _tip := ""
var worst := 0.0


func _ready() -> void:
	game.menu.tips = true
	game.guide.enabled = true
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Engine.max_physics_steps_per_frame = 32
	await _wait(1.0)
	await _tutorial()
	await _scaffold()
	print("Tutorial gezeigt: ", ", ".join(tips))
	print("OK" if fails == 0 else "FEHLER: %d" % fails)
	get_tree().quit(int(fails > 0))


var _last := 0

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last and now - _last > 35000 and DisplayServer.get_name() != "headless":
		print("  [%5.1f s] langes Bild %d ms" % [game.worker.stats.time, (now - _last) / 1000])
	_last = now
	var id: String = game.guide.current()
	if id != _tip:
		_tip = id
		if id:
			tips.append(id)
			print("  [%5.1f s] Tipp: %s" % [game.worker.stats.time, id])


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func key(k: Key, down: bool) -> void:
	if keys.get(k, false) == down:
		return
	keys[k] = down
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func tap(k: Key) -> void:
	key(k, true)
	await _wait(0.1)
	key(k, false)
	await _wait(0.1)


func right() -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func click() -> void:
	await mouse(true)
	await mouse(false)


func mouse(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = get_viewport().get_visible_rect().size * 0.5
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame


## Geht mit W zum Ziel. false, wenn der Weg versperrt ist.
func walk(to: Vector3, tol := 0.35, limit := 14.0) -> bool:
	var p: Player = game.player
	key(KEY_W, true)
	var t := 0.0
	while t < limit:
		var d := to - p.global_position
		d.y = 0.0
		if d.length() < tol:
			break
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = 0.0
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	key(KEY_W, false)
	await _wait(0.35)
	if t >= limit:
		print("   steckt bei %s, Ziel %s" % [p.global_position, to])
	return t < limit


func aim(at: Vector3) -> void:
	game.player.face(at)
	for i in 4:
		await get_tree().process_frame


func fill(m: int, want: int) -> void:
	var at: Vector3 = World.DEPOT + [Vector3(2.5, 0.35, -2.2), Vector3(2.8, 0.35, 0.6), Vector3(2.6, 0.6, 3.0)][m]
	await walk(at + Vector3(-1.7, 0, 0))
	await aim(at)
	check(game.worker.use.get("supply", -1) == m, "Lager %d ist anvisiert" % m)
	await mouse(true)
	var t := 0.0
	while game.site.players[1].bag[m] < want and t < 4.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await mouse(false)
	check(absi(game.site.players[1].bag[m] - want) <= 2, "%s in der Tasche: %d" % [Yard.NAMES[m], game.site.players[1].bag[m]])


func first(act: int, label := "") -> int:
	for p in game.site.plan.parts:
		if game.site.is_open(p.id) and game.site.act(p.id) == act and (label == "" or p.label == label):
			return p.id
	return -1


## Hämmert ein Teil im Takt fertig
func hammer(id: int) -> void:
	var w: Worker = game.worker
	var t := 0.0
	while game.site.act(id) == Plan.HAMMER and t < 60.0:
		if w.beat >= Worker.BEAT:
			await mouse(true)
			await mouse(false)
		else:
			await get_tree().process_frame
		t += get_process_delta_time()


func saw(id: int) -> void:
	var w: Worker = game.worker
	await mouse(true)
	var t := 0.0
	while game.site.act(id) == Plan.SAW and t < 20.0:
		if w.target >= 0 and w.cut:
			game.player.face(w.cut.pos)
		elif w.target != id:          # bei einem Ruckler rutscht der Blick ab, dann zielt man neu wie ein Spieler
			game.player.face(game.views[id].cut_spot(game.player.cam.global_position).pos)
		await get_tree().process_frame
		t += get_process_delta_time()
	await mouse(false)
	if t >= 20.0:
		print("   Säge steht: Ziel %d statt %d, gedrückt %s, Wechsel %.2f, Material %s, Fortschritt %.2f, Spieler %s, Stelle %s" % [w.target, id, w.held, w.swapping, game.site.players[1].bag, game.site.step_progress(id, 0), game.player.global_position, w.cut.get("pos")])


func screw(id: int) -> int:
	var w: Worker = game.worker
	var t := 0.0
	var good: int = w.stats.perfect
	while game.site.act(id) == Plan.SCREW and t < 20.0:
		game.player.face(game.views[id].screw_spot().origin)
		await aim(game.views[id].screw_spot().origin)
		await mouse(true)
		while game.site.act(id) == Plan.SCREW and w.gauge < 0.84 and t < 20.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		await mouse(false)
		await _wait(0.1)
	return w.stats.perfect - good


func _tutorial() -> void:
	var s: Site = game.site
	var w: Worker = game.worker
	var p: Player = game.player
	check(await walk(Vector3(0.2, 0, 23.0)), "Weg zum Lager")
	for m in 3:
		await fill(m, 10)
	await _wait(3.0)
	check(await walk(Vector3(0.9, 0, 5.2), 0.35, 20.0), "Weg zum Haus")
	key(KEY_1, true)
	key(KEY_1, false)
	var a := -1
	for q in s.plan.parts:
		if q.label == "Foundation stone" and q.xform.origin.distance_to(Vector3(0.88, 0.15, 2.975)) < 0.1:
			a = q.id
	await aim(game.views[a].global_position)
	check(w.target == a, "Hammer zielt auf den Stein")
	var bag: int = s.players[1].bag[0]
	await hammer(a)
	var b := -1
	for q in s.plan.parts:
		if q.label == "Foundation stone" and q.xform.origin.distance_to(Vector3(0, 0.15, 2.975)) < 0.1:
			b = q.id
	await _hold_over(Vector3(0.9, 1.2, 9.0), b, "Hammer")
	check(s.is_done(a), "Stein gehämmert, %d gute Schläge" % w.stats.perfect)
	check(s.players[1].bag[0] < bag, "Stein verbraucht Material")
	await _wait(3.0)
	await tap(KEY_2)
	check(w.tool == Plan.SAW, "Taste 2 wählt die Säge")
	check(await walk(Vector3(0.9, 0, 2.6)), "Über das Fundament steigen")
	var j := -1
	for q in s.plan.parts:
		if q.label == "Floor joist" and q.xform.origin.z > 1.5:
			j = q.id
	check(await walk(Vector3(game.views[j].cut_spot(p.cam.global_position).pos.x * 0.5, 0, 0.9)), "Weg zum Balken")
	await aim(game.views[j].cut_spot(p.cam.global_position).pos)
	check(w.target == j, "Säge zielt auf den Balken")
	await saw(j)
	check(s.is_done(j), "Balken gesägt")
	await _wait(3.0)
	# Rest des Unterbaus ohne Laufen, damit Dielen dran sind
	for q in s.plan.parts:
		if q.stage == 0 and q.label != "Floorboard":
			_finish(q.id)
	var f := first(Plan.SAW, "Floorboard")
	for q in s.plan.parts:
		if q.label == "Floorboard" and q.xform.origin.distance_to(Vector3(0, 0.28, 1.35)) < 0.1:
			f = q.id
	await walk(Vector3(-0.9, 0, 0.4))
	await aim(game.views[f].cut_spot(p.cam.global_position).pos)
	check(w.target == f, "Säge zielt auf die Diele")
	await _hold_over(Vector3(-0.9, 1.9, -4.0), f, "Säge")
	await aim(game.views[f].cut_spot(p.cam.global_position).pos)
	await saw(f)
	check(s.act(f) == Plan.SCREW, "Diele gesägt, jetzt schrauben")
	await _wait(1.0)
	await tap(KEY_3)
	await walk(Vector3(-0.9, 0, 1.2))
	await aim(game.views[f].screw_spot().origin)
	check(w.target == f, "Schraubendreher zielt auf die Diele")
	await _streak(f)
	var good := await screw(f)
	check(s.is_done(f), "Diele verschraubt, %d mal im goldenen Bereich losgelassen" % good)
	check(good >= 2, "Goldener Bereich wird belohnt")
	await _next_part(f)
	await _wait(4.0)
	# Leere Tasche
	s.players[1].bag[2] = 0
	s.players[1].left[2] = 0.0
	var g := first(Plan.SAW, "Floorboard")
	s.players[1].bag[1] = 9
	while s.act(g) == Plan.SAW:
		s.work(1, g, Plan.SAW, 1.0)
	await walk(game.views[g].screw_spot().origin * Vector3(0.6, 0, 0.6), 0.5)
	await aim(game.views[g].screw_spot().origin)
	await mouse(true)
	await mouse(false)
	await _wait(5.0)
	check(tips.has("empty"), "Hinweis bei leerer Tasche")
	# Werkbank
	s.money = 130.0
	s.money_changed.emit(130.0)
	check(await walk(Vector3(0.9, 0, 5.2)), "Aus dem Rohbau heraus")
	check(await walk(World.DEPOT + Vector3(-0.8, 0, 0.0), 0.35, 20.0), "Weg zur Werkbank")
	await aim(World.DEPOT + Vector3(-2.9, 0.9, 0.0))
	check(w.use.has("bench"), "Werkbank ist anvisiert")
	await tap(KEY_F)
	check(game.shop.visible and not p.active, "Werkbank öffnet mit F")
	var before := s.rate(1, Plan.HAMMER)
	var button := _button(game.shop, "60")
	check(button != null, "Kaufknopf für 60 gefunden")
	if button:
		button.pressed.emit()
	check(s.has(1, "h2") and absf(s.money - 70.0) < 0.1, "Mallet gekauft, Rest %.0f Muttern" % s.money)
	check(s.rate(1, Plan.HAMMER) > before * 1.6, "Hammer ist jetzt schneller")
	await _wait(0.3)
	await tap(KEY_ESCAPE)
	check(not game.shop.visible and p.active, "Werkbank schließt mit Escape")
	await _wait(6.0)
	await tap(KEY_ESCAPE)
	check(game.menu.visible, "Menü öffnet")
	await tap(KEY_ESCAPE)
	check(not game.menu.visible and p.active, "Menü schließt")
	for id in ["walk", "supply", "hammer", "saw", "screw", "bench"]:
		check(not tips.has(id), "Im Haus keine Grundlagen mehr: %s" % id)


## Mit schon gedrückter Taste auf ein Teil zu schauen darf keine Arbeit auslösen
func _hold_over(away: Vector3, id: int, what: String) -> void:
	await aim(away)
	await mouse(true)
	await _wait(0.2)
	var before: float = game.site.done[id]
	await aim(game.views[id].cut_spot(game.player.cam.global_position).pos if game.worker.tool == Plan.SAW else game.views[id].global_position)
	await _wait(1.6)
	check(game.worker.target == id and game.site.done[id] == before, "%s: gehaltene Taste arbeitet nicht" % what)
	await mouse(false)


## Schrauben: ohne Timing hält es nach jeder Schraube an, mit Timing läuft die nächste von allein
func _streak(id: int) -> void:
	var w: Worker = game.worker
	var v: PartView = game.views[id]
	await mouse(true)
	await _wait(5.0)
	var full := func() -> int: return Array(game.site.turns(id)).count(1.0)
	check(full.call() == 1 and w.gauge < 0.1, "Ohne Loslassen bleibt es nach einer Schraube stehen (%s)" % [game.site.turns(id)])
	await mouse(false)
	await aim(v.screw_spot().origin)
	await mouse(true)
	while w.gauge < 0.84 and full.call() == 1:
		await get_tree().process_frame
	await mouse(false)
	await get_tree().process_frame
	check(full.call() == 2, "Perfekt losgelassen")
	await aim(v.screw_spot().origin)
	var at := w.gauge
	await _wait(0.3)
	check(w.gauge > at + 0.1 and not w.held, "Die nächste Schraube dreht von allein (%.2f auf %.2f)" % [at, w.gauge])


## Die letzte Schraube eines Teils perfekt: am nächsten Teil darf nichts von allein anfangen
func _next_part(done: int) -> void:
	var s: Site = game.site
	var w: Worker = game.worker
	var two: Array[int] = []
	for q in s.plan.parts:
		if q.label == "Floorboard" and q.id != done and two.size() < 2 and q.xform.origin.z > 0.0 and absf(q.xform.origin.x + 0.9) < 1.0:
			while s.act(q.id) == Plan.SAW:
				s.push(1, q.id)
			two.append(q.id)
	s.players[1].bag[2] = 9
	while game.views[two[0]].screw_index() < 3:
		s.work(1, two[0], Plan.SCREW, 0.05)
	await _wait(0.2)
	await aim(game.views[two[0]].screw_spot().origin)
	await mouse(true)
	while w.gauge < 0.84 and s.act(two[0]) == Plan.SCREW:
		await get_tree().process_frame
	await mouse(false)
	check(s.is_done(two[0]), "Letzte Schraube sitzt perfekt")
	await aim(game.views[two[1]].screw_spot().origin)
	var before: float = s.done[two[1]]
	await _wait(1.0)
	check(w.target == two[1] and s.done[two[1]] == before, "Nächstes Teil wartet auf einen neuen Klick")
	await mouse(true)
	await _wait(0.4)
	check(s.done[two[1]] > before, "Mit neuem Klick geht es weiter")
	await mouse(false)


func _button(n: Node, text: String) -> Button:
	for c in n.get_children():
		if c is Button and c.text.contains(text) and not c.disabled:
			return c
		var b := _button(c, text)
		if b:
			return b
	return null


func _finish(id: int) -> void:
	var s: Site = game.site
	for i in 60:
		if s.is_done(id) or not s.is_open(id):
			return
		s.push(1, id)


func _scaffold() -> void:
	var s: Site = game.site
	while s.stage < 2:
		for q in s.plan.parts:
			if q.stage <= 1:
				_finish(q.id)
		await get_tree().process_frame
	await _wait(1.0)
	for x: float in [3.67, -3.67]:
		await walk(Vector3(x, 0, 7.0), 0.35, 20.0)
		await walk(Vector3(x, 0, 1.0), 0.35)
		check(game.player.global_position.y > 1.8, "Gerüst bei x=%.1f begehbar, Höhe %.2f" % [x, game.player.global_position.y])
		await walk(Vector3(x, 0, 7.0), 0.35)
	check(await walk(Vector3(0, 0, 5.5), 0.35, 20.0) and await walk(Vector3(0.1, 0, 0.5)), "Durch die Türöffnung ins Haus")
	check(await walk(Vector3(0, 0, 5.5)), "Und wieder hinaus")
	await walk(Vector3(0.1, 0, 0.5))
	check(absf(game.player.global_position.y - 0.30) < 0.05, "Steht auf dem Boden, Höhe %.2f" % game.player.global_position.y)
