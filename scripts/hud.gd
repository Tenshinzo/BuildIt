class_name Hud
extends Control
## Anzeige: Geld, Tasche, Fortschritt, Fadenkreuz mit Timing und Hinweis unter dem Fadenkreuz.

const ACTION: Array[String] = ["Hammer", "Saw", "Screwdriver"]

var site: Site
var player: Player
var worker: Worker
var show_fps := false

var _money := Purse.new(46)
var _stage := UiKit.label("", 21)
var _bar := ProgressBar.new()
var _count := UiKit.label("", 16, UiKit.MUTED)
var _prompt := UiKit.label("", 21)
var _fps := UiKit.label("", 15, UiKit.MUTED)
var _slots: Array = []
var _cap := UiKit.label("", 17, UiKit.MUTED)
var _bag := Control.new()       ## Füllstand der Tasche, je Material ein Abschnitt
var _tools: Array[PanelContainer] = []
var _sheets: Array[Sheet] = []
var _banner := UiKit.title("", 64)
var _banner_sub := UiKit.label("", 22)
var _shown_money := 0.0
var _pop := 0.0
var _pop_good := false
var _alarm := [0.0, 0.0, 0.0]
var _people := VBoxContainer.new()
var _feed := VBoxContainer.new()
var _gift := {}                 ## laufende Übergabe: gleiche Lieferungen zählen zusammen
var net: Net
var gadgets: Gadgets
var _gadget := GadgetBar.new()
var guide: Guide               ## rückt nach oben, solange die Geräteanzeige darunter Platz braucht
var _boosts := UiKit.label("", 17, UiKit.GOOD)
var _earned := UiKit.label("", 18, UiKit.GOOD)
var _count_wait := 0.0
var _left := ""
var mic: Mic
var _names := {}                ## pid -> Label, leuchtet beim Sprechen
var _mic := UiKit.label("", 17, UiKit.MUTED)
var _times := PackedFloat32Array()


func setup(s: Site, p: Player, w: Worker) -> void:
	site = s
	player = p
	worker = w
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiKit.box(0.62))
	top.position = Vector2(24, 22)
	add_child(top)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 280
	rows.add_theme_constant_override("separation", 3)
	top.add_child(rows)
	rows.add_child(_money)
	rows.add_child(_stage)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.30)
	back.set_border_width_all(1)
	back.border_color = Color(Sheet.LINE, 0.55)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.BRASS
	fill.border_color = Color(0, 0, 0, 0)
	fill.set_border_width_all(2)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	rows.add_child(_bar)
	rows.add_child(_count)

	_people.position = Vector2(30, 208)
	_people.add_theme_constant_override("separation", 2)
	add_child(_people)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 26)
	_feed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_feed)

	_mic.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 28)
	_mic.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_mic.add_theme_constant_override("outline_size", 6)
	_mic.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	add_child(_mic)

	_build_belt()
	for l: Label in [_boosts, _earned]:
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	add_child(_gadget)
	_boosts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_low.add_child(_boosts)
	_low.move_child(_boosts, 0)
	rows.add_child(_earned)
	_earned.visible = false

	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y += 62
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	add_child(_prompt)
	_banner.align = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for q in [[_banner, -240.0], [_banner_sub, -150.0]]:
		var l: Control = q[0]
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.position.y += q[1]
		l.modulate.a = 0.0
		add_child(l)
	_banner_sub.add_theme_constant_override("outline_size", 10)
	_banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_fps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_fps)
	worker.struck.connect(func(good: bool) -> void:
		_pop = 1.0
		_pop_good = good)
	worker.told.connect(toast)
	worker.empty.connect(func(m: int) -> void: _alarm[m] = 1.0)


var _low := VBoxContainer.new()


