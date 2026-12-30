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
var _title := UiKit.sign_label("", 21, UiKit.BRASS)
var _text := UiKit.wrap("", 21, UiKit.PAPER, 590)
var _check := UiKit.label("Done", 18, UiKit.GOOD)
var _did := {"hits": 0, "bought": false, "took": {}, "good": 0, "empty": false, "out": 0, "gave": false, "lamp": 0, "radio": 0.0}
var _lit := false


func setup(s: Site, p: Player, w: Worker) -> void:
	site = s
	player = p
	worker = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UiKit.box(0.84, 18.0, 12)
	b.accent = UiKit.BRASS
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
	worker.empty.connect(func(m: int) -> void:
		_did.empty = true
		_did.out = m)


var _up := 0.0

## Platz lassen für das, was unter der Tafel steht
func lift(by: float) -> void:
	if by != _up:
		offset_top += _up - by
		offset_bottom += _up - by
		_up = by


func bought() -> void:
	_did.bought = true


func forget() -> void:
	_known.clear()
	_now = {}
	_file.clear()
	_did = {"hits": 0, "bought": false, "took": {}, "good": 0, "empty": false, "out": 0, "gave": false, "lamp": 0, "radio": 0.0}
	if save_path:
		_file.save(save_path)


func current() -> String:
	return _now.get("id", "")


## Beim Schritt mit der Stirnlampe wird es kurz Nacht.
func dark() -> bool:
	return enabled and current() == "lamp" and not _check.visible


