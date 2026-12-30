extends VBoxContainer
## Seite "Developer Tools" im Menü: alles zum schnellen Ausprobieren auf jeder Baustelle.
## Liegt wie die Testwelt in scripts/dev. Der Ordner fehlt in jedem Release, und main.gd lädt die Seite nur aus dem
## Projektordner. Absichtlich ohne class_name und ohne Netzbefehle: Solange Mitspieler da sind, geht hier nichts.
## Beim ersten Eingriff wird der echte Stand gesichert. Ab dann läuft alles in einer Testkopie mit eigener Datei.
##
## Cutscenes: Ein Knoten "Cutscenes" direkt unter der Hauptszene mit diesen beiden Funktionen reicht, der Rest geht von selbst:
##   func list() -> Array[Dictionary]     je Szene {"id": StringName, "name": String}, nur was auf dieser Baustelle passt
##   func play(id: StringName) -> void    Das Menü ist dann schon zu

const TAG := " (test)"
const REACH := 12.0
const NOTE := "The first change here makes a test copy of this site. Your real site stays as it is."

var game: Node
var instant := false
var endless := false
var fly := false
var still := -1.0                ## angehaltene Uhrzeit, unter 0 läuft sie
var badge := UiKit.label("", 17, UiKit.BRASS)
var _list := VBoxContainer.new()
var _marks := {}                 ## Kennung -> Knopf
var _again := 0.0
var _clock: HSlider


func _ready() -> void:
	var keep: Dictionary = Engine.get_meta("dev", {})          # Baustelle wechseln lädt die Szene neu
	instant = keep.get("instant", false)
	endless = keep.get("endless", false)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 470
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			fill())
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.position.y = 8
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.ui.add_child(badge)


## Nur allein auf einer Baustelle
func allowed() -> bool:
	return game.playing and not game.net.active()


# --- Testkopie ---

## Liste neben den Spielständen: Testkopie -> echte Baustelle
static func _file() -> String:
	return Saves.dir + "_dev.json"


static func _known() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file())) if FileAccess.file_exists(_file()) else null
	return d if d is Dictionary else {}


func is_copy() -> bool:
	return _known().has(game.net.world_id)


## Vor jedem Eingriff: Der echte Stand wird gespeichert und danach nicht mehr angerührt.
## Jede Baustelle hat eine Testkopie, die nächste ersetzt sie. false: hier darf nichts verändert werden
func protect() -> bool:
	if not allowed():
		return false
	var mine: String = game.net.world_id
	if mine == "" or is_copy():              # Vogelhaus und Testwelt werden ohnehin nie gespeichert
		return true
	if not Saves.store(mine, game.net.world_name, game.site, game.net.people):
		game.hud.toast("Saving failed, nothing was changed")
		return false
	var known := _known()
	var copy := (mine + "dev").md5_text()
	known[copy] = mine
	var f := FileAccess.open(_file(), FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(known)):
		game.hud.toast("Saving failed, nothing was changed")
		return false
	f.close()
	game.net.world_id = copy
	game.net.world_name = str(game.net.world_name).left(30 - TAG.length()) + TAG
	game.save()
	game.hud.toast("You are in a test copy now. Your real site is saved")
	return true


func back() -> void:
	var real := str(_known().get(game.net.world_id, ""))
	if allowed() and Saves.read(real):
		game._go({"load": real})


# --- Eingriffe ---

func set_upgrade(id: String, on: bool) -> void:
	if site().has(pid(), id) == on or not protect():
		return
	if on:
		site()._own(pid(), id)
	else:
		_drop(id)
		_settle()


func all_upgrades(on: bool) -> void:
	if not protect():
		return
	for u in Upgrades.LIST:
		if site().has(pid(), u.id) != on:
			if on:
				site()._own(pid(), u.id)
			else:
				_drop(u.id)
	_settle()


func _drop(id: String) -> void:
	if site().shared.erase(id):
		site().gold = maxi(0, site().gold - int(id == "eg"))
	site().players[pid()].up.erase(id)


## Nach dem Abschalten stimmen Werkzeuge, Licht, Werkbank, Robos und Geräte wieder.
func _settle() -> void:
	site().field._roster = 0.0
	site().player_changed.emit(pid())
	site().field.changed.emit()
	game._light()
	game._grow_bench()
	game.gear.reset()
	if game.gadgets.current not in game.gadgets.choices():
		game.gadgets.current = ""


