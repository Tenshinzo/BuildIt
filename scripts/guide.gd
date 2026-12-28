class_name Guide
extends PanelContainer
## Tutorial: jede neue Lage wird einmal erklärt, nach dem Vorbild von Speed Game.
## Ein Text bleibt, bis die Aktion gelungen ist, mindestens aber LEAST Sekunden.

const SAVE := "user://tips.cfg"
const LEAST := 3.5

var enabled := true
var save_path := SAVE
var site: Site
var player: Player
var worker: Worker

var _known := {}
var _file := ConfigFile.new()
var _now := {}
var _time := 0.0
var _title := UiKit.label("", 19, UiKit.BRASS)
var _text := UiKit.wrap("", 22, UiKit.PAPER, 700)
var _check := UiKit.label("Done", 18, UiKit.GOOD)
var _did := {"hits": 0, "bought": false, "took": {}, "good": 0, "empty": false, "gave": false}


func setup(s: Site, p: Player, w: Worker) -> void:
	site = s
	player = p
	worker = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UiKit.box(0.84, 18.0, 12)
	b.border_width_left = 5
	b.border_color = UiKit.BRASS
	b.content_margin_left = 24
	b.content_margin_right = 24
	add_theme_stylebox_override("panel", b)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	add_child(rows)
	var head := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(_check)
	rows.add_child(head)
	rows.add_child(_text)
	modulate.a = 0.0
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 26)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	if save_path and _file.load(save_path) == OK and _file.has_section("seen"):
		for id in _file.get_section_keys("seen"):
			_known[id] = true
	worker.struck.connect(func(good: bool) -> void:
		_did.hits += 1
		_did.good += int(good))
	worker.fetched.connect(func(m: int) -> void: _did.took[m] = true)
	worker.gave.connect(func() -> void: _did.gave = true)
	worker.empty.connect(func(_m: int) -> void: _did.empty = true)


func bought() -> void:
	_did.bought = true


func forget() -> void:
	_known.clear()
	_now = {}
	_file.clear()
	_did = {"hits": 0, "bought": false, "took": {}, "good": 0, "empty": false, "gave": false}
	if save_path:
		_file.save(save_path)


func current() -> String:
	return _now.get("id", "")


