class_name Board
extends PanelContainer
## Tafel nach dem letzten Bauteil: Bauzeit, Teile und für jeden Spieler ein Titel mit seinen auffälligsten Werten.

signal closed

var site: Site
var _head := VBoxContainer.new()
var _cards := GridContainer.new()
var _wait := 0.0


func setup(s: Site) -> void:
	site = s
	visible = false
	add_theme_stylebox_override("panel", UiKit.box(0.96, 30.0))
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 18)
	add_child(rows)
	_head.add_theme_constant_override("separation", 12)
	rows.add_child(_head)
	_cards.add_theme_constant_override("h_separation", 14)
	_cards.add_theme_constant_override("v_separation", 14)
	_cards.size_flags_horizontal = SIZE_SHRINK_CENTER
	rows.add_child(_cards)
	var go := UiKit.primary(UiKit.button("Keep looking around", 22))
	go.size_flags_horizontal = SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void: closed.emit())
	rows.add_child(go)


func open() -> void:
	visible = true
	_fill()


func _fill() -> void:
	_wait = 2.0
	for box: Node in [_head, _cards]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var t := site.tally
	var title := UiKit.title("The station building is finished!" if site.plan.kind == Plan.STATION else "The %s is finished!" % site.plan.title, 58)
	title.align = HORIZONTAL_ALIGNMENT_CENTER
	_head.add_child(title)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 46)
	_head.add_child(line)
	var all := t.rows()
	var broken := 0.0
	var walked := 0.0
	for pid: int in t.people:
		broken += t.value(pid, "glass")
		walked += t.value(pid, "walk")
	for q: Array in [[Tally.clock(t.time), "building time"], [str(site.plan.parts.size()), "parts built"], ["%.1f km" % (walked / 1000.0), "walked together" if all.size() > 1 else "walked"], [str(roundi(broken)), "panes broken"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var big := UiKit.sign_label(q[0], 34, UiKit.BRASS)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(big)
		var small := UiKit.label(q[1], 17, UiKit.MUTED)
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(small)
		line.add_child(v)
	if not t.whole:
		var l := UiKit.label("This site is older than the scoreboard, so only the time since the update counts.", 16, UiKit.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_head.add_child(l)
	_cards.columns = maxi(1, all.size() if all.size() <= 4 else ceili(all.size() * 0.5))
	for r: Dictionary in all:
		_cards.add_child(_card(r, all.size() > 4))
	_settle.call_deferred()


func _settle() -> void:
	reset_size()
	set_anchors_and_offsets_preset(PRESET_CENTER)


func _card(r: Dictionary, small: bool) -> Control:
	var pc := PanelContainer.new()
	var s := UiKit.card(false, 15.0)
	s.border_color = Robot.COLORS[r.color]
	s.border_width_top = 7
	pc.add_theme_stylebox_override("panel", s)
	pc.custom_minimum_size.x = 300
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	v.add_child(UiKit.label(r.name, 22, Robot.COLORS[r.color].lerp(Color.WHITE, 0.4)))
	v.add_child(UiKit.sign_label(r.title, 27, UiKit.BRASS))
	v.add_child(UiKit.label(r.why, 20))
	v.add_child(HSeparator.new())
	var facts: Array = ["%d parts finished" % r.parts, "%s earned" % UiKit.nuts(r.nuts)] + r.facts.slice(0, 1 if small else 3)
	for f: String in facts:
		v.add_child(UiKit.label(f, 17, UiKit.MUTED))
	return pc


func _process(delta: float) -> void:
	if not visible:
		return
	_wait -= delta
	if _wait <= 0.0:         # die letzten Zahlen der Mitspieler kommen ein paar Sekunden später
		_fill()
