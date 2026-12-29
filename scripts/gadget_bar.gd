class_name GadgetBar
extends PanelContainer
## Unten in der Mitte: das im Rad gewählte Gerät mit Symbol, was die Taste gerade tut und wie man das Rad öffnet.

const GAP := 18.0              ## Abstand zum unteren Rand

var _icon := ModelIcon.new(Vector2(74, 54))
var _what := UiKit.label("", 19, UiKit.PAPER)
var _how := UiKit.label("", 15, UiKit.MUTED)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := UiKit.box(0.55, 6.0, 10)
	b.content_margin_left = 14
	b.content_margin_right = 20
	add_theme_stylebox_override("panel", b)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	add_child(line)
	line.add_child(_icon)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	texts.add_child(_what)
	texts.add_child(_how)
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(GAP))
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


## text: Hinweis aus Gadgets.hint(), nach einer breiten Lücke folgt darin der Hinweis zum Rad
func show_gadget(id: String, text: String) -> void:
	visible = text != ""
	if not visible:
		return
	var parts := text.split(Gadgets.WIDE)
	if _what.text != parts[0]:
		_what.text = parts[0]
		reset_size()
	_how.text = parts[1] if parts.size() > 1 else ""
	_how.visible = _how.text != ""
	_icon.show_model("gadget_" + id, func() -> Node3D:
		var made := Wheel.model(id)
		made[0].rotation.y = made[1]
		return made[0], Vector3(0.38, 0, 0))


## So viel Platz braucht die Anzeige über dem unteren Rand
func height() -> float:
	return size.y + GAP if visible else 0.0