func finish_part(id: int) -> void:
	if not site().is_open(id) or not protect():
		return
	site().done[id] = site().plan.parts[id].total()
	site().turned.erase(id)
	site()._hands.erase(id)
	site().part_changed.emit(id)
	site().part_done.emit(id)
	site()._check_stage()


func finish_section() -> void:
	if site().finished() or not protect():
		return
	var now := site().stage
	for p in site().plan.parts:
		if p.stage == now:
			site().done[p.id] = p.total()
			site().turned.erase(p.id)
	for v: PartView in game.views:
		v.refresh()
	game._on_glass()
	site().field.raise_loose()
	site()._check_stage()


## Anfang eines Abschnitts, auch rückwärts. Dafür wird die Kopie neu geladen, so stimmen Gerüst und Umgebung.
func go_to(stage: int) -> void:
	if game.net.world_id == "" or not protect():
		return
	for p in site().plan.parts:
		site().done[p.id] = p.total() if p.stage < stage else 0.0
	site().turned.clear()
	site().unpack_panes([])
	site().stage = stage
	game._go({"load": game.net.world_id})


func add_nuts(n: float) -> void:
	if protect():
		site().money = maxf(0.0, site().money + n)
		site().money_changed.emit(site().money)


func fill_bag() -> void:
	if not protect():
		return
	_top_up()


func _top_up() -> void:
	var me: Dictionary = site().players[pid()]
	var each := maxi(1, site().capacity(pid()) / 3)
	for m in 3:
		me.bag[m] = maxi(me.bag[m], each)
	site().player_changed.emit(pid())


func set_clock(hours: float) -> void:
	if protect():
		site().skip = 0.0
		site().clock = clampf(hours / 24.0, 0.0, 0.9999)
		if still >= 0.0:
			still = site().clock


func set_fly(on: bool) -> void:
	if on and not protect():
		return
	fly = on
	var p: Player = game.player
	p.velocity = Vector3.ZERO
	p._top = p.global_position.y
	p.set_physics_process(not on)


func set_mode(what: String, on: bool) -> void:
	if on and not protect():
		return
	set(what, on)
	Engine.set_meta("dev", {"instant": instant, "endless": endless})


func scenes() -> Node:
	return game.get_node_or_null("Cutscenes")


func play(id: StringName) -> void:
	if allowed() and scenes():
		game.menu.closed.emit()
		scenes().play(id)


# --- Laufend ---

func site() -> Site:
	return game.site


func pid() -> int:
	return game.player.pid


func _physics_process(delta: float) -> void:
	if not allowed():
		if fly:
			set_fly(false)
		badge.text = ""
		return
	var on := PackedStringArray()
	if is_copy():
		on.append("Test copy")
	for q: Array in [["Instant build", instant], ["Endless material", endless], ["Flying", fly], ["Time stopped", still >= 0.0]]:
		if q[1]:
			on.append(q[0])
	badge.text = "   •   ".join(on)
	# Die Schalter gelten auch nach einem Wechsel weiter, aber nie auf einer echten Baustelle.
	var safe: bool = game.net.world_id == "" or is_copy()
	if still >= 0.0 and safe:
		site().clock = still
	if endless and safe:
		var me: Dictionary = site().players[pid()]
		if mini(me.bag[0], mini(me.bag[1], me.bag[2])) < 5:
			_top_up()
	if fly:
		_soar(delta)
	_again -= delta
	if instant and safe and _again <= 0.0 and game.worker.held and game.player.can_act():
		var id := aimed()
		if id >= 0:
			_again = 0.12
			finish_part(id)


## Offenes Bauteil unter dem Fadenkreuz, egal welches Werkzeug es braucht
func aimed() -> int:
	var hit: Dictionary = game.worker._ray(1 | (2 << Plan.HAMMER) | (2 << Plan.SAW) | (2 << Plan.SCREW) | (2 << Plan.PLACE) | (2 << Plan.WELD), REACH)
	if hit and hit.collider.has_meta("part") and site().is_open(hit.collider.get_meta("part")):
		return hit.collider.get_meta("part")
	return -1


func _soar(delta: float) -> void:
	var p: Player = game.player
	if not p.can_act():
		return
	var way := p.cam.global_basis * Vector3(float(Keys.down("right")) - float(Keys.down("left")), 0, float(Keys.down("back")) - float(Keys.down("forward")))
	way.y += float(Keys.down("jump")) - float(Keys.down("down"))
	p.global_position += way.limit_length(1.0) * (24.0 if Keys.down("sprint") else 8.0) * delta
	p.global_position.y = maxf(p.global_position.y, -1.0)
	p._top = p.global_position.y


