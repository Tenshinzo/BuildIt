class_name VoicePage
extends VBoxContainer
## Einstellungen zum Sprachchat mit Mikrofontest. Die Werte gehören zum Spieler und liegen in start.gd.

var start: Start
var net: Net
var mic: Mic

var _on := UiKit.button("", 18)
var _test := UiKit.button("Hear myself", 18)
var _meter := ProgressBar.new()


func setup(s: Start, n: Net, m: Mic) -> void:
	start = s
	net = n
	mic = m
	add_theme_constant_override("separation", 9)
	_on.pressed.connect(func() -> void:
		mic.set_enabled(not mic.enabled)
		refresh())
	add_child(Menu.row("Microphone", _on))
	var all := AudioServer.get_input_device_list()
	var d := UiKit.button(AudioServer.input_device, 18)
	d.clip_text = true
	d.disabled = all.size() < 2
	d.pressed.connect(func() -> void:
		start.device = all[(all.find(AudioServer.input_device) + 1) % all.size()]
		AudioServer.input_device = start.device
		d.text = start.device
		start.save_profile())
	add_child(Menu.row("Input device", d))
	for q in [["sense", "Sensitivity"], ["boost", "Microphone gain"], ["voices", "Volume of teammates"]]:
		add_child(Menu.slider(q[1], 0.0, 1.0, start.get(q[0]), func(v: float) -> void:
			start.set(q[0], v)
			start.apply_voice()
			start.save_profile()))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_test.toggle_mode = true
	_test.toggled.connect(mic.set_testing)
	h.add_child(_test)
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 14
	_meter.size_flags_horizontal = SIZE_EXPAND_FILL
	_meter.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(_meter)
	add_child(Menu.row("Microphone test", h))
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_test.button_pressed = false)


func refresh() -> void:
	_on.disabled = not net.active()
	_on.text = ("On" if mic.enabled else "Off") if net.active() else "Off until your site is open for friends"


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_meter.value = mic.level