## Drei Fächer mit dem echten Werkzeug darin, darunter die Tasche
func _build_belt() -> void:
	var low := _low
	low.add_theme_constant_override("separation", 7)
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	low.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(low)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	low.add_child(row)
	for i in 3:
		var pc := PanelContainer.new()
		var sheet := UiKit.box(0.7, 9.0)
		sheet.grid = 13.0
		pc.add_theme_stylebox_override("panel", sheet)
		_sheets.append(sheet)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		pc.add_child(cell)
		var head := HBoxContainer.new()
		cell.add_child(head)
		var key := UiKit.sign_label(str(i + 1), 19, Mats.TONES[i].lerp(Color.WHITE, 0.35))
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(key)
		var n := UiKit.sign_label("0", 27)
		head.add_child(n)
		var icon := ModelIcon.new(Vector2(122, 62))
		cell.add_child(icon)
		var name_label := UiKit.label(ACTION[i], 16, UiKit.MUTED)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name_label)
		row.add_child(pc)
		_tools.append(pc)
		_slots.append([name_label, n, icon, key])
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	low.add_child(line)
	_bag.custom_minimum_size.y = 14
	_bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bag.draw.connect(_draw_bag)
	line.add_child(_bag)
	_cap.add_theme_constant_override("outline_size", 6)
	_cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_cap.add_theme_color_override("font_color", UiKit.PAPER)
	line.add_child(_cap)


func _draw_bag() -> void:
	var r := Rect2(Vector2(), _bag.size)
	_bag.draw_rect(r, Color(UiKit.INK, 0.75))
	var full := maxf(1.0, site.capacity(player.pid))
	var x := 0.0
	for i in 3:
		var w: float = r.size.x * site.players[player.pid].bag[i] / full
		_bag.draw_rect(Rect2(x, 0, w, r.size.y), Mats.TONES[i].lerp(Color.WHITE, 0.12))
		x += w
	var tens := int(full / 10.0)
	for i in range(1, tens):
		_bag.draw_line(Vector2(r.size.x * i * 10.0 / full, 0), Vector2(r.size.x * i * 10.0 / full, r.size.y), Color(UiKit.INK, 0.8), 2.0)
	_bag.draw_rect(r, Color(Sheet.LINE, 0.7), false, 1.5)


## Wer mitbaut, mit Helmfarbe
func show_people(n: Net) -> void:
	net = n
	_names.clear()
	for c in _people.get_children():
		_people.remove_child(c)
		c.queue_free()
	if not net.active():
		return
	for pid: int in net.people:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var chip := ColorRect.new()
		chip.color = Robot.COLORS[net.people[pid].color]
		chip.custom_minimum_size = Vector2(12, 12)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chip)
		var l := UiKit.label(net.people[pid].name, 17)
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		h.add_child(l)
		_names[pid] = l
		_people.add_child(h)


## Kurze Meldung oben in der Mitte
func toast(text: String) -> Label:
	var l := UiKit.label(text, 21)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	_feed.add_child(l)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
	_fade(l)
	return l


func _fade(l: Label) -> void:
	if l.has_meta("tween"):
		(l.get_meta("tween") as Tween).kill()
	l.modulate.a = 1.0
	var t := l.create_tween()
	l.set_meta("tween", t)
	t.tween_interval(3.5)
	t.tween_property(l, "modulate:a", 0.0, 0.7)
	t.tween_callback(l.queue_free)


func gift(who: String, material: int, count: int) -> void:
	var key := "%s %d" % [who, material]
	if _gift.get("key") == key and is_instance_valid(_gift.label) and not _gift.label.is_queued_for_deletion():
		_gift.count += count
	else:
		_gift = {"key": key, "count": count, "label": toast("")}
	_gift.label.text = "%s gave you %d %s" % [who, _gift.count, Yard.NAMES[material].to_lower()]
	_fade(_gift.label)


func announce(title: String, sub: String, seconds := 5.0) -> void:
	_banner.text = title
	_banner_sub.text = sub
	for l: Control in [_banner, _banner_sub]:
		var t := create_tween()
		t.tween_property(l, "modulate:a", 1.0, 0.4)
		t.tween_interval(seconds)
		t.tween_property(l, "modulate:a", 0.0, 1.0)


## Geld, das nicht direkt aus der Arbeit kommt, kurz unter der Kasse
func earn(what: String, amount: float) -> void:
	_earned.text = "%s  +%s" % [what, UiKit.nuts(amount)]
	_earned.visible = true
	_earned.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_property(_earned, "modulate:a", 0.0, 0.8)
	t.tween_callback(func() -> void: _earned.visible = false)