# --- Seite ---

func fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_marks.clear()
	if not allowed():
		_text("Close the site for friends first. These tools only work alone." if game.playing else "Open one of your building sites first.")
		return
	if is_copy():
		_text("This is a test copy. Nothing you do here changes your real site.")
		if Saves.read(str(_known()[game.net.world_id])):
			_buttons("Real site", [["Go back to it", back]])
	else:
		_text(NOTE if game.net.world_id else "Nothing on this site is saved.")

	_head("Building")
	_switch("Instant build", instant, func(on: bool) -> void: set_mode("instant", on))
	_text("Hold the left mouse button on any part, up to %d m away. No tool or material needed." % int(REACH))
	_buttons("This section", [["Finish it now", finish_section]])
	if game.net.world_id:
		var stages := []
		for i in site().plan.stages.size():
			stages.append([site().plan.stages[i], go_to.bind(i)])
		stages.append(["Everything finished", go_to.bind(site().plan.stages.size())])
		_buttons("Jump to the start of", stages)

	_head("Supplies")
	_buttons("Nuts", [["+1,000", add_nuts.bind(1000.0)], ["+100,000", add_nuts.bind(100000.0)], ["Set to 0", add_nuts.bind(-INF)]])
	_switch("Endless material", endless, func(on: bool) -> void: set_mode("endless", on))
	_buttons("Bag", [["Fill it up", fill_bag]])

	_head("World")
	_clock = HSlider.new()
	_clock.max_value = 24.0
	_clock.step = 0.25
	_clock.value = site().clock * 24.0
	_clock.focus_mode = Control.FOCUS_NONE
	_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := Menu.row(_time(site().clock), _clock)
	_clock.value_changed.connect(func(v: float) -> void:
		set_clock(v)
		(row.get_child(0) as Label).text = _time(site().clock))
	_list.add_child(row)
	_switch("Stop the time", still >= 0.0, func(on: bool) -> void:
		if not on or protect():
			still = site().clock if on else -1.0)
	_switch("Fly through everything", fly, set_fly)
	_text("Flying: %s up, %s down, %s faster." % [Keys.label("jump"), Keys.label("down"), Keys.label("sprint")])

	_head("Cutscenes")
	var all: Array = scenes().list() if scenes() else []
	if all.is_empty():
		_text("There are no cutscenes for this site yet.")
	else:
		_buttons("Play", all.map(func(q: Dictionary) -> Array: return [q.name, play.bind(q.id)]))

	_head("Upgrades")
	_buttons("All upgrades", [["All on", all_upgrades.bind(true)], ["All off", all_upgrades.bind(false)]])
	var group := ""
	var grid: GridContainer
	for g: String in Upgrades.GROUPS:
		for u in Upgrades.LIST:
			if u.group != g:
				continue
			if group != g:
				group = g
				_list.add_child(UiKit.label(g, 18, UiKit.BRASS))
				grid = GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 8)
				_list.add_child(grid)
			var b := UiKit.button("", 16)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = u.text if "{" not in u.text else Keys.text(u.text)
			b.pressed.connect(func() -> void:
				set_upgrade(u.id, not site().has(pid(), u.id))
				_paint())
			_marks[u.id] = b
			grid.add_child(b)
	_paint()


func _paint() -> void:
	for id: String in _marks:
		var on := site().has(pid(), id)
		_marks[id].text = "%s   %s" % ["ON" if on else "off", Upgrades.find(id).name]
		_marks[id].add_theme_color_override("font_color", UiKit.GOOD if on else UiKit.MUTED)


static func _time(clock: float) -> String:
	var m := int(clock * 1440.0)
	return "Time of day   %02d:%02d" % [m / 60, m % 60]


func _head(text: String) -> void:
	_list.add_child(UiKit.sign_label(text, 22, UiKit.BRASS))


func _text(text: String) -> void:
	_list.add_child(UiKit.wrap(text, 16, UiKit.MUTED, 640))


func _switch(text: String, on: bool, what: Callable) -> void:
	var b := UiKit.button("On" if on else "Off", 18)
	var now := [on]
	b.pressed.connect(func() -> void:
		what.call(not now[0])
		fill.call_deferred())
	_list.add_child(Menu.row(text, b))


func _buttons(text: String, all: Array) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	for q: Array in all:
		var b := UiKit.button(q[0], 17)
		b.pressed.connect(func() -> void:
			q[1].call()
			if is_inside_tree():
				fill.call_deferred())
		flow.add_child(b)
	_list.add_child(Menu.row(text, flow))
