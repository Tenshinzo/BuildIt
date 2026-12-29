class_name Menu
extends PanelContainer
## Pausenmenü und Einstellungen in Kategorien: links die Schilder, rechts die Seite dazu.
## Dasselbe Fenster öffnet auch der Startbildschirm, dann ohne alles, was eine Baustelle braucht.

signal closed
signal changed
signal tips_again
signal skip
signal friends
signal leave
signal report
signal unstuck
signal peace                      ## Schubsen erlauben oder verbieten
signal full                       ## Vollbild an oder aus
signal results                    ## Tafel mit den Werten noch einmal zeigen
signal unlock                     ## nur in der Testwelt
signal restart

const SAVE := "user://settings.cfg"
const LIMITS: Array[int] = [0, 60, 90, 120]
const TABS: Array[String] = ["Game", "Controls", "Video", "Audio", "Team"]
const PAGE := Vector2(680, 540)
const KEPT: Array[String] = ["quality", "volume", "work", "nature", "sensitivity", "invert", "tips", "fps", "limit"]

var quality := 2
var volume := 0.8
var work := 1.0         ## Werkzeuge und Schritte
var nature := 1.0       ## Wind, Vögel und Grillen
var sensitivity := 1.0
var invert := false
var tips := true
var fps := true
var limit := 0          ## höchstens so viele Bilder je Sekunde, 0: so viele wie der Bildschirm zeigt
var save_path := SAVE

var tab := "Game"
var rules := func() -> Array: return [false, true]      ## [friedlich, darf ich das ändern]
var tutorial := false       ## im Vogelhaus: überspringen statt Freunde
var trained := false
var sandbox := false        ## Testwelt
var extra := {}             ## weitere Seiten, Name -> Inhalt. Nur beim Start aus dem Projektordner, siehe main.gd
var voice := VoicePage.new()
var net: Net
var online: Online

var _pages := {}
var _side := {}
var _on_site := false
var _quality: Button
var _limit: Button
var _full: Button
var _fps: Button
var _tips: Button
var _invert: Button
var _skip: Button
var _away: Button
var _peace: Button
var _friends: Button
var _go: Button
var _results: Button
var _note := UiKit.label("", 17, UiKit.MUTED)
var _tools: Array[Control] = []   ## nur in der Testwelt
var _site: Array[Control] = []    ## nur auf einer Baustelle sinnvoll
var _team := VBoxContainer.new()
var _keys := {}                   ## Handlung -> Knopf
var _key_note := UiKit.label("", 17, UiKit.BRASS)
var _asked := ""                  ## für diese Handlung wird gerade eine Taste gesucht