## Was das eigene Tempo gerade hebt
func _boosting() -> String:
	var p: Dictionary = site.players[player.pid]
	var out := PackedStringArray()
	if p.double > 0.0:
		out.append("Master builder x2  %d s" % ceili(p.double))
	if p.coffee > 0.0:
		out.append("Coffee  %d:%02d" % [int(p.coffee) / 60, int(p.coffee) % 60])
	if p.boost > 1.03:
		out.append("Speed +%d%%" % roundi((p.boost - 1.0) * 100.0))
	if player.site.has(player.pid, "mj") and (player.fuel < 0.99 or player.flown):
		out.append("Jetpack  %d %%" % roundi(player.fuel * 100.0))
	return "     ".join(out)


## Restliste: offene Teile des Abschnitts je Tätigkeit
func _remaining() -> String:
	var n := [0, 0, 0, 0, 0]
	for p in site.plan.parts:
		if p.stage == site.stage and not site.is_done(p.id):
			for i in range(site.step(p.id), p.steps.size()):
				n[p.steps[i].act] += 1
	var out := PackedStringArray()
	for i in 5:
		if n[i]:
			out.append("%s %d" % [["Hammer", "Saw", "Screw", "Fit", "Weld"][i], n[i]])
	return "Left:  " + "   ".join(out)


func _process(delta: float) -> void:
	if site == null:
		return
	var hint: String = Keys.text(gadgets.hint()) if gadgets and player.active else ""
	_gadget.show_gadget(gadgets.icon() if hint else "", hint)
	if guide:
		guide.lift(_gadget.height())
	_boosts.text = _boosting()
	_boosts.visible = _boosts.text != ""
	_shown_money = lerpf(_shown_money, site.money, 1.0 - exp(-delta * 10.0))
	if absf(_shown_money - site.money) < 0.5:
		_shown_money = site.money
	_money.amount = _shown_money
	if site.finished():
		var small := site.plan.kind == Plan.BIRDHOUSE
		var station := site.plan.kind == Plan.STATION
		_stage.text = "Station building finished" if station else "%s finished" % site.plan.title.capitalize()
		_bar.max_value = 100
		_bar.value = 100
		_count.text = "Someone is moving in" if small else "More tracks and the big hall come in a later update" if station else "Walk around and enjoy the light"
	else:
		var n := site.stage_progress(site.stage)
		_stage.text = "%d/%d  %s" % [site.stage + 1, site.plan.stages.size(), site.plan.stages[site.stage]]
		_bar.max_value = n.y
		_bar.value = n.x
		_count.text = "%d of %d parts" % [n.x, n.y] if n.y - n.x > 4 else _missing()
		if site.has(player.pid, "ir"):
			_count_wait -= delta
			if _count_wait <= 0.0:
				_count_wait = 0.5
				_left = _remaining()
			_count.text += "\n" + _left
	var pid := player.pid
	for i in 3:
		var on := i == worker.tool
		_alarm[i] = move_toward(_alarm[i], 0.0, delta * 1.2)
		var sheet := _sheets[i]
		if sheet.alpha != (0.92 if on else 0.55) or sheet.warn != _alarm[i]:
			sheet.alpha = 0.92 if on else 0.55
			sheet.accent = Mats.TONES[i] if on else Color.TRANSPARENT
			sheet.warn = _alarm[i]
			sheet.emit_changed()
			_tools[i].queue_redraw()
		_slots[i][2].modulate = Color.WHITE if on else Color(0.75, 0.82, 0.90, 0.80)
		_slots[i][2].show_tool(i, site.tier(pid, i))
		var bag: int = site.players[pid].bag[i]
		_slots[i][0].text = tool_name(i)
		_slots[i][3].text = Keys.label(["hammer", "saw", "screw"][i])
		_slots[i][1].text = str(bag)
		_slots[i][1].add_theme_color_override("font_color", UiKit.PAPER if site.supplied(pid, i) else UiKit.BAD)
	_cap.text = "Bag  %d / %d" % [site.carried(pid), site.capacity(pid)]
	_bag.queue_redraw()
	_prompt.text = Keys.text(_hint())
	if worker.can_whack():
		_prompt.text += "     [Click]  Shove"
	_pop = move_toward(_pop, 0.0, delta * 3.0)
	_voices()
	_measure(delta)
	queue_redraw()


