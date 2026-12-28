class_name Start
extends PanelContainer
## Startbildschirm und Mehrspieler-Fenster: Name und Helm, Baustellen, Beitreten, Freunde einladen.
## Zeigt nur an und meldet Wünsche über Signale, die Arbeit macht main.gd.

signal play(what: Dictionary)      ## {"load": id}, {"new": Name}, {"code": …} oder {"address": …, "port": …}
signal profile_changed
signal settings
signal invite                      ## Baustelle für Freunde öffnen
signal close_site                  ## nicht mehr für Freunde offen
signal kick(pid: int)
signal skip                        ## Tutorial überspringen
signal back                        ## zurück ins Spiel

const PROFILE := "user://player.cfg"

var player_name := "Builder"
var color := 0
var key := ""
var trained := false               ## Tutorial geschafft oder übersprungen, erst dann geht der Mehrspieler
var sense := 0.85                  ## Empfindlichkeit des Mikrofons, 0 bis 1
var boost := 0.5                   ## Verstärkung, 0.5 ist unverändert
var voices := 0.5                  ## Lautstärke der Mitspieler, 0.5 ist unverändert
var device := "Default"
var mic: Mic
var last := ""                     ## zuletzt gespielte Baustelle
var profile_path := PROFILE
var page := ""
var net: Net
var online: Online
var lan: Lan

var _rows := VBoxContainer.new()
var _status := UiKit.wrap("", 18, UiKit.BRASS, 520)
var _near: VBoxContainer
var _sure := ""
var _meter: ProgressBar
var _echo := VoiceOut.new()        ## Mikrofontest: sich selbst hören


func load_profile() -> void:
	var f := ConfigFile.new()
	if f.load(profile_path) == OK:
		player_name = Net.clean(str(f.get_value("player", "name", "")), Net.NAME_LENGTH)
		color = clampi(int(f.get_value("player", "color", 0)), 0, Robot.COLORS.size() - 1)
		key = str(f.get_value("player", "key", ""))
		sense = clampf(float(f.get_value("voice", "sense", sense)), 0.0, 1.0)
		boost = clampf(float(f.get_value("voice", "boost", boost)), 0.0, 1.0)
		voices = clampf(float(f.get_value("voice", "voices", voices)), 0.0, 1.0)
		device = str(f.get_value("voice", "device", device))
		last = str(f.get_value("player", "last", ""))
		trained = bool(f.get_value("player", "trained", false))
	if player_name.is_empty():
		player_name = "Builder"
	if key.length() != 32:
		key = Saves.new_id()
		save_profile()


func save_profile() -> void:
	if key.is_empty():      # Testlauf ohne Profil
		return
	var f := ConfigFile.new()
	for k: String in ["key", "color", "last", "trained"]:
		f.set_value("player", k, get(k))
	f.set_value("player", "name", player_name)
	for k: String in ["sense", "boost", "voices", "device"]:
		f.set_value("voice", k, get(k))
	f.save(profile_path)


func setup(n: Net, o: Online, l: Lan, m: Mic) -> void:
	mic = m
	_echo.bus = Sounds.VOICES
	add_child(_echo)
	mic.packet.connect(func(data: PackedByteArray) -> void:
		if mic.testing:
			_echo.push(data))
	if device in AudioServer.get_input_device_list():
		AudioServer.input_device = device
	_apply_voice()
	net = n
	online = o
	lan = l
	visible = false
	add_theme_stylebox_override("panel", UiKit.box(0.94, 28.0, 14))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	add_child(all)
	_rows.add_theme_constant_override("separation", 10)
	_rows.custom_minimum_size.x = 520
	all.add_child(_rows)
	all.add_child(_status)
	_status.visible = false
	lan.found.connect(func() -> void:
		if page == "join":
			_fill_near())
	net.changed.connect(func() -> void:
		if visible and page == "friends":
			show_page("friends"))


## Meldung unten im Fenster, bleibt bis zur nächsten Seite
func say(text: String) -> void:
	_status.text = text
	_status.visible = text != ""


func show_page(which: String) -> void:
	page = which
	visible = true
	_sure = ""
	say("")
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	lan.search(which == "join")
	if mic.testing:
		mic.set_testing(false)
	call("_" + which)
	_shrink.call_deferred()


