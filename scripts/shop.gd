class_name Shop
extends PanelContainer
## Fenster der Werkbank: Upgrades kaufen und nachlesen, was Werkzeuge und Material tun.

signal closed
signal bought(id: String)

const HANDBOOK := [
	["Hammer", 0, "For blocks, wall panels and slate. Uses stone. Click in rhythm: a blow in the right moment counts 50% more. Holding the button hits steadily, but without the bonus."],
	["Saw", 1, "For beams, floorboards and planks. Uses wood. Hold the button and follow the bright dot with the crosshair. Staying close saws up to 50% faster."],
	["Screwdriver", 2, "For brackets, boards and glass. Uses screws. Hold to turn, let go in the golden zone: the screw sits at once and the next one starts by itself. Click or let go in its golden zone to keep the streak going. Miss it and you have to press again for every screw."],
	["Material", -1, "The hammer uses stone, the saw uses wood and the screwdriver uses screws. Sawing a part that is already in place is free. Supplies cost nothing and never run out, you only have to fetch them. With better tools you need fewer trips."],
	["Glass", 3, "Panes come from the glass rack, one at a time. Carrying one fills both hands. The left mouse button takes a pane and fits it into the frame, the right one puts it down. Then screw it in. It breaks if you drop more than 1.2 metres. You can set panes down for later, up to 20 at once."],
	["Steel", 4, "Beams and plates come from the steel rack. The left mouse button takes a piece and fits it, the right one puts it back or sets it down. It fills both hands. A teammate can take the other end with {use}: then you both walk at normal speed. Steel never breaks. Upright posts go into the ground with the hammer, which needs no stone. Everything else is welded on: once a piece sits right, a welding set stands next to it: press {use} to pick it up, then hold the left mouse button and follow the red line with the crosshair. Stay right at the glowing tip and you weld up to 50% faster. If you walk away, your progress stays. The cart carries six pieces, and the crane brings what is still missing near a spot you mark. Mark the same place again to remove the spot."],
	["Gadgets", -1, "Crates, lamps, the grappling hook and other devices share one slot. Hold {wheel} or press {next} to choose one, {use} uses it. When you look at something you can use, {use} is for that instead. Unequip in the wheel leaves {use} free of gadgets. At a crate, hold the left mouse button to take material for the tool in your hand and the right one to put it in. {carry} picks up a crate and sets it down again. With a crate in your hands you can fill and empty it right at a supply pile, with the same mouse buttons."],
	["Blueprint map", -1, "Press {map} on flat ground to roll it out, press {map} again or walk away to pack it up. Coloured parts can be worked on now, the colour shows the tool. Pale parts are finished."],
	["Jetpack", -1, "Jump, let go of {jump}, then press and hold it again. The tank refills on the ground. With hover jets you stay in the air when you let go, and {down} brings you down. {sprint} gives a push forward with the afterburner."],
	["Robots", -1, "Every robot does one job and belongs to the player who bought it. It fetches its own material, stays out of the way of parts you are working on and earns for the shared purse. Without climbing feet it only reaches what can be done from the ground or the floor."],
	["Talking", -1, "Press {mic} to switch your microphone on or off. Players near you hear you. With a walkie-talkie, hold {radio} and everybody else who has one hears you across the whole site."],
	["Chat", -1, "Press {chat} to write to everybody on the site, no matter how far away they are. Enter sends the message, Esc closes the line."],
	["Markers", -1, "Look at a spot and press {mark}: everybody sees a sign there in your helmet colour, even through walls. On a blueprint map it works too, the sign then stands at the real place. Markers fade after a few seconds."],
	["Shoving", -1, "Hold the hammer, stand close to a teammate and click: a harmless shove. It only works when you are not aiming at a part. The sniper rifle does the same from far away. Falling after a shove never hurts, and carried glass stays whole. The host can switch all of this off with Peaceful in the menu."],
	["Money", -1, "You are paid in nuts for everything you build. Later sections pay better: the last one pays ten times as much as the first. In multiplayer all players earn into one shared purse. Tools and personal gear belong to the player who buys them, and cost you about 25% less once a teammate has them. Everything under Pay and others marked \"for everybody\" only need to be bought once and work for the whole team. You can not do anything wrong: missed timing only costs the bonus."],
]

var site: Site
var pid := 1
var _money := Purse.new(38)
var _rank := UiKit.label("", 16, UiKit.MUTED)      ## Ausbaustufe der Werkbank
var crew: Array = []             ## wer gerade mitbaut, für den Durchschnitt
var _close := UiKit.button("", 17)
var _pages: Array[Label] = []    ## Texte im Handbuch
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
	var x := _close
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
		var l := UiKit.wrap("", 19, UiKit.PAPER, 730)
		l.set_meta("raw", h[2])
		_pages.append(l)
		v.add_child(l)
		_book.add_child(v)
	site.money_changed.connect(func(_m: float) -> void:
		if visible:
			_later())
	site.player_changed.connect(func(who: int) -> void:
		if visible and who == pid:
			_later())