## Mikrofon unten links, dazu wer gerade spricht
func _voices() -> void:
	_mic.visible = net != null and mic != null and net.active()
	if not _mic.visible:
		return
	_mic.text = "[{mic}]  Microphone off" if not mic.enabled else ("[{mic}]  Microphone on   •))" if mic.sending else "[{mic}]  Microphone on")
	if site.has(player.pid, "wt"):
		_mic.text += "\n[{radio}]  On the radio" + ("   •))" if mic.sending else "") if player.on_air else "\n[{radio}]  Hold to use the radio"
	_mic.text += "\n[{chat}]  Chat     [{mark}]  Marker"
	_mic.text = Keys.text(_mic.text)
	_mic.add_theme_color_override("font_color", UiKit.GOOD if player.on_air else UiKit.MUTED if not mic.enabled else (UiKit.GOOD if mic.sending else UiKit.PAPER))
	for pid: int in _names:
		if net.people.has(pid):
			var radio: bool = player.on_air and mic.sending if pid == player.pid else net.mates.has(pid) and net.mates[pid].radio.talking > 0.0
			var on: bool = radio or (mic.sending if pid == player.pid else net.mates.has(pid) and net.mates[pid].voice.talking > 0.0)
			_names[pid].text = net.people[pid].name + _stock(pid) + ("   radio •))" if radio else "   •))" if on else ("   (muted)" if net.muted.has(pid) else ""))


## Materialfunk: was ein Mitspieler dabeihat und was ihm ausgeht
func _stock(pid: int) -> String:
	if pid == player.pid or not site.has(player.pid, "vm") or not site.players.has(pid):
		return ""
	var bag: Array = site.players[pid].bag
	var low := PackedStringArray()
	for i in 3:
		if bag[i] < 3:
			low.append(Yard.NAMES[i].to_lower())
	return "   %d stone, %d wood, %d screws%s" % [bag[0], bag[1], bag[2], "   needs " + ", ".join(low) if low else ""]


func tool_name(i: int) -> String:
	if i >= Plan.PLACE:
		return "a piece from the rack" if i == Plan.PLACE else "the welding set"
	var t := site.tier(player.pid, i)
	return Upgrades.find(Site.TOOL_UPGRADE[i][t - 1]).name if t > 0 else ACTION[i]


## Die letzten Teile eines Abschnitts beim Namen nennen, damit niemand lange sucht
func _missing() -> String:
	var lines := PackedStringArray()
	for p in site.plan.parts:
		if p.stage == site.stage and not site.is_done(p.id):
			var a := site.act(p.id)
			lines.append("%s: %s" % [p.label, (PIECE[p.piece()] if a == Plan.PLACE else tool_name(a).to_lower()) if site.is_open(p.id) else "waits for the others"])
	return "Still missing\n" + "\n".join(lines)


func _measure(delta: float) -> void:
	_fps.visible = show_fps
	if not show_fps:
		return
	_times.append(delta)
	if _times.size() >= 60:
		var sum := 0.0
		var worst := 0.0
		for t in _times:
			sum += t
			worst = maxf(worst, t)
		_fps.text = "%d fps   slowest frame %.1f ms\n%s" % [roundi(_times.size() / sum), worst * 1000.0, RenderingServer.get_video_adapter_name()]
		_times.clear()


const PIECE: Array[String] = ["glass pane", "steel beam", "steel plate"]