func _shrink() -> void:
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func close() -> void:
	visible = false
	page = ""
	lan.search(false)
	if mic.testing:
		mic.set_testing(false)


# --- Bausteine ---

func _title(text: String, sub := "") -> void:
	_rows.add_child(UiKit.label(text, 32, UiKit.BRASS))
	if sub:
		_rows.add_child(UiKit.wrap(sub, 17, UiKit.MUTED, 520))


func _button(text: String, what: Callable, into: Control = _rows) -> Button:
	var b := UiKit.button(text)
	b.pressed.connect(what)
	into.add_child(b)
	return b


func _line() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_rows.add_child(h)
	return h


func _field(into: Control, text: String, hint: String, length: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = length
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 20)
	var s := UiKit.box(1.0, 9.0, 7)
	s.bg_color = Color(0.10, 0.105, 0.13)
	s.set_border_width_all(1)
	s.border_color = Color(1, 1, 1, 0.16)
	var on: StyleBoxFlat = s.duplicate()
	on.border_color = UiKit.BRASS
	e.add_theme_stylebox_override("normal", s)
	e.add_theme_stylebox_override("focus", on)
	into.add_child(e)
	return e


# --- Seiten ---

func _title_page_worlds() -> Dictionary:
	var all := Saves.all()
	for w in all:
		if w.id == last:
			return w
	return all[0] if not all.is_empty() else {}


func _main() -> void:
	_title("BuildIt", "Build one gigantic building, alone or with friends.")
	var h := _line()
	var l := UiKit.label("Name", 19)
	l.custom_minimum_size.x = 90
	h.add_child(l)
	var e := _field(h, player_name, "Your name", Net.NAME_LENGTH)
	e.text_changed.connect(func(t: String) -> void:
		var clean := Net.clean(t, Net.NAME_LENGTH)
		player_name = clean if clean else "Builder"
		save_profile()
		profile_changed.emit())
	h = _line()
	l = UiKit.label("Helmet", 19)
	l.custom_minimum_size.x = 90
	h.add_child(l)
	var chips: Array[Button] = []
	for i in Robot.COLORS.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(42, 34)
		b.tooltip_text = Robot.COLOR_NAMES[i]
		chips.append(b)
		h.add_child(b)
	var paint := func() -> void:
		for i in chips.size():
			var s := StyleBoxFlat.new()
			s.bg_color = Robot.COLORS[i]
			s.set_corner_radius_all(7)
			s.set_border_width_all(4 if i == color else 0)
			s.border_color = Color.WHITE if i != 4 else UiKit.BRASS
			for state: String in ["normal", "hover", "pressed"]:
				chips[i].add_theme_stylebox_override(state, s)
	for i in chips.size():
		chips[i].pressed.connect(func() -> void:
			color = i
			paint.call()
			save_profile()
			profile_changed.emit())
	paint.call()
	var recent := _title_page_worlds()
	if not trained:
		_rows.add_child(UiKit.wrap("Start with a birdhouse. In about five minutes you learn every tool. After that you can build with friends.", 18, UiKit.PAPER, 520))
		_button("Build the birdhouse", func() -> void: play.emit({"tutorial": true})).add_theme_color_override("font_color", UiKit.BRASS)
		if recent:
			_button("Continue  “%s”" % Net.clean(str(recent.name), 30), func() -> void: play.emit({"load": recent.id}))
		_button("Skip tutorial", func() -> void: skip.emit())
		_button("Settings", func() -> void: settings.emit())
		_button("Quit", func() -> void: get_tree().quit())
		return
	if recent:
		var b := _button("Continue  “%s”" % Net.clean(str(recent.name), 30), func() -> void: play.emit({"load": recent.id}))
		b.add_theme_color_override("font_color", UiKit.BRASS)
	else:
		_button("Start building", func() -> void: play.emit({"new": "My first house"})).add_theme_color_override("font_color", UiKit.BRASS)
	_button("Building sites", show_page.bind("worlds"))
	_button("Join friends", show_page.bind("join"))
	_button("Tutorial", func() -> void: play.emit({"tutorial": true}))
	_button("Settings", func() -> void: settings.emit())
	_button("Quit", func() -> void: get_tree().quit())


