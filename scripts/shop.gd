class_name Shop
extends PanelContainer
## Fenster der Werkbank: Upgrades kaufen und nachlesen, was Werkzeuge und Material tun.

signal closed
signal bought(id: String)

const HANDBOOK := [
	["Hammer", 0, "For blocks, wall panels and slate. Uses stone. Click in rhythm: a blow in the right moment counts 50 % more. Holding the button hits steadily, but without the bonus."],
	["Saw", 1, "For beams, floorboards and planks. Uses wood. Hold the button and follow the bright dot with the crosshair. Staying close saws up to 50 % faster."],
	["Screwdriver", 2, "For brackets, boards and glass. Uses screws. Hold to turn, let go in the golden zone: the screw sits at once and the next one starts by itself. Click or let go in its golden zone to keep the streak going. Miss it and you have to press again for every screw."],
	["Material", -1, "One piece lasts for 5 seconds of work, no matter how good the tool is. Better tools get more done with each piece. Supplies are free and never run out, the price is the walk."],
	["Glass", 3, "Panes come from the glass rack, one at a time. Carrying one fills both hands. Take it to the frame and press E, then screw it in. It breaks if you drop more than 1.2 metres. You can set panes down for later, up to 20 at once."],
	["Gadgets", -1, "Crates, lamps, the grappling hook and other devices share one slot. Press B to choose one and G to use it. At crates and at the wheelbarrow, hold E to take material for the tool in your hand and Q to put it in. While you push the wheelbarrow, E at a supply pile loads it directly."],
	["Blueprint map", -1, "Press M on flat ground to roll it out, press M again or walk away to pack it up. Coloured parts can be worked on now, the colour shows the tool. Pale parts are finished."],
	["Jetpack", -1, "Jump, let go of Space, then press and hold it again. The tank refills on the ground. With hover jets you stay in the air when you let go, and Ctrl brings you down. Shift gives a push forward with the afterburner."],
	["Robots", -1, "Every robot does one job and belongs to the player who bought it. It fetches its own material, stays out of the way of parts you are working on and earns for the shared purse. Without climbing feet it only reaches what can be done from the ground or the floor."],
	["Talking", -1, "Press V to switch your microphone on or off. Players near you hear you. With a walkie-talkie, hold X and everybody else who has one hears you across the whole site."],
	["Shoving", -1, "Hold the hammer, stand close to a teammate and click: a harmless shove. It only works when you are not aiming at a part. The sniper rifle does the same from far away. Falling after a shove never hurts, and carried glass stays whole. The host can switch all of this off with Peaceful in the menu."],
	["Money", -1, "Later sections pay better: €0.70 for each point of work on the first one, then €1.60, €3.50 and €7. In multiplayer all players earn into one shared purse. Most upgrades belong to the player who buys them, those marked \"for everybody\" work for the whole team. You can not do anything wrong: missed timing only costs the bonus."],
]

var site: Site
var pid := 1
var _money := UiKit.title("", 38)
var _rank := UiKit.label("", 16, UiKit.MUTED)      ## Ausbaustufe der Werkbank
var crew: Array = []             ## wer gerade mitbaut, für den Durchschnitt
var _list := VBoxContainer.new()
var _book := VBoxContainer.new()
var _side := VBoxContainer.new()
var _group := "Tools"           ## offener Bereich, "" ist das Handbuch
var _scroll := ScrollContainer.new()


func setup(s: Site, p: int) -> void:
	site = s
	pid = p
	visible = false
	add_theme_stylebox_override("panel", UiKit.box(0.94, 26.0, 14))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	add_child(rows)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	rows.add_child(head)
	var title := UiKit.title("Workbench", 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_rank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_rank)
	head.add_child(_money)
	var x := UiKit.button("Close  [E]", 17)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.pressed.connect(func() -> void: closed.emit())
	head.add_child(x)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 22)
	rows.add_child(halves)
	_side.custom_minimum_size.x = 230
	_side.add_theme_constant_override("separation", 8)
	halves.add_child(_side)
	_scroll.custom_minimum_size = Vector2(760, 540)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	halves.add_child(_scroll)
	var both := VBoxContainer.new()
	both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(both)
	_list.add_theme_constant_override("separation", 7)
	_book.add_theme_constant_override("separation", 16)
	both.add_child(_list)
	both.add_child(_book)
	for h in HANDBOOK:
		var v := VBoxContainer.new()
		v.add_child(UiKit.sign_label(h[0], 24, Mats.TONES[h[1]].lerp(Color.WHITE, 0.25) if h[1] >= 0 else UiKit.BRASS))
		v.add_child(UiKit.wrap(h[2], 19, UiKit.PAPER, 730))
		_book.add_child(v)
	site.money_changed.connect(func(_m: float) -> void:
		if visible:
			_later())
	site.player_changed.connect(func(who: int) -> void:
		if visible and who == pid:
			_later())


func open() -> void:
	visible = true
	_show_tab(_group != "")


func _show_tab(shop: bool) -> void:
	_show_group((_group if _group else "Tools") if shop else "")