func _hint() -> String:
	if not player.active:
		return ""
	if player.stun > 0.0:
		return "Ouch! That was a long way down"
	if player.rifle:
		return ""
	if player.bearing or worker.use.has("deco") or worker.use.has("spot"):
		return worker.deco.hint(worker.use)
	if worker.weld >= 0:
		if worker.too_far and worker.weld_at.get("seam", -1) >= 0:
			return "Step closer     [{use}]  Put the welding set back"
		return "[Hold left mouse]  Follow the red line     [{use}]  Put the welding set back" if not player.arc else ""
	if site.carrying(player.pid) >= 0:
		var kind := site.holds(player.pid)
		if worker.use.has("cart"):
			var more := "[Left mouse]  Take a second one     " if site.can_hold(player.pid, kind) and site.field.on_cart(worker.use.cart, kind) == kind else ""
			return more + ("The cart is full" if site.field.load_of(worker.use.cart) >= Field.CART_ROOM else ("[%s mouse]  Put it on the cart" % ("Right" if more else "Left") if kind != Site.GLASS else "The cart is for steel only"))
		if worker.use.has("slot"):
			var part: Plan.Part = site.plan.parts[worker.use.slot]
			return "[Left mouse]  Fit the %s" % PIECE[kind] if site.fits(player.pid, part.id) else "%s     needs a %s" % [part.label, PIECE[part.piece()]]
		if worker.use.get("rack", -1) == kind:
			return ("[Left mouse]  Take a second one     " if site.can_hold(player.pid, kind) else "") + "[Right mouse]  Put %s back" % ("one" if site.panes[site.carrying(player.pid)].n > 1 else "it")
		if worker.use.has("pane") and site.panes.has(worker.use.pane) and site.can_hold(player.pid, site.panes[worker.use.pane].kind):
			return "[Left mouse]  Take a second one     [Right mouse]  Set the %s down" % PIECE[kind]
		if site.paired(player.pid):
			return "[Right mouse]  Let go of your end"
		return "%s[Right mouse]  Set the %s down%s" % ["[{use}]  Ride the lift     " if player.on_lift >= 0 and worker.use.has("lift") else "", PIECE[kind], "     Slow alone. A teammate can take the other end" if site.slowed(player.pid) and net and net.mates else ""]
	if worker.use.has("thing") and site.field.things.has(worker.use.thing):
		return _thing_hint(worker.use.thing)
	if player.hauling:
		var id := site.field.hauling(player.pid)
		if id < 0 or not worker.use.has("supply"):      # eben abgestellt weiß die Figur es ein Bild später
			return ""
		var m: String = Yard.NAMES[worker.use.supply].to_lower()
		var load := "This crate is full" if site.space(player.pid) <= 0 else "[Hold left mouse]  Fill with %s" % m
		return "%s   (%d of %d)\n%s     [Hold right mouse]  Put %s back" % [_inside(id), site.field.load_of(id), site.field.room(id), load, m]
	var pushed := site.field.pushing(player.pid)
	if pushed >= 0:
		var kind: int = worker.use.get("rack", -1)
		if kind not in [Site.BEAM, Site.PLATE]:
			return "Push the cart to the steel rack to load it" if site.field.load_of(pushed) == 0 else ""
		var on := site.field.load_of(pushed)
		return "Steel cart   (%d of %d)\n%s     [Right mouse]  Put one back" % [on, Field.CART_ROOM, "The cart is full" if on >= Field.CART_ROOM else "[Left mouse]  Load a %s" % PIECE[kind]]
	if worker.use.has("cart") and site.field.things.has(worker.use.cart):
		var bag: Array = site.field.things[worker.use.cart].bag
		var kind := site.field.on_cart(worker.use.cart, worker.use.kind)
		if kind < 0:
			return "This steel cart is empty\nBring steel here, or push it to the steel rack     [{carry}]  Push it"
		return "Steel cart   %d beams, %d plates\n%s[{carry}]  Push it" % [bag[0], bag[1], "[Left mouse]  Take a %s     " % PIECE[kind]]
	if worker.use.has("weld"):
		return "%s     [{use}]  Take the welding set" % site.plan.parts[worker.use.weld].label
	if worker.use.has("lift") and not (player.on_lift >= 0 and worker.target >= 0):      # beim Arbeiten auf dem Aufzug zählt der Hinweis zur Arbeit
		if site.plan.kind == Plan.STATION and worker.use.lift == 0:
			return "[{use}]  Pump the handcar to the other end"
		return "[{use}]  Ride the lift" if player.on_lift >= 0 else "[{use}]  Call the lift"
	if worker.use.has("door") and worker.target < 0:
		return "[{use}]  %s the doors" % ("Open" if site.field.doors[worker.use.door] else "Close")
	if worker.use.has("zip"):
		return "[{use}]  Ride the zip line"
	if worker.use.has("rack"):
		var steel: bool = worker.use.rack != Site.GLASS
		var most := Site.MAX_STEEL if steel else Site.MAX_PANES
		return "[Left mouse]  Take a %s" % PIECE[worker.use.rack] if site.loose(steel) < most else "%d loose %s are enough. Use those first" % [most, "steel parts" if steel else "panes"]
	if worker.use.has("pane") and site.panes.has(worker.use.pane):
		return "[Left mouse]  Pick up the %s" % PIECE[site.panes[worker.use.pane].kind]
	if worker.use.has("slot"):
		var part: Plan.Part = site.plan.parts[worker.use.slot]
		return "%s     needs a %s from the %s rack" % [part.label, PIECE[part.piece()], "glass" if part.piece() == Site.GLASS else "steel"]
	if worker.use.has("bench"):
		return "[{use}]  Open workbench"
	if worker.use.has("coffee"):
		return "[{use}]  Have a coffee"
	if worker.use.has("supply"):
		var m: String = Yard.NAMES[worker.use.supply].to_lower()
		if site.carried(player.pid) >= site.capacity(player.pid):
			return "Bag is full     [Hold right mouse]  Put %s back" % m
		return "[Hold left mouse]  Take %s     [Hold right mouse]  Put back" % m
	if worker.use.has("end") and net and net.people.has(worker.use.end) and site.holds(worker.use.end) >= 0:
		return "[{use}]  Help %s carry the %s" % [net.people[worker.use.end].name, PIECE[site.holds(worker.use.end)]]
	if worker.use.has("mate") and net and net.people.has(worker.use.mate):
		var to: int = worker.use.mate
		var m: String = Yard.NAMES[worker.tool].to_lower()
		var who: String = net.people[to].name
		if site.carried(to) >= site.capacity(to):
			return "%s has a full bag" % who
		if site.players[player.pid].bag[worker.tool] <= 0:
			return "%s     you have no %s to give" % [who, m]
		return "[Hold right mouse]  Give %s to %s   (has %d)" % [m, who, site.players[to].bag[worker.tool]]
	if worker.target >= 0:
		if not site.supplied(player.pid, worker.tool, worker.target):
			return "Out of %s. Get more at the supply yard" % Yard.NAMES[worker.tool].to_lower()
		if worker.too_far:
			return "Step closer"
		if worker.held and not worker.engaged():
			return "Let go and press again"
		if worker.working or worker.beat < 1.2:
			return ""
		return site.plan.parts[worker.target].label
	if worker.other >= 0:
		var a := site.act(worker.other)
		if a >= 0:
			return "%s     needs the %s  [%s]" % [site.plan.parts[worker.other].label, tool_name(a).to_lower(), Keys.label(["hammer", "saw", "screw"][a])]
	return ""


