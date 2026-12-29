class_name Chat
extends PanelContainer
## Textchat unten links: neue Zeilen erscheinen und verblassen, beim Schreiben bleiben die letzten stehen.
## Fremder Text wird nur als reiner Text gezeigt, Formatierung wirkt nicht.

signal sent(text: String)
signal closed

const LINES := 9
const STAY := 9.0
const WIDTH := 470.0

var typing := false

var _box := VBoxContainer.new()
var _edit := LineEdit.new()
var _sheet := UiKit.box(0.80, 12.0)
var _bare := StyleBoxEmpty.new()


func _ready() -> void:
	name = "Chat"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_left = 16
	offset_right = 16 + WIDTH + 24
	offset_top = -116
	offset_bottom = -116
	_bare.set_content_margin_all(12)
	add_theme_stylebox_override("panel", _bare)
	var rows := VBoxContainer.new()
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 2)
	rows.add_child(_box)
	_edit.max_length = Net.CHAT_LENGTH
	_edit.placeholder_text = "Message to everybody"
	_edit.add_theme_font_size_override("font_size", 19)
	var s := UiKit.card(false, 7.0)
	var on: StyleBoxFlat = s.duplicate()
	on.border_color = UiKit.BRASS
	_edit.add_theme_stylebox_override("normal", s)
	_edit.add_theme_stylebox_override("focus", on)
	_edit.visible = false
	_edit.gui_input.connect(_on_key)
	rows.add_child(_edit)


func _process(delta: float) -> void:
	for l: RichTextLabel in _box.get_children():
		var age: float = l.get_meta("age") + delta
		l.set_meta("age", age)
		l.modulate.a = 1.0 if typing else clampf(STAY - age, 0.0, 1.0)
	if typing and not _edit.is_editing():      # ein Klick daneben nimmt dem Feld sonst die Tasten weg
		_edit.edit()


func open() -> void:
	typing = true
	add_theme_stylebox_override("panel", _sheet)
	_edit.text = ""
	_edit.visible = true
	_edit.edit()


func close() -> void:
	if not typing:
		return
	typing = false
	_edit.unedit()
	_edit.release_focus()
	_edit.visible = false
	add_theme_stylebox_override("panel", _bare)
	closed.emit()


func _on_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var key: Key = event.keycode if event.keycode else event.physical_keycode
	if key not in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		return
	_edit.accept_event()
	if event.echo:               # wer Enter zum Öffnen lange hält, soll das Feld nicht gleich wieder schließen
		return
	if key != KEY_ESCAPE and _edit.text.strip_edges():
		sent.emit(_edit.text)
	close()


func add(who: String, text: String, color: Color) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = false
	l.fit_content = true
	l.scroll_active = false
	l.custom_minimum_size.x = WIDTH
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", 18)
	l.add_theme_color_override("default_color", UiKit.PAPER)
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.push_color(color.lerp(Color.WHITE, 0.35))
	l.add_text(who + ":  ")
	l.pop()
	l.add_text(text)             # add_text() deutet keine Formatierung
	l.set_meta("age", 0.0)
	_box.add_child(l)
	if _box.get_child_count() > LINES:
		_box.get_child(0).free()