func setup() -> void:
	visible = false
	var f := ConfigFile.new()
	if save_path:
		f.load(save_path)
	quality = clampi(int(f.get_value("game", "quality", quality)), 0, 2)
	for k: String in ["volume", "work", "nature"]:
		set(k, clampf(float(f.get_value("game", k, get(k))), 0.0, 1.0))
	sensitivity = clampf(float(f.get_value("game", "sensitivity", sensitivity)), 0.2, 3.0)
	for k: String in ["invert", "tips", "fps"]:
		set(k, bool(f.get_value("game", k, get(k))))
	limit = int(f.get_value("game", "limit", limit))
	if limit not in LIMITS:
		limit = 0
	Keys.load_from(f)

	add_theme_stylebox_override("panel", UiKit.box(0.96, 28.0, 14))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 230
	left.add_theme_constant_override("separation", 9)
	cols.add_child(left)
	left.add_child(UiKit.title("BuildIt", 50))
	left.add_child(UiKit.label("Version %s" % Updater.current(), 16, UiKit.MUTED))
	_go = _button(left, "Continue", func() -> void: closed.emit())
	UiKit.primary(_go)
	left.add_child(_gap(6))
	for t in TABS + extra.keys():
		var b := _button(left, t, show_tab.bind(t))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiKit.SIGN)
		b.add_theme_font_size_override("font_size", 23)
		_side[t] = b
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(push)
	_away = _button(left, "Save and leave", func() -> void: leave.emit())
	_button(left, "Quit", func() -> void: get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit())
	var right := MarginContainer.new()
	right.custom_minimum_size = PAGE
	cols.add_child(right)
	for t in TABS + extra.keys():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		page.add_child(UiKit.title(t, 40))
		right.add_child(page)
		_pages[t] = page
		if extra.has(t):
			page.add_child(extra[t])
	_game(_pages.Game)
	_controls(_pages.Controls)
	_video(_pages.Video)
	_pages.Audio.add_child(slider("Master volume", 0.0, 1.0, volume, func(v: float) -> void: volume = v; _apply()))
	_pages.Audio.add_child(slider("Tools and steps", 0.0, 1.0, work, func(v: float) -> void: work = v; _apply()))
	_pages.Audio.add_child(slider("Wind and birds", 0.0, 1.0, nature, func(v: float) -> void: nature = v; _apply()))
	_pages.Audio.add_child(_heading("Voice chat"))
	_pages.Audio.add_child(voice)
	_pages.Audio.add_child(UiKit.wrap("Players near you hear you best, beyond %d m nobody does. The microphone is always off after starting the game. Headphones prevent an echo." % int(Net.VOICE_END), 16, UiKit.MUTED, PAGE.x))
	_team.add_theme_constant_override("separation", 10)
	_pages.Team.add_child(_team)
	_site = [_away]
	show_tab("Game")
	_texts()


# --- Seiten ---

func _game(p: VBoxContainer) -> void:
	p.add_child(_note)
	_skip = _button(p, "Skip tutorial", func() -> void: skip.emit())
	_results = _button(p, "Show the results", func() -> void: results.emit())
	_results.visible = false
	var stuck := _button(p, "Unstuck: take me to free ground", func() -> void: unstuck.emit())
	_site.append(stuck)
	stuck.set_meta("site", true)
	_tools = [_button(p, "Unlock all upgrades", func() -> void: unlock.emit()), _button(p, "Start the parts over", func() -> void: restart.emit())]
	_tips = _pick(p, "Tips", func() -> void: tips = not tips)
	var again := UiKit.button("Show again", 18)
	again.pressed.connect(func() -> void: tips = true; tips_again.emit(); _apply())
	p.add_child(row("Tips you have already seen", again))
	var bug := UiKit.button("Report a bug", 18)
	bug.pressed.connect(func() -> void: report.emit())
	p.add_child(row("Something broken?", bug))


func _controls(p: VBoxContainer) -> void:
	p.add_child(slider("Mouse speed", 0.2, 3.0, sensitivity, func(v: float) -> void: sensitivity = v; _apply()))
	_invert = _pick(p, "Up and down", func() -> void: invert = not invert)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	p.add_child(cols)
	var sides: Array[VBoxContainer] = []
	for i in 2:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(v)
		sides.append(v)
	for i in Keys.LIST.size():
		var g: Array = Keys.LIST[i]
		var side := sides[0 if i < 2 else 1]
		side.add_child(UiKit.label(g[0], 16, UiKit.BRASS))
		for a: Array in g[1]:
			var b := UiKit.button("", 15)
			b.custom_minimum_size = Vector2(112, 0)
			for s: String in ["normal", "hover", "pressed"]:
				var box: StyleBoxFlat = b.get_theme_stylebox(s).duplicate()
				box.content_margin_top = 2
				box.content_margin_bottom = 2
				box.content_margin_left = 6
				box.content_margin_right = 6
				b.add_theme_stylebox_override(s, box)
			b.pressed.connect(_ask.bind(a[0]))
			_keys[a[0]] = b
			var h := HBoxContainer.new()
			var l := UiKit.label(a[1], 16)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			h.add_child(b)
			side.add_child(h)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	p.add_child(foot)
	_key_note.custom_minimum_size.x = 420
	_key_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_note.custom_minimum_size.y = 44
	foot.add_child(_key_note)
	var back := UiKit.button("Reset keys", 16)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_asked = ""
		Keys.reset()
		_key_text("All keys are back to the default")
		_apply())
	foot.add_child(back)