func _inside(id: int) -> String:
	var bag: Array = site.field.things[id].bag
	return "%s   %d stone, %d wood, %d screws" % ["Handcar" if site.field.things[id].kind == Field.CAR else "Crate", bag[0], bag[1], bag[2]]


func _thing_hint(id: int) -> String:
	var inside := _inside(id)
	var m: String = Yard.NAMES[worker.tool].to_lower()
	if player.hauling:           # von Kiste zu Kiste
		return inside + "\n[Hold left mouse]  Load     [Hold right mouse]  Unload"
	inside += "\n" + ("" if worker.target >= 0 else "[Hold left mouse]  Take %s     " % m) + "[Hold right mouse]  Put %s in" % m
	if site.field.things[id].kind == Field.CAR:
		return inside
	inside += "     [{carry}]  Carry"
	if site.shared.has("vx"):
		inside += "\n[{drone}]  Drone deliveries: %s" % ("on" if site.field.things[id].auto else "off")
	return inside


## Kreisende Sterne, solange man benommen am Boden sitzt
func _draw_stars(c: Vector2) -> void:
	var t := Time.get_ticks_msec() * 0.0028
	for i in 6:
		var a := t + TAU * i / 6.0
		var near := 0.5 + 0.5 * sin(a)
		var at := c + Vector2(cos(a) * size.x * 0.20, -size.y * 0.26 + sin(a) * size.y * 0.055)
		var p := PackedVector2Array()
		for k in 10:
			var r := (11.0 + 13.0 * near) * (1.0 if k % 2 == 0 else 0.45)
			p.append(at + Vector2.from_angle(TAU * k / 10.0 + t * 1.5 + i) * r)
		draw_colored_polygon(p, Color(1.0, 0.82, 0.30, player.lying * (0.45 + 0.5 * near)))