func _worlds() -> void:
	_title("Building sites", "One site for each group. Sites you built on with friends are kept here too, so any of you can open them again.")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var all := Saves.all()
	scroll.custom_minimum_size.y = minf(all.size() * 74.0, 370.0)
	_rows.add_child(scroll)
	for w in all:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		list.add_child(h)
		var names := (w.people.values() as Array).map(func(p: Dictionary) -> String: return Net.clean(str(p.get("name", "")), Net.NAME_LENGTH))
		var who := ", ".join(names.slice(0, 4))
		var b := _button("%s\n%d %% built   |   %s   |   %s" % [Net.clean(str(w.name), 30), roundi(float(w.part) * 100.0), Saves.when(int(w.saved)), who], func() -> void: play.emit({"load": w.id}), h)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.clip_text = true
		b.custom_minimum_size.y = 64
		var x := UiKit.button("Delete", 16)
		h.add_child(x)
		x.pressed.connect(func() -> void:
			if _sure != w.id:       # erst nachfragen
				_sure = w.id
				x.text = "Sure?"
				x.add_theme_color_override("font_color", UiKit.BAD)
				return
			Saves.discard(w.id)
			show_page("worlds")
			say("“%s” is in the recycle bin" % Net.clean(str(w.name), 30)))
	var h := _line()
	var e := _field(h, "", "Name of a new site", 30)
	var start := func(_t := "") -> void:
		var n := Net.clean(e.text, 30)
		play.emit({"new": n if n else "New site"})
	e.text_submitted.connect(start)
	_button("Create", start, h)
	_button("Back", show_page.bind("main"))


func _join() -> void:
	_title("Join friends", "Ask your friend for the code. It is shown in the menu under Friends.")
	var h := _line()
	var e := _field(h, "", "Code, for example K7M2QX", 12)
	var go := func(_t := "") -> void:
		var code := Online.tidy(e.text)
		if code.is_empty():
			say("A code has 6 letters and digits")
		elif not Online.available():
			say("Online play is not set up yet. In the same network your friend shows up below")
		else:
			play.emit({"code": code})
	e.text_submitted.connect(go)
	_button("Join", go, h)
	e.ready.connect(e.grab_focus)
	_rows.add_child(UiKit.label("In your network", 17, UiKit.MUTED))
	_near = VBoxContainer.new()
	_near.add_theme_constant_override("separation", 8)
	_rows.add_child(_near)
	_fill_near()
	_button("Back", show_page.bind("main"))


func _fill_near() -> void:
	for c in _near.get_children():
		_near.remove_child(c)
		c.queue_free()
	for s: Dictionary in lan.sessions.values():
		if s.protocol != Net.PROTOCOL:
			_near.add_child(UiKit.label("%s   (different game version)" % s.name, 17, UiKit.MUTED))
			continue
		_button("%s   |   %d of %d players" % [s.name, s.players, Net.MAX_PLAYERS], func() -> void:
			play.emit({"code": s.code} if s.port == 0 else {"address": s.address, "port": s.port}), _near)
	if _near.get_child_count() == 0:
		_near.add_child(UiKit.label("Searching ...", 18, UiKit.MUTED))
	_shrink.call_deferred()


func _wait() -> void:
	_title("Joining ...", "Connecting to your friend.")
	_button("Cancel", func() -> void:
		online.stop()
		net.leave()
		show_page("main"))


## Nach dem Vogelhaus
func _graduate() -> void:
	_title("Well done!", "You know every tool now. The birdhouse was practice, so its money and upgrades stay here. You can host your own site or join your friends.")
	_button("Build a house", func() -> void: play.emit({"new": "My first house" if Saves.all().is_empty() else "New site"})).add_theme_color_override("font_color", UiKit.BRASS)
	_button("Start screen", func() -> void: play.emit({}))
	_button("Look at the birdhouse a little longer", func() -> void: back.emit())


