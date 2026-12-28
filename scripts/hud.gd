class_name Hud
extends Control
## Anzeige: Geld, Tasche, Fortschritt, Fadenkreuz mit Timing und Hinweis unter dem Fadenkreuz.

const ACTION: Array[String] = ["Hammer", "Saw", "Screwdriver"]

var site: Site
var player: Player
var worker: Worker
var show_fps := false

var _money := UiKit.label("", 34, UiKit.BRASS)
var _stage := UiKit.label("", 20)
var _bar := ProgressBar.new()
var _count := UiKit.label("", 16, UiKit.MUTED)
var _prompt := UiKit.label("", 21)
var _fps := UiKit.label("", 15, UiKit.MUTED)
var _slots: Array = []
var _cap := UiKit.label("", 17, UiKit.MUTED)
var _tools: Array[PanelContainer] = []
var _banner := UiKit.label("", 46, UiKit.BRASS)
var _banner_sub := UiKit.label("", 22)
var _shown_money := 0.0
var _pop := 0.0
var _pop_good := false
var _alarm := [0.0, 0.0, 0.0]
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
	rows.custom_minimum_size.x = 270
	rows.add_theme_constant_override("separation", 3)
	top.add_child(rows)
	rows.add_child(_money)
	rows.add_child(_stage)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.12)
	back.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.BRASS
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	rows.add_child(_bar)
	rows.add_child(_count)

	var low := VBoxContainer.new()
	low.add_theme_constant_override("separation", 8)
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	low.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(low)
	for i in 3:
		var pc := PanelContainer.new()
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		pc.add_child(line)
		var key := UiKit.label(str(i + 1), 18, UiKit.MUTED)
		var chip := ColorRect.new()
		chip.color = Mats.TONES[i]
		chip.custom_minimum_size = Vector2(6, 26)
		var name_label := UiKit.label(ACTION[i], 20)
		name_label.custom_minimum_size.x = 126
		var mat := UiKit.label(Yard.NAMES[i], 17, UiKit.MUTED)
		mat.custom_minimum_size.x = 58
		var n := UiKit.label("0", 24)
		n.custom_minimum_size.x = 34
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for c: Control in [key, chip, name_label, mat, n]:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(c)
		low.add_child(pc)
		_tools.append(pc)
		_slots.append([name_label, n])
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	low.add_child(_cap)

	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y += 62
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	add_child(_prompt)
	for q in [[_banner, -210.0], [_banner_sub, -150.0]]:
		var l: Label = q[0]
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.position.y += q[1]
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.modulate.a = 0.0
		add_child(l)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_fps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_fps)
	worker.struck.connect(func(good: bool) -> void:
		_pop = 1.0
		_pop_good = good)
	worker.empty.connect(func(m: int) -> void: _alarm[m] = 1.0)


func announce(title: String, sub: String, seconds := 5.0) -> void:
	_banner.text = title
	_banner_sub.text = sub
	for l: Label in [_banner, _banner_sub]:
		var t := create_tween()
		t.tween_property(l, "modulate:a", 1.0, 0.4)
		t.tween_interval(seconds)
		t.tween_property(l, "modulate:a", 0.0, 1.0)