func _draw() -> void:
	if site == null or not player.active:
		return
	var c := size * 0.5
	if player.lying > 0.05:
		_draw_stars(c)
		return
	var ink := Color(1, 1, 1, 0.85)
	draw_circle(c, 2.4, Color(0, 0, 0, 0.5))
	draw_circle(c, 1.7, ink)
	if _pop > 0.0:
		var col := UiKit.BRASS if _pop_good else Color(1, 1, 1)
		draw_arc(c, 22.0 + (1.0 - _pop) * (26.0 if _pop_good else 8.0), 0, TAU, 48, Color(col, _pop * (0.95 if _pop_good else 0.35)), 3.5 if _pop_good else 1.5, true)
	if worker.weld >= 0:             # Ring wie beim Sägen: golden heißt ruhige Hand
		draw_arc(c, 16.0, 0, TAU, 40, Color(Mats.TONES[Plan.WELD].lerp(UiKit.BRASS, worker.accuracy), 0.45 + 0.5 * worker.accuracy), 2.0 + 2.0 * worker.accuracy, true)
		return
	if worker.target < 0:
		return
	var tone := Mats.TONES[worker.tool]
	match worker.tool:
		Plan.HAMMER:
			draw_arc(c, 16.0, 0, TAU, 40, Color(tone, 0.55), 2.0, true)
			if worker.beat < Worker.BEAT + Worker.SWEET_AFTER + 0.25:
				var t := worker.beat / Worker.BEAT
				var hot := worker.beat >= Worker.BEAT - Worker.SWEET_BEFORE and worker.beat <= Worker.BEAT + Worker.SWEET_AFTER
				draw_arc(c, 16.0 + 38.0 * maxf(0.0, 1.0 - t), 0, TAU, 56, UiKit.BRASS if hot else Color(1, 1, 1, 0.75), 4.5 if hot else 2.5, true)
		Plan.SCREW:
			# Dunkle Bahn mit Rand wie beim Punkt der Säge, damit die Anzeige auch vor Holz und Putz auffällt.
			var r := 27.0
			var from := -PI * 0.5
			var end := from + TAU * worker.gauge
			var hot := worker.gauge >= worker.zone.x and worker.gauge <= worker.zone.y
			draw_arc(c, r, 0, TAU, 64, Color(0, 0, 0, 0.30), 17.0, true)
			draw_arc(c, r, 0, TAU, 64, Color(0.03, 0.035, 0.045, 0.80), 13.0, true)
			draw_arc(c, r, from + TAU * worker.zone.x, from + TAU * worker.zone.y, 24, UiKit.BRASS, 9.0, true)
			if worker.gauge > 0.01:
				draw_arc(c, r, from, end, 48, Color(0.03, 0.035, 0.045), 10.0, true)
				draw_arc(c, r, from, end, 48, Color(1.0, 0.97, 0.88), 4.5, true)
				var tip := c + Vector2.from_angle(end) * r
				draw_circle(tip, 7.5 if hot else 6.5, Color(0.03, 0.035, 0.045))
				draw_circle(tip, 5.5 if hot else 4.5, Color(1, 1, 1))
		Plan.SAW:
			if worker.cut and not player.cam.is_position_behind(worker.cut.pos):      # dunkler Rand, damit der Punkt auch vor hellem Metall auffällt
				var at := player.cam.unproject_position(worker.cut.pos) * size / get_viewport().get_visible_rect().size
				draw_arc(at, 11.0, 0, TAU, 32, Color(0, 0, 0, 0.55), 5.0, true)
				draw_arc(at, 11.0, 0, TAU, 32, Color(1.0, 0.88, 0.55), 2.5, true)
			draw_arc(c, 16.0, 0, TAU, 40, Color(tone.lerp(UiKit.BRASS, worker.accuracy), 0.45 + 0.5 * worker.accuracy), 2.0 + 2.0 * worker.accuracy, true)