## Der rote Faden in fester Reihenfolge, danach Hinweise je nach Lage
func _next() -> Dictionary:
	var pid := player.pid
	var act := site.act(worker.target) if worker.target >= 0 else -1
	var small := site.plan.kind == Plan.BIRDHOUSE
	var house := func() -> Array: return [_place("Birdhouse" if small else "House", site.plan.center, 1.3 if small else 4.6)]
	var steps: Array[Dictionary] = [
		{"id": "walk", "title": "Welcome to the building site", "text": "Walk with {forward} {left} {back} {right} and look around with the mouse. See the glowing hologram inside the light ring? That is your blueprint for a birdhouse. Piece by piece you make it real.", "at": house, "done": func() -> bool: return player.walked > 4.0},
		{"id": "supply", "title": "Supplies", "text": "Each tool uses its own material: the hammer needs stone, the saw needs wood, the screwdriver needs screws. Go to each pile with a light ring, aim at it and hold the left mouse button. About 10 of each is a good start. The right mouse button puts material back.", "at": _missing_piles, "done": func() -> bool: return _did.took.size() >= 3},
		{"id": "hammer", "title": "Hammering: blue parts", "text": "Go back to the glowing hologram in the light ring, that is where the birdhouse will stand. Press {hammer} and aim at one of the blue stones at its foot. Every part needs its own click. Click again when the white ring closes on the blue one, then the blow counts 50% more.", "at": house, "done": func() -> bool: return _did.good >= 3 or _did.hits >= 12},
		{"id": "saw", "title": "Sawing: orange parts", "text": "Hammer all four stones. Then press {saw} and aim at the orange post in the middle of the hologram. Press and hold the left mouse button and keep the crosshair on the bright dot while the saw follows the line. The closer you stay, the faster it goes.", "at": house, "done": func() -> bool: return _any_done(Plan.SAW)},
	]
	var house_only := site.plan.kind == Plan.HOUSE
	var station := site.plan.kind == Plan.STATION
	if not small:            # die Grundlagen zeigt das Vogelhaus, hier kommen nur noch Dinge, die dort fehlen
		steps.clear()
	for s in steps:
		if not _known.has(s.id):
			return s
	var tips: Array[Dictionary] = [
		{"id": "empty", "when": _did.empty, "title": "Out of material", "text": "You have no %s left. Get more at the light ring: aim at the pile and hold the left mouse button. With the right one you put back what you do not need." % Yard.NAMES[_did.out].to_lower(), "at": func() -> Array: return [_spot(_did.out)], "done": func() -> bool: return site.supplied(pid, _did.out)},
		{"id": "screw", "when": small and _open_count(Plan.SCREW) > 0, "title": "Screwing: violet parts", "text": "Some parts need a second job. Press {screw}, aim at the violet screws and hold the left mouse button. Let go inside the golden zone: the screw sits at once and the next one starts by itself. Click in its golden zone to keep the streak going.", "at": house, "done": func() -> bool: return _any_done(Plan.SCREW)},
		{"id": "night", "when": not small and World.is_night(site.clock), "title": "Night on the site", "text": "Press {lamp} to switch your headlamp on and off. Blueprints glow in the dark, and in the morning the sun is back.", "done": func() -> bool: return _time > 9.0},
		{"id": "bird_walls", "when": small and site.stage == 1, "title": "Next section: walls", "text": "Finished sections unlock the next one. Bright parts can be built now, dim ones wait for something else. Some screws sit on the back, so walk around the birdhouse.", "done": func() -> bool: return site.stage_progress(1).x > 0},
		{"id": "lamp", "when": small and site.stage >= 1, "title": "Your headlamp", "text": "It gets dark on the building site at night. Press {lamp} to switch your headlamp on, and press {lamp} again to switch it off.", "yields": true, "done": func() -> bool: return _did.lamp >= 2 or _time > 45.0},
		{"id": "radio", "when": small and site.stage >= 1 and _known.has("lamp"), "title": "Your walkie-talkie", "text": "Hold {radio} to raise your walkie-talkie. When you build with friends, everybody hears you like this across the whole site, even with the microphone switched off. Otherwise you talk with {mic}, and only players near you hear it.", "yields": true, "done": func() -> bool: return _did.radio > 0.5 or _time > 45.0},
		{"id": "bird_roof", "when": small and site.stage == 2, "title": "Last section: roof", "text": "Two boards, slate on top, then the ridge cap. Keep an eye on the perch when you are done.", "done": func() -> bool: return site.stage_progress(2).x > 0},
		{"id": "station", "when": station and site.stage == 0, "title": "Track 1 comes first", "text": "Lay ballast, then sleepers, then the track sections: each one is a beam from the steel rack. Start at the light ring. As soon as the whole track is down, your handcar rolls out.", "at": func() -> Array: return [_place("Start of the track", Station.TO * Vector3(10.0, 0, Station.TRACKS[0]), 2.2)], "done": func() -> bool: return site.stage_progress(0).x > 3 or site.stage > 0},
		{"id": "handcar", "when": station and site.field.has_car(), "title": "The handcar", "text": "Step on it and press {use} at the lever, then it runs to the other end of the track. Press {use} again to turn around. The box in front holds 180 pieces, load it with the right mouse button. It stays until the platform next to it is finished.", "done": func() -> bool: return worker.use.has("lift") and _time > 4.0 or _time > 25.0},
		{"id": "platforms", "when": station and site.stage == 1, "title": "Platforms 1 and 2", "text": "Edge stones come first, paving in between. Railing, roofs and benches show up as soon as you can build them. The steps in the light ring lead up to platform 1. Fill the handcar at the start of the track and park it where you work.", "at": func() -> Array: return [_place("Steps", Station.TO * Vector3(14, 0, -0.9), 1.6)], "done": func() -> bool: return _time > 16.0},
		{"id": "building", "when": station and site.stage == 2, "title": "Station building", "text": "The big one: thick stone walls, tall windows and a roof of oak boards. A scaffold with three decks goes all the way around, the stairs in the light ring lead up. A goods lift from the workbench saves you the climb. The scaffold disappears when the roof is finished.", "at": func() -> Array: return [_place("Stairs", Station.TO * Vector3(1.6, 0, -3.95), 1.0)], "done": func() -> bool: return player.global_position.y > 2.6 or site.stage_progress(2).x > 12},
		{"id": "station_tracks", "when": station and site.stage == 3, "title": "Tracks 2, 3 and 4", "text": "Three more tracks, built just like the first one. Every finished track beside a finished platform lets one more train in, so more decorations arrive at the same time. You can already order them at the green placeholders inside.", "at": func() -> Array: return [_place("Tracks", Station.TO * Vector3(10.0, 0, Station.TRACKS[1]), 2.2)], "done": func() -> bool: return _time > 16.0},
		{"id": "station_platform", "when": station and site.stage == 4, "title": "Platform 3", "text": "The last platform. A handcar waits on track 4 until it is finished: fill it at the start of the track and park it where you work.", "at": func() -> Array: return [_place("Platform 3", Station.TO * Vector3(9.5, 0, 31), 2.0)], "done": func() -> bool: return _time > 14.0},
		{"id": "station_steel", "when": station and site.stage == Station.STEEL, "title": "Steel roof", "text": "The scaffold is back, and small stairs lead up to the platform roofs. Screw steel rails onto the boards, one beam from the rack for each. Then lay the steel plates on top and weld every joint, from the eaves up to the ridge. The welding set stands on each plate. The crane from the workbench can lift steel up here.", "at": func() -> Array: return [_spot("steel"), _place("Stairs", Station.TO * Vector3(1.6, 0, -3.95), 1.0)], "done": func() -> bool: return site.stage_progress(Station.STEEL).x > 2},
		{"id": "station_interior", "when": station and site.stage == Interior.STAGE, "title": "Inside the station", "text": "The last section, the rooms: a main hall with a clock, a waiting room with a café and a ticket office. Everything is within reach from the floor. Glass for the ticket windows waits in the rack.", "at": func() -> Array: return [_place("Main hall", Station.TO * Vector3(-2.6, 0, 17), 1.6)], "done": func() -> bool: return site.stage_progress(Interior.STAGE).x > 8},
		{"id": "walls", "when": house_only and site.stage == 1, "title": "Climb what you build", "text": "Your arms reach about 3 metres. Too high? Jump against an edge and keep {forward} and {jump} pressed to pull yourself up. Watch your step: a fall from more than 2 metres knocks you down for a moment.", "done": func() -> bool: return player.global_position.y > 1.2 or _time > 20.0},
		{"id": "roof", "when": house_only and site.stage == 2, "title": "Next section: roof", "text": "Two scaffolds with stairs now stand beside the house. Take the stairs in the light rings, then climb onto the beams and the roof. The railing stops you when you walk, but you can jump over it. The scaffolds disappear when the roof is finished.", "at": func() -> Array: return [_place("Stairs", Vector3(-3.67, 0, 6.1), 0.8), _place("Stairs ", Vector3(3.67, 0, 6.1), 0.8)], "done": func() -> bool: return player.global_position.y > 1.4 or site.stage_progress(2).x > 8},
		{"id": "glass", "when": not small and (site.holds(pid) == Site.GLASS or _to_fit(true) != null), "title": "Glass is fragile", "text": "The frame is ready for its panes. Take one from the glass rack in the light ring with the left mouse button, carry it to the frame and click again. The right mouse button puts it down. It fills both hands, so no tools and no climbing. It breaks if it falls more than 1.2 metres.", "at": _glass_way, "yields": true, "done": func() -> bool: return worker.use.has("slot") and site.carrying(pid) >= 0 or _any_done(Plan.PLACE)},
		{"id": "weld", "when": not small and enabled and _open_count(Plan.WELD) > 0, "title": "Welding: red lines", "text": "The piece sits right, now weld it on. Pick up the welding set next to it with {use}. Hold the left mouse button and follow the red line with the crosshair. Stay at the glowing tip and you are faster.", "at": _weld_way, "yields": true, "done": func() -> bool: return _any_done(Plan.WELD)},
		{"id": "steel", "when": house_only and (site.holds(pid) > Site.GLASS or _to_fit(false) != null), "title": "Steel carport", "text": "The house gets a small carport made of steel. Take a beam from the steel rack in the light ring with the left mouse button, carry it to the glowing hologram next to the house and click again. The right mouse button puts it down. Steel is heavy but never breaks.", "at": _steel_way, "yields": true, "done": func() -> bool: return worker.use.has("slot") and site.holds(pid) > Site.GLASS or _steel_open(Plan.HAMMER) or _any_done(Plan.WELD)},
		{"id": "post", "when": not small and _steel_open(Plan.HAMMER), "title": "Drive the post in", "text": "The post stands, but it is still loose. Press {hammer} and hit it with the hammer until it sits firmly in the ground. That needs no stone. The beams and roof plates are welded on top later.", "at": _post_way, "yields": true, "done": func() -> bool: return site.plan.parts.any(func(p: Plan.Part) -> bool: return p.label == "Steel post" and site.is_done(p.id))},
		{"id": "deco", "when": station and site.field.freight.open(), "title": "Decorations by train", "text": "Every green outline in the station is a place for a decoration. Look at one, choose with the mouse wheel and order it with [{use}]. A train brings it to platform 1 and waits until somebody takes it off the wagon.", "done": func() -> bool: return not site.field.freight.pieces.is_empty()},
		{"id": "interior", "when": house_only and site.stage == 3, "title": "Inside the house", "text": "Window, door and table. Watch the floor when the stained glass goes in while the sun is out.", "done": func() -> bool: return _time > 9.0},
		{"id": "wrong", "when": small and act < 0 and worker.other >= 0, "title": "Colour shows the tool", "text": "Blue is for the hammer, orange for the saw, violet for the screwdriver. Switch with {hammer}, {saw}, {screw} or the mouse wheel.", "done": func() -> bool: return worker.target >= 0},
		{"id": "bench", "when": small and site.money >= 30.0, "title": "Your first upgrade", "text": "Building earns you nuts, the money on this site. Go to the workbench in the light ring and press {use}. There you buy better tools, a bigger bag or faster legs. Try the Work shoes under Moving, they cost 30 nuts.", "at": func() -> Array: return [_spot("bench")], "yields": true, "done": func() -> bool: return _did.bought},
	]
	if worker.use.has("mate"):
		tips.push_front({"id": "mate", "when": true, "title": "Share your material", "text": "Look at a teammate and hold the right mouse button to hand over the material of the tool you are holding. That way one of you can fetch supplies while the others keep building.", "done": func() -> bool: return _did.gave or _time > 12.0})
	for t in tips:
		if t.when and not _known.has(t.id):
			return t
	return {}