func _video(p: VBoxContainer) -> void:
	_quality = _pick(p, "Graphics", func() -> void: quality = (quality + 1) % 3)
	_full = _pick(p, "Window", func() -> void: full.emit())
	_limit = _pick(p, "Frame limit", func() -> void: limit = LIMITS[(LIMITS.find(limit) + 1) % LIMITS.size()])
	_fps = _pick(p, "Frame rate display", func() -> void: fps = not fps)
	p.add_child(UiKit.wrap("Low is for laptops and older graphics cards. High adds soft light, reflections and thicker grass.", 16, UiKit.MUTED, PAGE.x))


## Verbindung, Mitspieler und Regeln. Wird bei jeder Änderung neu gefüllt.
func _fill_team() -> void:
	for c in _team.get_children():
		_team.remove_child(c)
		c.queue_free()
	_peace = null
	_friends = null
	if not _on_site or tutorial or sandbox:
		_team.add_child(UiKit.wrap("The tutorial is for one player. Afterwards you can build with friends." if tutorial else "The test world is for one player." if sandbox else "Open one of your building sites first. Then you can invite friends here.", 18, UiKit.PAPER, PAGE.x))
		if not sandbox:
			return
	if net and not sandbox:
		var n := net.people.size()
		var how := "Only you. Nobody can join yet."
		if net.state == Net.HOST:
			how = "Open for friends, %d of %d players" % [n, Net.MAX_PLAYERS]
		elif net.state == Net.GUEST:
			how = "Visiting “%s”, %d of %d players" % [net.world_name, n, Net.MAX_PLAYERS]
		_team.add_child(row("Connection", UiKit.label(how, 18)))
		if net.state == Net.HOST and online and online.code:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 14)
			h.add_child(UiKit.sign_label(online.code, 28, UiKit.BRASS))
			var copy := UiKit.button("Copy", 16)
			copy.pressed.connect(func() -> void:
				DisplayServer.clipboard_set(online.code)
				copy.text = "Copied")
			h.add_child(copy)
			_team.add_child(row("Invite code", h))
		_friends = _button(_team, "Friends: invite, close or remove" if net.state == Net.HOST else "Friends: open this site" if net.state == Net.SOLO else "Friends", func() -> void: friends.emit())
		for pid: int in net.people:
			if pid == net.player.pid:
				continue
			var m := UiKit.button("Unmute" if net.muted.has(pid) else "Mute", 16)
			m.pressed.connect(func() -> void:
				if not net.muted.erase(pid):
					net.muted[pid] = true
				m.text = "Unmute" if net.muted.has(pid) else "Mute")
			_team.add_child(row(net.people[pid].name, m, Robot.COLORS[net.people[pid].color].lerp(Color.WHITE, 0.3)))
	_peace = _button(_team, "", func() -> void: peace.emit())
	_team.add_child(UiKit.wrap("Peaceful on: nobody can shove teammates with the hammer or the sniper rifle.", 16, UiKit.MUTED, PAGE.x))
	_peace_text()


# --- Öffnen und Auffrischen ---

## Vom Startbildschirm aus geöffnet: nur Einstellungen
func open(on_site: bool, at := "") -> void:
	visible = true
	_on_site = on_site
	_asked = ""
	_key_note.text = ""
	for b in _site:
		b.visible = on_site
	for b in _tools:
		b.visible = on_site and sandbox
	_go.text = "Continue" if on_site else "Back"
	_skip.visible = on_site and tutorial and not trained
	_away.text = "Back to the start screen" if tutorial or sandbox else "Save and leave"
	_note.text = "Tutorial. The birdhouse is not saved." if tutorial else "Your site is saved automatically."
	if sandbox:
		_note.text = "Test world. Nothing here is saved."
	_note.visible = on_site
	refresh()
	_texts()
	show_tab(at if at else tab)
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func show_tab(which: String) -> void:
	tab = which
	_asked = ""
	_show_keys()
	for t: String in _pages:
		_pages[t].visible = t == which
		if t == which:
			UiKit.primary(_side[t])
		else:
			UiKit.plain(_side[t])
			_side[t].add_theme_font_override("font", UiKit.SIGN)