## Der rote Faden in fester Reihenfolge, danach Hinweise je nach Lage
func _next() -> Dictionary:
	var pid := player.pid
	var act := site.act(worker.target) if worker.target >= 0 else -1
	var small := site.plan.kind == Plan.BIRDHOUSE
	var steps: Array[Dictionary] = [
		{"id": "walk", "title": "Welcome to the building site", "text": "Walk with W A S D and look around with the mouse. The glowing %s is your blueprint. Piece by piece you make it real." % ("birdhouse" if small else "house"), "done": func() -> bool: return player.walked > 4.0},
		{"id": "supply", "title": "Supplies", "text": "Each tool uses its own material: the hammer needs stone, the saw needs wood, the screwdriver needs screws. Aim at each pile and hold E. Your bag holds 30 pieces in any mix, about 10 of each is a good start.", "done": func() -> bool: return _did.took.size() >= 3 or site.carried(pid) >= site.capacity(pid)},
		{"id": "hammer", "title": "Hammering: blue parts", "text": ("Go to the birdhouse, press 1 and aim at a blue base stone." if small else "Go to the house, press 1 and aim at a blue foundation stone.") + " Every part needs its own click. Click again when the white ring closes on the blue one, then the blow counts 50 % more.", "done": func() -> bool: return _did.good >= 3 or _did.hits >= 12},
		{"id": "saw", "title": "Sawing: orange parts", "text": ("Hammer all four stones. Then press 2 and aim at the orange post." if small else "Press 2 and aim at an orange floor joist.") + " Press and hold the left mouse button and keep the crosshair on the bright dot while the saw follows the line. The closer you stay, the faster it goes.", "done": func() -> bool: return _any_done(Plan.SAW)},
	]
	if not small:            # die Grundlagen zeigt das Vogelhaus, hier kommen nur noch Dinge, die dort fehlen
		steps.clear()
	for s in steps:
		if not _known.has(s.id):
			return s
	var tips: Array[Dictionary] = [
		{"id": "empty", "when": _did.empty, "title": "Out of material", "text": "One piece lasts for 5 seconds of work. Refill at the supply yard. With Q you put back what you do not need, so you can fill the bag with just one material.", "done": func() -> bool: return Vector2(player.global_position.x, player.global_position.z - World.DEPOT.z).length() < 7.0},
		{"id": "screw", "when": small and _open_count(Plan.SCREW) > 0, "title": "Screwing: violet parts", "text": "Some parts need a second job. Press 3, aim at the violet screws and hold the left mouse button. Let go inside the golden zone: the screw sits at once and the next one starts by itself. Click in its golden zone to keep the streak going.", "done": func() -> bool: return _any_done(Plan.SCREW)},
		{"id": "night", "when": World.is_night(site.clock), "title": "Night on the site", "text": "Blueprints glow in the dark, so you can keep working. The headlamp from the workbench gives you light of your own. In the morning the sun is back." if not site.has(pid, "il") else "Press F to switch your headlamp on and off.", "done": func() -> bool: return _time > 9.0},
		{"id": "bird_walls", "when": small and site.stage == 1, "title": "Next section: walls", "text": "Finished sections unlock the next one. Bright parts can be built now, dim ones wait for something else. Some screws sit on the back, so walk around the birdhouse.", "done": func() -> bool: return site.stage_progress(1).x > 0},
		{"id": "bird_roof", "when": small and site.stage == 2, "title": "Last section: roof", "text": "Two boards, slate on top, then the ridge cap. Keep an eye on the perch when you are done.", "done": func() -> bool: return site.stage_progress(2).x > 0},
		{"id": "walls", "when": not small and site.stage == 1, "title": "Climb what you build", "text": "Your arms reach about 3 metres. Too high? Jump against an edge and keep W and Space pressed to pull yourself up. Watch your step: a fall from more than 2 metres knocks you down for a moment.", "done": func() -> bool: return player.global_position.y > 1.2 or _time > 20.0},
		{"id": "roof", "when": not small and site.stage == 2, "title": "Next section: roof", "text": "Two scaffolds with stairs now stand beside the house. From there you can climb onto the beams and the roof. The railing stops you when you walk, but you can jump over it.", "done": func() -> bool: return player.global_position.y > 1.4 or site.stage_progress(2).x > 8},
		{"id": "glass", "when": not small and (site.carrying(pid) >= 0 or site.plan.parts.any(func(p: Plan.Part) -> bool: return site.is_open(p.id) and site.act(p.id) == Plan.PLACE)), "title": "Glass is fragile", "text": "The frame is ready for its panes. Take one from the glass rack at the supplies with E and carry it over. It fills both hands, so no tools and no climbing. Drop more than 1.2 metres and it breaks. With E you can also set it down for somebody else.", "done": func() -> bool: return worker.use.has("slot") and site.carrying(pid) >= 0 or _time > 25.0},
		{"id": "interior", "when": not small and site.stage == 3, "title": "Last section", "text": "Window, door and table. Watch the floor when the stained glass goes in while the sun is out.", "done": func() -> bool: return _time > 9.0},
		{"id": "wrong", "when": small and act < 0 and worker.other >= 0, "title": "Colour shows the tool", "text": "Blue is for the hammer, orange for the saw, violet for the screwdriver. Switch with 1, 2, 3 or the mouse wheel.", "done": func() -> bool: return worker.target >= 0},
		{"id": "bench", "when": small and site.money >= 30.0, "title": "Your first money", "text": "Work earns money. Spend it at the workbench next to the supplies: better tools, a bigger bag, faster legs. With friends the money is shared, but every upgrade belongs to the player who buys it.", "done": func() -> bool: return _did.bought or _time > 16.0},
	]
	if worker.use.has("mate"):
		tips.push_front({"id": "mate", "when": true, "title": "Share your material", "text": "Look at a teammate and hold E to hand over the material of the tool you are holding. That way one of you can fetch supplies while the others keep building.", "done": func() -> bool: return _did.gave or _time > 12.0})
	for t in tips:
		if t.when and not _known.has(t.id):
			return t
	return {}


func _any_done(act: int) -> bool:
	for p in site.plan.parts:
		for i in p.steps.size():
			if p.steps[i].act == act and site.step(p.id) > i:
				return true
	return false


func _open_count(act: int) -> int:
	var n := 0
	for p in site.plan.parts:
		if site.act(p.id) == act and site.is_open(p.id):
			n += 1
	return n


var _poll := 0.0

func _process(delta: float) -> void:
	if site == null:
		return
	_time += delta
	_poll -= delta
	if not enabled:
		modulate.a = move_toward(modulate.a, 0.0, delta * 4.0)
		return
	if _now.is_empty():
		modulate.a = move_toward(modulate.a, 0.0, delta * 4.0)
		if modulate.a <= 0.0 and _poll <= 0.0:
			_poll = 0.25
			var n := _next()
			if not n.is_empty():
				_now = n
				_time = 0.0
				_title.text = n.title
				_text.text = n.text
				_check.visible = false
				reset_size()
		return
	modulate.a = move_toward(modulate.a, 1.0 if player.active else 0.0, delta * 4.0)
	if _poll <= 0.0:
		_poll = 0.2
		if not _check.visible and _now.done.call():
			_check.visible = true
			_now.at = _time
	if _check.visible and _time > LEAST and _time > _now.at + 1.0:
		_known[_now.id] = true
		if save_path:
			_file.set_value("seen", _now.id, true)
			_file.save(save_path)
		_now = {}
