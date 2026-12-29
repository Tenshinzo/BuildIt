class_name WoodText
extends Control
## Überschrift aus gesägten Holzbuchstaben mit dicker, dunkler Sägekante. Mit metal aus gebürstetem Stahl.

static var _mat: ShaderMaterial

var text := "":
	set(v):
		if v != text:
			text = v
			_fit()
var size_px := 40:
	set(v):
		size_px = v
		_fit()
var tint := Color.WHITE:
	set(v):
		tint = v
		_face.queue_redraw()
var align := HORIZONTAL_ALIGNMENT_LEFT

var metal := false
var _face := Control.new()


func _init(t := "", px := 40, steel := false) -> void:
	metal = steel
	size_px = px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/wood_text.gdshader")
		_mat.set_shader_parameter("wood", load("res://textures/oak_a.webp"))
	_face.material = _mat
	if metal:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/metal_text.gdshader")
		m.set_shader_parameter("iron", load("res://textures/iron_a.webp"))
		m.set_shader_parameter("tall", UiKit.SIGN.get_ascent(px) * 1.05)
		_face.material = m
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_face)
	add_child(_face)
	resized.connect(_face.queue_redraw)
	text = t


func _depth() -> int:
	return maxi(2, roundi(size_px * 0.085))


func _width() -> float:
	return UiKit.SIGN.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x


func _fit() -> void:
	custom_minimum_size = Vector2(_width() + _depth() + 2.0, UiKit.SIGN.get_height(size_px) + _depth())
	queue_redraw()
	_face.queue_redraw()


func _at() -> Vector2:
	var x := 0.0
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x = (size.x - _width()) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x = size.x - _width() - _depth()
	return Vector2(x, UiKit.SIGN.get_ascent(size_px))


func _draw() -> void:
	var p := _at()
	var d := _depth()
	draw_string_outline(UiKit.SIGN, p + Vector2(d * 0.7, d * 1.6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, d, Color(0, 0, 0, 0.30))
	var deep := Color(0.09, 0.10, 0.12) if metal else Color(0.26, 0.13, 0.05)
	var near := Color(0.30, 0.33, 0.37) if metal else Color(0.40, 0.21, 0.08)
	for i in range(d, 0, -1):
		draw_string(UiKit.SIGN, p + Vector2(i * 0.55, i), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, deep.lerp(near, 1.0 - float(i) / d))
	draw_string(UiKit.SIGN, p + Vector2(-0.8, -1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1.0, 1.0, 1.0) if metal else Color(1.0, 0.90, 0.70))


func _draw_face() -> void:
	_face.draw_string(UiKit.SIGN, _at(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)
