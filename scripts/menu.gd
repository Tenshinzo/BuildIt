class_name Menu
extends PanelContainer
## Pausenmenü mit Grafikstufe, Lautstärke, Mausempfindlichkeit und Tipps

signal closed
signal changed
signal tips_again
signal skip
signal friends
signal leave
signal report
signal unstuck
signal peace                      ## Schubsen erlauben oder verbieten

const SAVE := "user://settings.cfg"
const LIMITS: Array[int] = [0, 60, 90, 120]

var quality := 2
var volume := 0.8
var sensitivity := 1.0
var tips := true
var fps := true
var limit := 0          ## höchstens so viele Bilder je Sekunde, 0: so viele wie der Bildschirm zeigt
var save_path := SAVE

var _quality: Button
var _tips: Button
var _fps: Button
var _limit: Button
var _skip: Button
var _away: Button
var _peace: Button
var rules := func() -> Array: return [false, true]      ## [friedlich, darf ich das ändern]
var _note := UiKit.label("", 17, UiKit.MUTED)
var tutorial := false       ## im Vogelhaus: überspringen statt Freunde
var trained := false
var sandbox := false        ## Testwelt
var _tools: Array[Button] = []    ## nur in der Testwelt
signal unlock
signal restart
var _site: Array[Button] = []     ## nur auf einer Baustelle sinnvoll


func setup() -> void:
	visible = false
	var f := ConfigFile.new()
	if save_path and f.load(save_path) == OK:
		quality = clampi(int(f.get_value("game", "quality", quality)), 0, 2)
		volume = clampf(float(f.get_value("game", "volume", volume)), 0.0, 1.0)
		sensitivity = clampf(float(f.get_value("game", "sensitivity", sensitivity)), 0.2, 3.0)
		tips = bool(f.get_value("game", "tips", tips))
		fps = bool(f.get_value("game", "fps", fps))
		limit = int(f.get_value("game", "limit", limit))
		if limit not in LIMITS:
			limit = 0
	add_theme_stylebox_override("panel", UiKit.box(0.94, 28.0, 14))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.custom_minimum_size.x = 440
	add_child(rows)
	rows.add_child(UiKit.title("BuildIt", 50))
	rows.add_child(UiKit.label("Version %s" % Updater.current(), 16, UiKit.MUTED))
	rows.add_child(_note)
	var go := UiKit.primary(UiKit.button("Continue"))
	go.pressed.connect(func() -> void: closed.emit())
	rows.add_child(go)
	var f2 := UiKit.button("Friends")
	f2.pressed.connect(func() -> void: friends.emit())
	var team := HBoxContainer.new()
	team.add_theme_constant_override("separation", 10)
	rows.add_child(team)
	f2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team.add_child(f2)
	_peace = UiKit.button("")
	_peace.pressed.connect(func() -> void: peace.emit())
	_peace.tooltip_text = "On: nobody can shove teammates with the hammer or the sniper rifle"
	_peace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team.add_child(_peace)
	var stuck := UiKit.button("Unstuck: take me to free ground")
	stuck.pressed.connect(func() -> void: unstuck.emit())
	rows.add_child(stuck)
	_skip = UiKit.button("Skip tutorial")
	_skip.pressed.connect(func() -> void: skip.emit())
	rows.add_child(_skip)
	var all := UiKit.button("Unlock all upgrades")
	all.pressed.connect(func() -> void: unlock.emit())
	var over := UiKit.button("Start the parts over")
	over.pressed.connect(func() -> void: restart.emit())
	_tools = [all, over]
	for b in _tools:
		rows.add_child(b)
	_quality = UiKit.button("")
	_quality.pressed.connect(func() -> void: quality = (quality + 1) % 3; _apply())
	rows.add_child(_quality)
	_limit = UiKit.button("")
	_limit.pressed.connect(func() -> void: limit = LIMITS[(LIMITS.find(limit) + 1) % LIMITS.size()]; _apply())
	rows.add_child(_limit)
	rows.add_child(_slider("Volume", 0.0, 1.0, volume, func(v: float) -> void: volume = v; _apply()))
	rows.add_child(_slider("Mouse speed", 0.2, 3.0, sensitivity, func(v: float) -> void: sensitivity = v; _apply()))
	_tips = UiKit.button("")
	_tips.pressed.connect(func() -> void: tips = not tips; _apply())
	var help := HBoxContainer.new()
	help.add_theme_constant_override("separation", 10)
	rows.add_child(help)
	_tips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.add_child(_tips)
	var again := UiKit.button("Show tips again")
	again.pressed.connect(func() -> void: tips = true; tips_again.emit(); _apply())
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.add_child(again)
	_fps = UiKit.button("")
	_fps.pressed.connect(func() -> void: fps = not fps; _apply())
	rows.add_child(_fps)
	rows.add_child(UiKit.wrap("Left mouse: build, take material     Right mouse: put back, give\n1 2 3 or wheel: tools     F: use, gadgets     G: carry     Enter: chat\nE: headlamp     Q: walkie-talkie     Space: jump     F11: fullscreen", 16, UiKit.MUTED, 440))
	var bug := UiKit.button("Report a bug")
	bug.pressed.connect(func() -> void: report.emit())
	rows.add_child(bug)
	var away := UiKit.button("Save and leave")
	away.pressed.connect(func() -> void: leave.emit())
	rows.add_child(away)
	_site = [f2, away, stuck]
	_away = away
	var quit := UiKit.button("Quit")
	quit.pressed.connect(func() -> void: get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit())
	rows.add_child(quit)
	_texts()


## Vom Startbildschirm aus geöffnet: nur Einstellungen
func open(on_site: bool) -> void:
	visible = true
	for b in _site:
		b.visible = on_site
	_site[0].visible = on_site and not tutorial and not sandbox
	for b in _tools:
		b.visible = on_site and sandbox
	_peace.visible = on_site and not tutorial
	refresh()
	_skip.visible = on_site and tutorial and not trained
	_away.text = "Back to the start screen" if tutorial or sandbox else "Save and leave"
	_note.text = "Tutorial. The birdhouse is not saved." if tutorial else "Test build. Your site is saved automatically."
	if sandbox:
		_note.text = "Test world. Nothing here is saved."
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)


## Friedlich gilt für die ganze Baustelle, ändern kann es nur der Host.
func refresh() -> void:
	if _peace == null:
		return
	var now: Array = rules.call()
	_peace.text = "%s%s" % ["Peaceful: On" if now[0] else "Peaceful: Off", "" if now[1] else " (set by host)"]
	_peace.disabled = not now[1]


func _slider(text: String, low: float, high: float, value: float, on_change: Callable) -> Control:
	var h := HBoxContainer.new()
	var l := UiKit.label(text, 19)
	l.custom_minimum_size.x = 150
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	h.add_child(s)
	return h


func _texts() -> void:
	_quality.text = "Graphics: %s" % ["Low", "Medium", "High"][quality]
	_limit.text = "Frame limit: %s" % ("Screen" if limit == 0 else "%d fps" % limit)
	_tips.text = "Tips: %s" % ("On" if tips else "Off")
	_fps.text = "Frame rate: %s" % ("Shown" if fps else "Hidden")


func _apply() -> void:
	_texts()
	changed.emit()
	if save_path:
		var f := ConfigFile.new()
		for k: String in ["quality", "volume", "sensitivity", "tips", "fps", "limit"]:
			f.set_value("game", k, get(k))
		f.save(save_path)