func _friends() -> void:
	if not trained:
		_title("Friends", "Finish the birdhouse first, or skip it on the start screen. Then you can open your site for friends.")
		_button("Back to the site", func() -> void: back.emit())
		return
	if net.state == Net.SOLO:
		_title("Friends", "Open this site and up to %d friends can build with you. The money is shared, tools and upgrades belong to the player who buys them." % (Net.MAX_PLAYERS - 1))
		_button("Open for friends", func() -> void:
			say("Opening ...")
			invite.emit())
	else:
		_title("Friends", "“%s”" % net.world_name)
		if net.state == Net.HOST and online.code:
			var h := _line()
			var l := UiKit.label(online.code, 40)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			_button("Copy code", func() -> void:
				DisplayServer.clipboard_set(online.code)
				say("Copied. Your friends enter it under Join friends"), h)
		elif net.state == Net.HOST:
			_rows.add_child(UiKit.wrap("Open in your network. Friends in the same Wi-Fi find this site under Join friends.", 18, UiKit.PAPER, 520))
		for pid: int in net.people:
			var h := _line()
			var chip := ColorRect.new()
			chip.color = Robot.COLORS[net.people[pid].color]
			chip.custom_minimum_size = Vector2(26, 26)
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(chip)
			var l := UiKit.label(net.people[pid].name + ("   (you)" if pid == net.player.pid else ""), 20)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			if pid != net.player.pid:
				var q := UiKit.button("Unmute" if net.muted.has(pid) else "Mute", 15)
				q.pressed.connect(func() -> void:
					if not net.muted.erase(pid):
						net.muted[pid] = true
					show_page("friends"))
				h.add_child(q)
			if net.state == Net.HOST and pid != net.player.pid:
				var b := UiKit.button("Remove", 15)
				b.pressed.connect(func() -> void: kick.emit(pid))
				h.add_child(b)
		if net.state == Net.HOST:
			_button("Close for friends", func() -> void: close_site.emit())
	_button("Voice chat", show_page.bind("voice"))
	_button("Back to the site", func() -> void: back.emit())


# --- Sprachchat ---

func _apply_voice() -> void:
	mic.threshold = lerpf(0.12, 0.003, sqrt(sense))
	mic.gain = pow(boost * 2.0, 1.5)
	Sounds.set_voices(voices)


func _voice() -> void:
	_title("Voice chat", "Players near you hear you best, beyond %d m nobody does. The microphone is always off after starting the game. Press V on the site to switch it." % int(Net.VOICE_END))
	var b := _button("", func() -> void: pass)
	var text := func() -> void: b.text = "Microphone: %s" % ("On" if mic.enabled else "Off")
	text.call()
	b.disabled = not net.active()
	b.pressed.connect(func() -> void:
		mic.set_enabled(not mic.enabled)
		text.call())
	if b.disabled:
		_rows.add_child(UiKit.label("It can be switched on once your site is open for friends.", 16, UiKit.MUTED))
	var all := AudioServer.get_input_device_list()
	var d := _button("Device: %s" % AudioServer.input_device, func() -> void: pass)
	d.clip_text = true
	d.pressed.connect(func() -> void:
		device = all[(all.find(AudioServer.input_device) + 1) % all.size()]
		AudioServer.input_device = device
		d.text = "Device: %s" % device
		save_profile())
	d.disabled = all.size() < 2
	for q in [["sense", "Sensitivity"], ["boost", "Microphone gain"], ["voices", "Other voices"]]:
		var h := _line()
		var l := UiKit.label(q[1], 19)
		l.custom_minimum_size.x = 170
		h.add_child(l)
		var s := HSlider.new()
		s.max_value = 1.0
		s.step = 0.05
		s.value = get(q[0])
		s.focus_mode = Control.FOCUS_NONE
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(v: float) -> void:
			set(q[0], v)
			_apply_voice()
			save_profile())
		h.add_child(s)
	var h := _line()
	var t := UiKit.button("Test: hear myself", 18)
	t.toggle_mode = true
	t.toggled.connect(mic.set_testing)
	h.add_child(t)
	_meter = ProgressBar.new()
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 14
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_meter)
	_rows.add_child(UiKit.label("Headphones prevent an echo.", 16, UiKit.MUTED))
	_button("Back", show_page.bind("friends"))


func _process(_delta: float) -> void:
	if visible and page == "voice" and is_instance_valid(_meter):
		_meter.value = mic.level
