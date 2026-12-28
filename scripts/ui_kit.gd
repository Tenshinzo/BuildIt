class_name UiKit
extends RefCounted
## Gemeinsames Aussehen von Anzeige und Fenstern

const INK := Color(0.045, 0.050, 0.065)
const PAPER := Color(0.96, 0.94, 0.89)
const MUTED := Color(0.70, 0.68, 0.64)
const BRASS := Color(0.93, 0.71, 0.36)
const GOOD := Color(0.50, 0.88, 0.56)
const BAD := Color(1.0, 0.45, 0.36)


static func box(alpha := 0.78, pad := 16.0, radius := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(INK, alpha)
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	return b


static func label(text := "", size := 20, color := PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap(text: String, size: int, color: Color, width: float) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.17, 0.18, 0.22), "hover": Color(0.26, 0.27, 0.32), "pressed": Color(0.34, 0.28, 0.17), "disabled": Color(0.10, 0.105, 0.125)}[state]
		s.set_corner_radius_all(7)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		b.add_theme_stylebox_override(state, s)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.47))
	return b


static func euro(v: float) -> String:
	return "€%d" % int(v + 0.001)