## Orte, die der gezeigte Text meint: {name, at, r}
func places() -> Array:
	if not enabled or site == null or _now.is_empty() or _check.visible or not _now.has("at"):
		return []
	return _now.at.call()


static func _place(title: String, at: Vector3, r: float) -> Dictionary:
	return {"name": title, "at": at, "r": r}


static func _spot(key: Variant) -> Dictionary:
	var q: Array = Yard.SPOTS[key]
	return _place(q[0], World.DEPOT + q[1], q[2])


## Ein Haufen leuchtet, bis man dort etwas genommen hat.
func _missing_piles() -> Array:
	return [0, 1, 2].filter(func(m: int) -> bool: return not _did.took.has(m)).map(_spot)


## Erst zum Gestell, mit der Scheibe dann zum Rahmen
func _glass_way() -> Array:
	if site.carrying(player.pid) < 0:
		return [_spot("rack")]
	var p := _to_fit(true)
	if p == null:
		return []
	var at := p.xform.origin
	return [_place("Frame", Vector3(at.x, 0.36 if absf(at.x) < 2.6 and absf(at.z) < 3.1 else 0.0, at.z), 0.8)]


## Offenes Teil, in das Glas gehört, sonst eines für Stahl
func _to_fit(glass: bool) -> Plan.Part:
	for p in site.plan.parts:
		if (p.piece() == Site.GLASS) == glass and site.act(p.id) == Plan.PLACE and site.is_open(p.id):
			return p
	return null


