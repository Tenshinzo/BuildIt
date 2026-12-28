extends Node
## Bilder von Arm, Werkzeugstufen, Ausrüstung und wanderndem Material:
## godot --path . -- run=hands        mit only=gear,work,flow,feet,glass,hold,long,moves,own,things,map nur einzelne Reihen

var game: Node
var only := []


func shot(name: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/h_%s.jpg" % name, 0.9)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	game.menu.tips = false
	game._settings()
	game.hud.visible = false
	await get_tree().process_frame
	for what in ["gear", "work", "flow", "feet", "glass", "hold", "long", "moves", "own", "things", "map"]:
		if only.is_empty() or what in only:
			await call(what)
	get_tree().quit()


func _tiers(pid: int, t: int) -> void:
	var up: Dictionary = game.site.players[pid].up
	for i in 3:
		up[["h", "s", "d"][i] + str(t + 1)] = true


func _go(at: Vector3, look: Vector3) -> void:
	var p: Player = game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	p.face(look)


## Ausrüstung von nichts bis alles, von vorn und von hinten
func gear() -> void:
	game.worker.visible = false
	game.player.active = false
	var sets := [[0, []], [1, ["v0", "m0", "t0"]], [2, ["v0", "v1", "m0", "m1", "t0", "t1", "il"]], [3, ["v0", "v1", "v2", "m0", "m1", "t0", "t1", "t2", "il", "is"]]]
	_go(Vector3(8, 0, 27.2), Vector3(8, 0.95, 22.5))
	var all := []
	for i in 8:
		var pid := 900 + i
		game.site.join(pid)
		for u in sets[i % 4][1]:
			game.site.players[pid].up[u] = true
		_tiers(pid, sets[i % 4][0])
		var r := Robot.new(Robot.COLORS[i % 4])
		game.add_child(r)
		r.position = Vector3(8.0 + (i % 4 - 1.5) * 1.0 + (0.5 if i > 3 else 0.0), 0, 24.6 if i < 4 else 22.8)
		r.rotation.y = 2.7 if i < 4 else -0.45
		r.tool = i % 3
		r.wear(game.site, pid)
		r.tier = game.site.tier(pid, r.tool)
		all.append(r)
	for f in 60:
		for r: Robot in all:
			r.animate(0.016)
		await get_tree().process_frame
	await shot("gear")
	for r: Robot in all:
		r.queue_free()
	game.worker.visible = true
	game.player.active = true


## Jede Tätigkeit mit jeder Stufe aus der eigenen Sicht, dazu dieselbe Haltung an einer Figur daneben
func work() -> void:
	var s: Site = game.site
	var pid: int = game.player.pid
	var mate := Robot.new(Robot.COLORS[2])
	game.add_child(mate)
	for t in 4:
		if t > 0:
			_tiers(pid, t)
		game.worker.refresh_models()
		for tool in 3:
			var id := -1
			while id < 0:
				for p in s.plan.parts:
					if s.is_open(p.id) and s.act(p.id) == tool:
						id = p.id
						break
				if id < 0:
					for p in s.plan.parts:
						if s.is_open(p.id):
							s.players[pid].bag[s.act(p.id)] = 99
							s.work(pid, p.id, s.act(p.id), 2.0)
							break
			s.players[pid].bag = [99, 99, 99]
			var v: PartView = game.views[id]
			var goal := v.global_position
			var from := goal + Vector3(0.5, 0, 1.1 if t % 2 == 0 else 1.6)
			from.y = maxf(0.0, goal.y - 0.9) if goal.y > 1.0 else 0.0
			game.player.set_physics_process(false)
			_go(from, goal)
			game.worker.select(tool)
			await shot("rest%d%d" % [tool, t], 20)
			var eye: Vector3 = from + Vector3(0, Player.EYE, 0)
			if tool == Plan.SAW:
				goal = v.cut_spot(eye).pos
			elif tool == Plan.SCREW:
				goal = v.screw_spot().origin
			game.player.face(goal)
			for i in 6:
				await get_tree().physics_frame
			game.worker.press()
			await shot("work%d%d" % [tool, t], 14)
			# Mitspieler von der Seite
			var spot: Array[Vector3] = game.worker.spot()
			if spot.is_empty():
				print("nichts getroffen: ", tool, " ", t)
			else:
				mate.global_position = from
				mate.rotation.y = game.player.yaw
				mate.pitch = game.player.pitch
				mate.tool = tool
				mate.wear(s, pid)
				mate.tier = s.tier(pid, tool)
				mate.action = tool
				mate.spot = spot
				game.worker.release()
				game.worker.visible = false
				game.player.shade.visible = false
				_go(from + Vector3(2.4, 0.3, 0.5), (from + goal) * 0.5 + Vector3(0, 0.5, 0))
				for i in 40:
					mate.swing = fmod(i * 0.016 + 0.30, 0.72)
					mate.animate(0.016)
					await get_tree().process_frame
				await shot("mate%d%d" % [tool, t], 1)
				game.worker.visible = true
				game.player.shade.visible = true
			mate.global_position = Vector3(0, -50, 0)
			game.worker.release()
	game.player.set_physics_process(true)
	mate.queue_free()


func flow() -> void:
	for m in 3:
		var pile: Vector3 = game.flow._pile(m)
		_go(Vector3(pile.x - 2.4, 0, pile.z + 0.3), pile)
		for i in 10:
			await get_tree().physics_frame
		game.site.players[game.player.pid].bag = [0, 0, 0]
		game.flow.reset()
		game.worker.take_held = true
		await shot("take%d" % m, 30)
		game.worker.take_held = false
		for i in 40:
			await get_tree().process_frame
		game.worker.back_held = true
		await shot("back%d" % m, 22)
		game.worker.back_held = false
		for i in 40:
			await get_tree().process_frame
	print("Stücke angelegt: %d, unterwegs: %d" % [game.flow._made, game.flow._pieces.size()])


func feet() -> void:
	for u in ["m0", "m1", "v0"]:
		game.site.players[game.player.pid].up[u] = true
	_go(Vector3(2, 0, 25), Vector3(2.05, 0.2, 24.4))
	game.player.auto_move = Vector2(0, -0.6)
	await shot("feet", 50)
	game.player.auto_move = Vector2.ZERO
	await shot("feet2", 50)


## Eine Scheibe nehmen, tragen, abstellen, fallen lassen. Daneben ein Mitspieler, der dasselbe tut.
func glass() -> void:
	var s: Site = game.site
	var pid: int = game.player.pid
	var rack := World.DEPOT + Vector3(-2.7, 0, 3.0)
	_go(rack + Vector3(1.9, 0, 0.3), rack + Vector3(0, 1.0, 0))
	await shot("glass_before", 20)
	s.pane_take(pid)
	for i in 3:
		await shot("glass_take%d" % i, 5)
	await shot("glass_hold", 40)
	game.player.auto_move = Vector2(0, -1)
	game.player.face(rack + Vector3(12, 1.0, 1))
	await shot("glass_walk", 40)
	game.player.auto_move = Vector2.ZERO
	game.player.pitch = -0.9
	await shot("glass_feet", 30)
	s.pane_drop(pid, game.worker._pane_spot())
	for i in 3:
		await shot("glass_drop%d" % i, 5)
	s.pane_lift(pid, s.panes.keys()[0])
	await shot("glass_lift", 40)
	s.pane_return(pid)      # freie Sicht auf den Mitspieler
	var m := Mate.new()
	m.pid = 900
	m.color = 1
	m.site = s
	s.join(900)
	game.add_child(m)
	game.net.mates[900] = m
	s.pane_take(900)
	var at := Vector3(9, 0, 24)
	_go(at + Vector3(-1.3, 0, -2.6), at + Vector3(0, 1.0, 0))
	for f in 60:
		_feed(m, at, 0.5)
		await get_tree().process_frame
	await shot("glass_mate", 1)
	_go(at + Vector3(2.6, 0, 1.4), at + Vector3(0, 1.0, 0))
	for f in 30:
		_feed(m, at, 0.5)
		await get_tree().process_frame
	await shot("glass_mate2", 1)
	s.pane_drop(900, Transform3D(Basis(Vector3.UP, 0.5), at + Vector3(-0.4, 0, -0.7)))
	for i in 3:
		for f in 5:
			_feed(m, at, 0.5)
			await get_tree().process_frame
		await shot("glass_matedrop%d" % i, 1)
	s.pane_lift(900, s.panes.keys()[-1])
	for f in 40:
		_feed(m, at, 0.5)
		await get_tree().process_frame
	s.pane_break(900, Transform3D(Basis(Vector3.UP, 0.5), at))
	for i in 5:
		for f in [2, 8, 12, 25, 60][i]:
			_feed(m, at, 0.5)
			await get_tree().process_frame
		await shot("glass_break%d" % i, 1)
	print("Scherben: %d" % game.panes._bits.size())
	for f in 700:
		await get_tree().process_frame
	print("Später noch: %d" % game.panes._bits.size())
	game.net.mates.erase(900)
	m.queue_free()


func _feed(m: Mate, at: Vector3, yaw: float) -> void:
	var b := Mate.pack(game.player, game.worker, 1)
	for i in 3:
		b.encode_float(5 + i * 4, at[i])
		b.encode_half(21 + i * 2, 0.0)
	b.encode_half(17, yaw)
	b.encode_half(19, 0.0)
	b[27] = 1
	m.receive(b)


## Jede Stufe beim Laufen, in der eigenen Sicht und an der Figur von der Seite
func hold() -> void:
	var s: Site = game.site
	var pid: int = game.player.pid
	for t in 4:
		if t > 0:
			_tiers(pid, t)
		game.worker.refresh_models()
		for tool in 3:
			_go(Vector3(8, 0, 25), Vector3(8, 1.2, 10))
			game.player.auto_move = Vector2(0, -1)
			game.worker.select(tool)
			await shot("hold%d%d" % [tool, t], 45)
			game.player.auto_move = Vector2.ZERO
	game.worker.visible = false
	game.player.active = false
	_go(Vector3(8, 0, 27.6), Vector3(8, 0.9, 24))
	for tool in 3:
		var all := []
		for t in 4:
			var r := Robot.new(Robot.COLORS[t])
			game.add_child(r)
			r.position = Vector3(8.0 + (t - 1.5) * 1.15, 0, 24.6)
			r.rotation.y = -PI * 0.5
			r.tool = tool
			r.tier = t
			r.velocity = Vector3(0, 0, -2.2)
			all.append(r)
		for f in 50:
			for r: Robot in all:
				r.animate(0.016)
			await get_tree().process_frame
		await shot("walk%d" % tool, 1)
		for r: Robot in all:
			r.queue_free()
	game.worker.visible = true
	game.player.active = true


## Längsschnitt mit jeder Säge, dazu eine Figur daneben
func long() -> void:
	var s: Site = game.site
	var pid: int = game.player.pid
	var id := -1
	for n in 400:
		for p in s.plan.parts:
			if id < 0 and s.is_open(p.id) and s.act(p.id) == Plan.SAW and p.cut.mode == &"long":
				id = p.id
		if id >= 0:
			break
		for p in s.plan.parts:
			if s.is_open(p.id) and s.act(p.id) >= 0:
				s.players[pid].bag = [99, 99, 99]
				s.work(pid, p.id, s.act(p.id), 2.0)
				break
	print("Längsschnitt an ", s.plan.parts[id].label)
	var mate := Robot.new(Robot.COLORS[2])
	game.add_child(mate)
	mate.global_position = Vector3(0, -50, 0)
	var v: PartView = game.views[id]
	game.player.set_physics_process(false)
	for t in 4:
		if t > 0:
			_tiers(pid, t)
		game.worker.refresh_models()
		s.players[pid].bag = [99, 99, 99]
		var c := v.cut_spot(Vector3(0, 2, 5))
		var from: Vector3 = c.pos + c.along * 0.9 + c.along.cross(Vector3.UP) * 0.7
		from.y = c.pos.y
		_go(from, c.pos)
		game.worker.select(Plan.SAW)
		for i in 30:
			await get_tree().physics_frame
		game.worker.press()
		await shot("long%d" % t, 20)
		var spot: Array[Vector3] = game.worker.spot()
		game.worker.release()
		if spot.is_empty():
			print("nichts getroffen: ", t)
			continue
		mate.global_position = from
		mate.rotation.y = game.player.yaw
		mate.pitch = game.player.pitch
		mate.tool = Plan.SAW
		mate.tier = t
		mate.action = Plan.SAW
		mate.through = true
		mate.spot = spot
		game.worker.visible = false
		game.player.shade.visible = false
		c = v.cut_spot(from)
		_go(c.pos + c.along.cross(Vector3.UP) * -1.0 + c.along * 0.1 + Vector3(0, 0.25 - Player.EYE, 0), c.pos)      # Augen knapp über dem Brett
		for i in 40:
			mate.animate(0.016)
			await get_tree().process_frame
		await shot("longmate%d" % t, 1)
		game.worker.visible = true
		game.player.shade.visible = true
		mate.global_position = Vector3(0, -50, 0)
	game.player.set_physics_process(true)
	mate.queue_free()


## Figuren mit aller Ausrüstung und jeder Bewegung
func moves() -> void:
	game.worker.visible = false
	game.player.active = false
	game.player.shade.visible = false
	game.player.set_physics_process(false)
	var none := {}
	for u in Robot.VISIBLE:
		none[u] = false
	var line := func(name: String, list: Array, side: float) -> void:
		var all := []
		for i in list.size():
			var r := Robot.new(Robot.COLORS[i])
			game.add_child(r)
			r.position = Vector3(8.0 + (i - (list.size() - 1) * 0.5) * 1.5, list[i].get("up", 0.0), 24.0)
			r.rotation.y = side
			var on := none.duplicate()
			for u: String in list[i].get("on", []):
				on[u] = true
			r.tier = list[i].get("tier", 4)
			r.tool = i % 3
			r.equip(on, [r.tier, r.tier, r.tier])
			for key: String in list[i]:
				if key not in ["on", "up", "tier"]:
					r.set(key, r.to_global(list[i][key]) if key == "hook" else list[i][key])
			r.grounded = r.position.y == 0.0
			all.append(r)
		_go(Vector3(8, -0.3, 27.1), Vector3(8, 1.15, 24))
		for f in 60:
			for r: Robot in all:
				r.animate(0.016)
			await get_tree().process_frame
		await shot(name, 1)
		for r: Robot in all:
			r.queue_free()
	var pack: Array = ["v0", "v1", "v2", "v3", "mj", "mt", "mh", "mn", "mu", "mk", "v4", "ik"]
	await line.call("gear_back", [{"on": ["v0", "v2", "ik"]}, {"on": ["v2", "v3", "mk"]}, {"on": ["mj"]}, {"on": pack}, {"on": ["rk", "rh"]}], 0.45)
	await line.call("gear_front", [{"on": ["v0", "v2", "ik"]}, {"on": ["v2", "v3", "mk"]}, {"on": ["mj"]}, {"on": pack}, {"on": ["rk", "rh"]}], PI - 0.4)
	await line.call("moves", [{"on": pack, "jet": 1.0, "up": 0.6, "velocity": Vector3(0, 2, -4)}, {"on": ["mj", "mh"], "hover": true, "up": 0.5},
		{"push": true, "velocity": Vector3(0, 0, -2)}, {"hang": true, "up": 0.4, "on": ["mk"]}, {"drink": 0.5}], -PI * 0.5)
	await line.call("moves2", [{"hook": Vector3(0.3, 2.6, -1.2)}, {"throwing": 0.7}, {"throwing": 0.4}, {"swap": 0.5}, {"swap": 0.8}], -PI * 0.5 - 0.3)
	game.worker.visible = true
	game.player.active = true
	game.player.shade.visible = true
	game.player.set_physics_process(true)


## Dieselben Bewegungen in der eigenen Sicht
func own() -> void:
	var r: Robot = game.player.shade.robot
	game.player.set_physics_process(false)
	for q: Array in [["push", true, -0.35], ["hang", true, 0.35], ["drink", 0.5, 0.0], ["hook", Vector3(6.5, 5.0, 15.0), 0.3], ["throwing", 0.35, 0.0], ["fly", 1.0, -1.1]]:
		_go(Vector3(8, 0, 25), Vector3(8, 1.62 + tan(q[2]) * 5.0, 20))
		game.worker.visible = q[0] not in ["push", "hang"]
		if q[0] == "fly":
			r.jet = 1.0
			game.player.global_position.y = 1.0
		else:
			var before: Variant = r.get(q[0])
			r.set(q[0], q[1])
			await shot("own_" + q[0], 40)
			r.set(q[0], before)
			continue
		await shot("own_fly", 40)
		r.jet = 0.0
	game.worker.visible = true
	game.player.set_physics_process(true)


## Geräte der Baustelle nebeneinander
func things() -> void:
	game.worker.visible = false
	var n := Node3D.new()
	game.add_child(n)
	var put := func(name: String, at: Vector3, turn := PI) -> void: Blend.put(Blend.SITE, name, n, Transform3D(Basis(Vector3.UP, turn), at))
	put.call("Materialkiste", Vector3(5.2, 0, 24.6), PI - 0.4)
	for q in ["", "_Glas"]:
		put.call("Baustrahler" + q, Vector3(6.2, 0, 24.0), PI - 0.4)
		put.call("Flutlichtmast" + q, Vector3(3.5, 0, 17.0), PI - 0.2)
	put.call("Seilpfosten", Vector3(7.2, 0, 24.0))
	put.call("Drohne", Vector3(8.2, 1.7, 24.6), PI - 0.3)
	put.call("Drohnenladung", Vector3(8.2, 1.7, 24.6), PI - 0.3)
	for x in [-1, 1]:
		for z in [-1, 1]:
			put.call("Drohnenrotor", Vector3(8.2, 1.792, 24.6) + Basis(Vector3.UP, PI - 0.3) * Vector3(0.27 * x, 0, 0.27 * z), x * 0.7 + z)
	put.call("Auftragsmarke", Vector3(9.2, 0.15, 24.4))
	put.call("Spendenbox", Vector3(10.1, 0, 24.6), -0.3)
	put.call("Aufzug_Rahmen", Vector3(11.4, 0, 23.0), -0.4)
	put.call("Aufzug_Plattform", Vector3(11.4, 0.6, 23.0), -0.4)
	_go(Vector3(8, 0, 28.2), Vector3(7.8, 1.5, 23))
	await shot("things", 30)
	n.queue_free()
	game.worker.visible = true


## Blaupause aus- und einrollen, an einer Figur und in der eigenen Sicht
func map() -> void:
	game.worker.visible = false
	var maps := []
	var bots := []
	var steps := [0.05, 0.40, 0.60, 1.0]
	for i in 4:
		var r := Robot.new(Robot.COLORS[i])
		game.add_child(r)
		r.position = Vector3(5.2 + i * 1.9, 0, 24.8)
		r.rotation.y = -0.6
		var m := MapRoll.new()
		game.add_child(m)
		m.lay(r.position, r.rotation.y)
		m.progress = steps[i]
		r.unroll = steps[i]
		maps.append(m)
		bots.append(r)
	_go(Vector3(8, 0.2, 27.6), Vector3(8, 0.4, 24))
	for f in 60:
		for r: Robot in bots:
			r.animate(0.016)
		await get_tree().process_frame
	await shot("map", 1)
	for i in 4:
		maps[i].queue_free()
		bots[i].queue_free()
	var own := MapRoll.new()
	game.add_child(own)
	var p: Player = game.player
	p.set_physics_process(false)
	for i in 3:
		_go(Vector3(8, -Robot.KNEEL, 25), Vector3(8, 0.0, 24.1))
		own.lay(Vector3(8, 0, 25), p.yaw)
		own.progress = [0.05, 0.45, 1.0][i]
		var r: Robot = p.shade.robot
		r.unroll = own.progress
		p.shade.robot.position.y = Robot.KNEEL
		await shot("map_own%d" % i, 40)
	p.shade.robot.position.y = 0.0
	p.shade.robot.unroll = -1.0
	own.queue_free()
	p.set_physics_process(true)
	game.worker.visible = true