func _process(delta: float) -> void:
	if site == null:
		return
	_shown_money = lerpf(_shown_money, site.money, 1.0 - exp(-delta * 10.0))
	if absf(_shown_money - site.money) < 0.5:
		_shown_money = site.money
	_money.text = UiKit.euro(_shown_money)
	if site.finished():
		_stage.text = "House finished"
		_bar.value = 100
		_count.text = "Walk around and enjoy the light"
	else:
		var n := site.stage_progress(site.stage)
		_stage.text = "%d/%d  %s" % [site.stage + 1, Plan.STAGES.size(), Plan.STAGES[site.stage]]
		_bar.max_value = n.y
		_bar.value = n.x
		_count.text = "%d of %d parts" % [n.x, n.y]
	var pid := player.pid
	for i in 3:
		var on := i == worker.tool
		_alarm[i] = move_toward(_alarm[i], 0.0, delta * 1.2)
		var s := UiKit.box(0.80 if on else 0.45, 9.0, 8)
		s.content_margin_left = 14
		s.content_margin_right = 14
		if on:
			s.border_width_left = 4
			s.border_color = Mats.TONES[i]
		s.bg_color = s.bg_color.lerp(Color(0.7, 0.12, 0.08, 0.9), _alarm[i])
		_tools[i].add_theme_stylebox_override("panel", s)
		var bag: int = site.players[pid].bag[i]
		_slots[i][0].text = tool_name(i)
		_slots[i][1].text = str(bag)
		_slots[i][1].add_theme_color_override("font_color", UiKit.PAPER if site.supplied(pid, i) else UiKit.BAD)
	_cap.text = "Bag  %d / %d" % [site.carried(pid), site.capacity(pid)]
	_prompt.text = _hint()
	_pop = move_toward(_pop, 0.0, delta * 3.0)
	_measure(delta)
	queue_redraw()


func tool_name(i: int) -> String:
	if site.has(player.pid, Site.TOOL_UPGRADE[i]):
		return Upgrades.find(Site.TOOL_UPGRADE[i]).name
	return ACTION[i]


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


func _hint() -> String:
	if not player.active:
		return ""
	if worker.use.has("bench"):
		return "[E]  Open workbench"
	if worker.use.has("supply"):
		var m: String = Yard.NAMES[worker.use.supply].to_lower()
		if site.carried(player.pid) >= site.capacity(player.pid):
			return "Bag is full     [Q]  Put %s back" % m
		return "[E]  Hold to take %s     [Q]  Put back" % m
	if worker.target >= 0:
		if not site.supplied(player.pid, worker.tool):
			return "Out of %s. Get more at the supply yard" % Yard.NAMES[worker.tool].to_lower()
		if worker.working or worker.beat < 1.2:
			return ""
		return site.plan.parts[worker.target].label
	if worker.other >= 0:
		var a := site.act(worker.other)
		if a >= 0:
			return "%s     needs the %s  [%d]" % [site.plan.parts[worker.other].label, tool_name(a).to_lower(), a + 1]
	return ""


func _draw() -> void:
	if site == null or not player.active:
		return
	var c := size * 0.5
	var ink := Color(1, 1, 1, 0.85)
	draw_circle(c, 2.4, Color(0, 0, 0, 0.5))
	draw_circle(c, 1.7, ink)
	if _pop > 0.0:
		var col := UiKit.BRASS if _pop_good else Color(1, 1, 1)
		draw_arc(c, 22.0 + (1.0 - _pop) * (26.0 if _pop_good else 8.0), 0, TAU, 48, Color(col, _pop * (0.95 if _pop_good else 0.35)), 3.5 if _pop_good else 1.5, true)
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
			var r := 26.0
			var from := -PI * 0.5
			draw_arc(c, r, 0, TAU, 56, Color(0, 0, 0, 0.35), 7.0, true)
			draw_arc(c, r, from + TAU * Worker.SCREW_WINDOW.x, from + TAU * Worker.SCREW_WINDOW.y, 16, Color(UiKit.BRASS, 0.9), 7.0, true)
			if worker.gauge > 0.01:
				var hot := worker.gauge >= Worker.SCREW_WINDOW.x and worker.gauge <= Worker.SCREW_WINDOW.y
				draw_arc(c, r, from, from + TAU * worker.gauge, 48, Color(1, 1, 1) if hot else tone, 4.0, true)
		Plan.SAW:
			draw_arc(c, 16.0, 0, TAU, 40, Color(tone.lerp(UiKit.BRASS, worker.accuracy), 0.45 + 0.5 * worker.accuracy), 2.0 + 2.0 * worker.accuracy, true)