## Neues von der Verbindung. Friedlich gilt für die ganze Baustelle, ändern kann es nur der Host.
func refresh() -> void:
	if _pages.is_empty():
		return
	_fill_team()
	if net:
		voice.refresh()


func finished(on: bool) -> void:
	_results.visible = on


func _peace_text() -> void:
	var now: Array = rules.call()
	_peace.text = "%s%s" % ["Peaceful: On" if now[0] else "Peaceful: Off", "" if now[1] else " (set by host)"]
	_peace.disabled = not now[1]


# --- Tasten ---

func _ask(id: String) -> void:
	_asked = id
	_key_text("Press a key for “%s”. Esc cancels" % Keys.title(id))


func _key_text(t: String) -> void:
	_key_note.text = t
	_show_keys()


func _show_keys() -> void:
	for id: String in _keys:
		_keys[id].text = "..." if id == _asked else Keys.label(id)
		_keys[id].add_theme_color_override("font_color", UiKit.BRASS if id == _asked else UiKit.PAPER)


func _input(event: InputEvent) -> void:
	if _asked == "" or not is_visible_in_tree():
		return
	var code := 0
	if event is InputEventKey and event.pressed and not event.echo:
		code = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_asked = ""
			_key_text("")
			return
		code = -event.button_index
	if code == 0:
		return
	get_viewport().set_input_as_handled()
	var id := _asked
	if code == KEY_ESCAPE:
		_asked = ""
		_key_text("")
		return
	if not Keys.allowed(code):
		_key_text("This one can not be used. Press another key")
		return
	_asked = ""
	var other := Keys.bind(id, code)
	if other:
		_key_text("%s was already in use. “%s” is now on %s" % [Keys.label(id), Keys.title(other), Keys.label(other)])
	else:
		_key_text("")
	_apply()


# --- Bausteine ---

func _button(into: Control, text: String, what: Callable) -> Button:
	var b := UiKit.button(text, 19)
	b.pressed.connect(what)
	into.add_child(b)
	return b


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func _heading(text: String) -> Label:
	return UiKit.sign_label(text, 22, UiKit.BRASS)


## Zeile mit einem Knopf, der bei jedem Klick den nächsten Wert zeigt
func _pick(into: Control, text: String, what: Callable) -> Button:
	var b := UiKit.button("", 18)
	b.pressed.connect(func() -> void: what.call(); _apply())
	into.add_child(row(text, b))
	return b


static func row(text: String, what: Control, color := UiKit.PAPER) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 38
	var l := UiKit.label(text, 19, color)
	l.custom_minimum_size.x = 260
	h.add_child(l)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(what)
	return h


static func slider(text: String, low: float, high: float, value: float, on_change: Callable) -> Control:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	return row(text, s)


func _texts() -> void:
	_quality.text = ["Low", "Medium", "High"][quality]
	_limit.text = "Same as the screen" if limit == 0 else "%d fps" % limit
	_tips.text = "On" if tips else "Off"
	_fps.text = "Shown" if fps else "Hidden"
	_invert.text = "Inverted" if invert else "Normal"
	_full.text = "Fullscreen" if is_inside_tree() and get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "Window"
	_show_keys()


func _apply() -> void:
	changed.emit()
	_texts()
	if save_path:
		var f := ConfigFile.new()
		for k in KEPT:
			f.set_value("game", k, get(k))
		Keys.save_to(f)
		f.save(save_path)
