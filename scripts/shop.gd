class_name Shop
extends PanelContainer
## Fenster der Werkbank: Upgrades kaufen und nachlesen, was Werkzeuge und Material tun.

signal closed
signal bought(id: String)

const HANDBOOK := [
	["Hammer", 0, "For stone, wall panels and slate. Uses stone. Click in rhythm: a blow in the right moment counts 50 % more. Holding the button hits steadily, but without the bonus."],
	["Saw", 1, "For beams, floorboards and planks. Uses wood. Hold the button and follow the bright dot with the crosshair. Staying on the line saws up to 50 % faster."],
	["Screwdriver", 2, "For brackets, boards and glass. Uses screws. Hold to turn, let go in the golden zone: the screw sits at once and the next one gets a head start."],
	["Material", -1, "One piece lasts for 5 seconds of work, no matter how good the tool is. Better tools get more done with each piece. Supplies are free and never run out, the price is the walk."],
	["Money", -1, "Every point of work pays €1. In multiplayer all players earn into one shared purse, while tools and upgrades belong to the player who buys them. You can not do anything wrong: missed timing only costs the bonus."],
]

var site: Site
var pid := 1
var _money := UiKit.label("", 28, UiKit.BRASS)
var _list := VBoxContainer.new()
var _book := VBoxContainer.new()
var _tab_a: Button
var _tab_b: Button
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
	var title := UiKit.label("Workbench", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_money)
	var x := UiKit.button("Close  [E]", 17)
	x.pressed.connect(func() -> void: closed.emit())
	head.add_child(x)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_tab_a = UiKit.button("Upgrades", 18)
	_tab_b = UiKit.button("Handbook", 18)
	_tab_a.pressed.connect(_show_tab.bind(true))
	_tab_b.pressed.connect(_show_tab.bind(false))
	tabs.add_child(_tab_a)
	tabs.add_child(_tab_b)
	rows.add_child(tabs)
	_scroll.custom_minimum_size = Vector2(900, 540)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_scroll)
	var both := VBoxContainer.new()
	both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(both)
	_list.add_theme_constant_override("separation", 7)
	_book.add_theme_constant_override("separation", 16)
	both.add_child(_list)
	both.add_child(_book)
	for h in HANDBOOK:
		var v := VBoxContainer.new()
		v.add_child(UiKit.label(h[0], 22, Mats.TONES[h[1]].lerp(Color.WHITE, 0.25) if h[1] >= 0 else UiKit.BRASS))
		v.add_child(UiKit.wrap(h[2], 19, UiKit.PAPER, 860))
		_book.add_child(v)
	site.money_changed.connect(func(_m: float) -> void:
		if visible:
			_money.text = UiKit.euro(site.money))


func open() -> void:
	visible = true
	_show_tab(true)


func _show_tab(shop: bool) -> void:
	_list.visible = shop
	_book.visible = not shop
	_tab_a.modulate = Color.WHITE if shop else Color(1, 1, 1, 0.55)
	_tab_b.modulate = Color.WHITE if not shop else Color(1, 1, 1, 0.55)
	_fill()


## Was sich für diesen Spieler gerade ändert, mit echten Zahlen
func _effect(id: String) -> String:
	match id:
		"h2", "s2", "d2":
			return "1 → 2.5 points per second. Same material, more than twice the work."
		"t0":
			return "All three jobs 5 % faster."
		"e1":
			return "€1.00 → €1.10 for each point of work you do."
		"v0":
			return "Bag 30 → 40 pieces, so fewer trips to the supplies."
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
	_money.text = UiKit.euro(site.money)
	for c in _list.get_children():
		c.queue_free()
	var group := ""
	for u in Upgrades.LIST:
		if u.group != group:
			group = u.group
			_list.add_child(UiKit.label(group, 17, UiKit.MUTED))
		var pc := PanelContainer.new()
		var owned := site.has(pid, u.id)
		var b := UiKit.box(1.0, 11.0, 8)
		b.bg_color = Color(0.10, 0.11, 0.135) if not owned else Color(0.09, 0.13, 0.10)
		pc.add_theme_stylebox_override("panel", b)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		pc.add_child(line)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_child(UiKit.label(u.name, 21))
		texts.add_child(UiKit.wrap(_effect(u.id), 17, UiKit.MUTED, 600))
		line.add_child(texts)
		var buy := UiKit.button("", 19)
		buy.custom_minimum_size.x = 170
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var missing := ""
		for n: String in u.need:
			if not site.has(pid, n):
				missing = Upgrades.find(n).name
		if owned:
			buy.text = "Owned"
			buy.disabled = true
		elif missing:
			buy.text = "Needs %s" % missing
			buy.add_theme_font_size_override("font_size", 15)
			buy.disabled = true
		else:
			buy.text = UiKit.euro(u.price)
			buy.disabled = not site.can_buy(pid, u.id)
			if not buy.disabled:
				buy.add_theme_color_override("font_color", UiKit.BRASS)
		buy.pressed.connect(_buy.bind(u.id))
		line.add_child(buy)
		_list.add_child(pc)


func _buy(id: String) -> void:
	if site.buy(pid, id):
		bought.emit(id)
		_fill()