func _show_group(group: String) -> void:
	_group = group
	_list.visible = group != ""
	_book.visible = group == ""
	_scroll.scroll_vertical = 0
	_fill()


var _waiting := false


## Mehrere Änderungen im selben Bild füllen das Fenster nur einmal neu.
func _later() -> void:
	if not _waiting:
		_waiting = true
		_fill.call_deferred()


## Bereiche mit "gekauft / gesamt". Ein Punkt zeigt, dass dort gerade etwas bezahlbar ist.
func _fill_side() -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	for g: String in Upgrades.GROUPS:
		var all := 0
		var owned := 0
		var ready := false
		for u in Upgrades.LIST:
			if u.group == g:
				all += 1
				owned += int(site.has(pid, u.id))
				ready = ready or site.can_buy(pid, u.id)
		_side_button(g, "%d / %d" % [owned, all], ready, g)
	_side.add_child(HSeparator.new())
	_side_button("Handbook", "", false, "")


func _side_button(text: String, count: String, ready: bool, group: String) -> void:
	var b := UiKit.button(text, 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 46
	if group == _group:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
		b.add_theme_color_override("font_color", UiKit.BRASS)
	var l := UiKit.label(("●  " if ready else "") + count, 15, UiKit.BRASS if ready else UiKit.MUTED)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_right = -14
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	b.pressed.connect(_show_group.bind(group))
	_side.add_child(b)


## Was sich für diesen Spieler gerade ändert, mit echten Zahlen
func _effect(id: String) -> String:
	match id:
		"h5", "s5", "d5":
			var act := "hsd".find(id[0])
			return "%s → %s points of work per second%s." % [Site.RATE[act][3], Site.RATE[act][4], ", several screws at once" if act == Plan.SCREW else ""]
		"eg":
			return "%s You have it %d times." % [Upgrades.find(id).text, site.players[pid].gold]
		"h2", "h3", "h4", "s2", "s3", "s4", "d2", "d3", "d4":
			var act := "hsd".find(id[0])
			var t := int(id[1]) - 1
			return "%s → %s points of work per second, with the same material." % [Site.RATE[act][t - 1], Site.RATE[act][t]]
		"m0":
			return "Walking speed %.1f → %.1f m/s." % [Player.WALK, Player.WALK * 1.1]
		"m1":
			return "Hold Shift to run, 50 % faster than walking."
		"is":
			return "Press C: open spots for your current tool light up within 10 m, even through walls."
		"il":
			return "Press F to switch it on. A warm beam follows your view."
	return Upgrades.find(id).text


func _fill() -> void:
	_waiting = false
	_money.text = UiKit.euro(site.money)
	_rank.text = Bench.status(site, crew if crew else [pid])
	_fill_side()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if _group:
		_list.add_child(UiKit.label(Upgrades.GROUPS[_group], 18, UiKit.MUTED))
	var sub := ""
	for u in Upgrades.LIST:
		if u.group != _group:
			continue
		if u.sub != sub:
			sub = u.sub
			_list.add_child(UiKit.sign_label(sub, 19, UiKit.BRASS))
		var pc := PanelContainer.new()
		var owned := site.has(pid, u.id)
		pc.add_theme_stylebox_override("panel", UiKit.card(owned))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		pc.add_child(line)
		var kind: int = Hud.ACTION.find(u.sub) if str(u.id).right(1).is_valid_int() else -1
		if kind >= 0:           # das Werkzeug selbst als Bild
			var icon := ModelIcon.new(Vector2(104, 58))
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon.show_tool(kind, int(str(u.id).right(1)) - 1)
			line.add_child(icon)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_line := HBoxContainer.new()
		name_line.add_theme_constant_override("separation", 12)
		name_line.add_child(UiKit.label(u.name, 21))
		if u.get("shared", false):
			var all := UiKit.label("for everybody", 15, UiKit.GOOD)
			all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name_line.add_child(all)
		texts.add_child(name_line)
		texts.add_child(UiKit.wrap(_effect(u.id), 17, UiKit.MUTED, 510 if kind < 0 else 390))
		line.add_child(texts)
		var buy := UiKit.button("", 19)
		buy.custom_minimum_size.x = 170
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var again: bool = u.id == "eg"
		var missing := ""
		for n: String in u.need:
			if not site.has(pid, n):
				missing = Upgrades.find(n).name
		if owned and not again:
			buy.text = "Owned"
			buy.disabled = true
		elif missing:
			buy.text = "Needs %s" % missing
			buy.add_theme_font_size_override("font_size", 15)
			buy.disabled = true
		else:
			buy.text = UiKit.euro(site.price(pid, u.id))
			buy.disabled = not site.can_buy(pid, u.id)
			if not buy.disabled:
				UiKit.primary(buy)
		buy.pressed.connect(_buy.bind(u.id))
		line.add_child(buy)
		_list.add_child(pc)


func _buy(id: String) -> void:
	if site.buy(pid, id):
		bought.emit(id)
		_fill()