func open() -> void:
	visible = true
	_close.text = "Close  [%s]" % Keys.label("use")
	for l in _pages:
		l.text = Keys.text(l.get_meta("raw"))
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
var _sides := {}                ## Bereich -> {button, count}
var _rows := {}                 ## Upgrade -> {card, text, buy, state}
var _built := "-"               ## für diesen Bereich stehen die Zeilen


## Mehrere Änderungen im selben Bild füllen das Fenster nur einmal neu.
func _later() -> void:
	if not _waiting:
		_waiting = true
		_fill.call_deferred()


# Geld ändert sich beim Bauen mehrmals in der Sekunde, besonders mit Mitspielern und Robos. Knöpfe dürfen dabei
# nie ersetzt werden, sonst geht ein Klick zwischen Drücken und Loslassen verloren. Sie ändern nur ihr Aussehen.

## Bereiche mit "gekauft / gesamt". Ein Punkt zeigt, dass dort gerade etwas bezahlbar ist.
func _fill_side() -> void:
	if _sides.is_empty():
		for g: String in Upgrades.GROUPS:
			_side_button(g, g)
		_side.add_child(HSeparator.new())
		_side_button("Handbook", "")
	for g: String in _sides:
		var all := 0
		var owned := 0
		var ready := false
		for u in Upgrades.LIST:
			if u.group == g and u.id not in site.plan.hidden:
				all += 1
				owned += int(site.has(pid, u.id))
				ready = ready or site.can_buy(pid, u.id)
		var l: Label = _sides[g].count
		l.text = (("●  " if ready else "") + "%d / %d" % [owned, all]) if g else ""
		l.add_theme_color_override("font_color", UiKit.BRASS if ready else UiKit.MUTED)
		var b: Button = _sides[g].button
		if b.get_meta("open", false) != (g == _group):
			b.set_meta("open", g == _group)
			UiKit.plain(b)
			if g == _group:
				b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
				b.add_theme_color_override("font_color", UiKit.BRASS)


func _side_button(text: String, group: String) -> void:
	var b := UiKit.button(text, 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 46
	var l := UiKit.label("", 15, UiKit.MUTED)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_right = -14
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	b.pressed.connect(_show_group.bind(group))
	_side.add_child(b)
	_sides[group] = {"button": b, "count": l}


## Was dazukommt, wenn man es schon hat
func _effect(id: String) -> String:
	var text: String = Upgrades.find(id).text
	if id == "eg":
		text += " The team has it %d times." % site.gold
	return Keys.text(text)


func _fill() -> void:
	_waiting = false
	_money.amount = site.money
	_rank.text = Bench.status(site, crew if crew else [pid])
	_fill_side()
	if _built != _group:
		_build_rows()
	for id: String in _rows:
		_show_row(id, _rows[id])


## Nach einem Wechsel der Baustelle: Dort kann es andere Upgrades geben.
func renew() -> void:
	_built = "-"


## Zeilen eines Bereichs anlegen, nur beim Wechsel des Bereichs
func _build_rows() -> void:
	_built = _group
	_rows.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if _group:
		_list.add_child(UiKit.label(Upgrades.GROUPS[_group], 18, UiKit.MUTED))
	var sub := ""
	for u in Upgrades.LIST:
		if u.group != _group or u.id in site.plan.hidden:
			continue
		if u.sub != sub:
			sub = u.sub
			_list.add_child(UiKit.sign_label(sub, 19, UiKit.BRASS))
		var pc := PanelContainer.new()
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
		var cheap := UiKit.label("cheaper, a teammate already has it", 15, UiKit.BRASS)
		cheap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_line.add_child(cheap)
		texts.add_child(name_line)
		var text := UiKit.wrap("", 17, UiKit.MUTED, 510 if kind < 0 else 390)
		texts.add_child(text)
		line.add_child(texts)
		var buy := UiKit.button("", 19)
		buy.custom_minimum_size.x = 170
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.pressed.connect(_buy.bind(u.id))
		line.add_child(buy)
		_list.add_child(pc)
		_rows[u.id] = {"card": pc, "text": text, "buy": buy, "cheap": cheap, "state": ""}


func _show_row(id: String, row: Dictionary) -> void:
	var owned := site.has(pid, id)
	var missing := ""
	for n: String in Upgrades.find(id).need:
		if not site.has(pid, n) and n not in site.plan.hidden:
			missing = Upgrades.find(n).name
	var state := "open"
	if owned and id != "eg":
		state = "owned"
	elif missing:
		state = "needs " + missing
	elif site.can_buy(pid, id):
		state = "ready"
	row.text.text = _effect(id)
	row.cheap.visible = not owned and site.follows(pid, id)
	var buy: Button = row.buy
	if state in ["open", "ready"]:
		Purse.price(buy, site.price(pid, id))
	if state == row.state:
		return
	row.state = state
	row.card.add_theme_stylebox_override("panel", UiKit.card(owned))
	UiKit.plain(buy)
	buy.disabled = state != "ready"
	buy.add_theme_font_size_override("font_size", 15 if missing else 19)
	if state == "owned":
		buy.text = "Owned"
		buy.icon = null
	elif missing:
		buy.text = "Needs %s" % missing
		buy.icon = null
	elif state == "ready":
		UiKit.primary(buy)


func _buy(id: String) -> void:
	if site.buy(pid, id):
		bought.emit(id)
		_fill()