func _steel_way() -> Array:
	if site.carrying(player.pid) < 0:
		return [_spot("steel")]
	return [_place("Carport", Plan.CARPORT, 2.0)]


func _steel_open(act: int) -> bool:
	return site.plan.parts.any(func(p: Plan.Part) -> bool: return p.material == &"steel" and site.act(p.id) == act and site.is_open(p.id))


func _post_way() -> Array:
	for p in site.plan.parts:
		if p.material == &"steel" and site.act(p.id) == Plan.HAMMER and site.is_open(p.id):
			return [_place("Post", p.xform.origin * Vector3(1, 0, 1), 0.8)]
	return []


func _weld_way() -> Array:
	for p in site.plan.parts:
		if site.act(p.id) == Plan.WELD and site.is_open(p.id):
			return [_place("Welding", p.xform.origin * Vector3(1, 0, 1), 1.0)]
	return []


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
	if player.lamp.visible != _lit:
		_lit = player.lamp.visible
		_did.lamp += 1
	_did.radio += delta if player.on_air else 0.0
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
				_did.lamp = 0          # hier zählt nur, was ab jetzt geschieht
				_did.radio = 0.0
				_title.text = n.title
				_text.text = Keys.text(n.text)
				_check.visible = false
				reset_size()
		return
	modulate.a = move_toward(modulate.a, 1.0 if player.active else 0.0, delta * 4.0)
	if _poll <= 0.0:
		_poll = 0.2
		if not _check.visible and _now.get("yields", false):      # wartet im Hintergrund, solange etwas anderes wichtiger ist
			var n := _next()
			if not n.is_empty() and n.id != _now.id:
				_now = {}
				return
		if not _check.visible and _now.done.call():
			_check.visible = true
			_now.since = _time
	if _check.visible and _time > LEAST and _time > _now.since + 1.0:
		_known[_now.id] = true
		if save_path:
			_file.set_value("seen", _now.id, true)
			_file.save(save_path)
		_now = {}
