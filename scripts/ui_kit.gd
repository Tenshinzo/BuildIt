class_name UiKit
extends RefCounted
## Gemeinsames Aussehen von Anzeige und Fenstern: Blaupause als Papier, Warnband,
## Überschriften aus gesägtem Holz, wichtige Knöpfe in Sicherheitsgelb.

const SIGN: Font = preload("res://fonts/LilitaOne-Regular.ttf")      ## gesägte Überschriften und Zahlen

const INK := Color(0.030, 0.095, 0.175)
const PAPER := Color(0.95, 0.97, 1.0)
const MUTED := Color(0.66, 0.79, 0.90)
const SAFETY := Color(1.0, 0.76, 0.10)
const BRASS := SAFETY
const GOOD := Color(0.47, 0.93, 0.62)
const BAD := Color(1.0, 0.47, 0.38)


## Kleines Blatt für Anzeigen. Ab 24 Rand gilt es als großes Fenster und bekommt Warnband.
static func box(alpha := 0.78, pad := 16.0, _radius := 0) -> Sheet:
	var b := Sheet.new()
	b.alpha = alpha
	b.tape = pad >= 24.0
	b.set_content_margin_all(pad)
	if b.tape:
		b.content_margin_top = pad + 14.0
		b.alpha = 0.97
	return b


## Zeile oder Karte auf einem Blatt
static func card(owned := false, pad := 11.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.47, 0.93, 0.62, 0.13) if owned else Color(0.62, 0.84, 1.0, 0.08)
	b.border_color = Color(GOOD if owned else Sheet.LINE, 0.38)
	b.set_border_width_all(1)
	b.set_corner_radius_all(3)
	b.set_content_margin_all(pad)
	b.content_margin_left = pad + 5.0
	return b


static func title(text: String, size := 40) -> WoodText:
	return WoodText.new(text, size)


static func label(text := "", size := 20, color := PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Zahl oder Kurztext in der kräftigen Schilderschrift
static func sign_label(text := "", size := 26, color := PAPER) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", SIGN)
	return l


static func wrap(text: String, size: int, color: Color, width: float) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func _plate(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func button(text: String, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _plate(Color(0.62, 0.84, 1.0, 0.10), Color(Sheet.LINE, 0.45), 1))
	b.add_theme_stylebox_override("hover", _plate(Color(0.62, 0.84, 1.0, 0.24), Color(Sheet.LINE, 0.95), 1))
	b.add_theme_stylebox_override("pressed", _plate(Color(1.0, 0.76, 0.10, 0.22), Color(SAFETY, 0.95), 1))
	b.add_theme_stylebox_override("disabled", _plate(Color(0, 0, 0, 0.10), Color(Sheet.LINE, 0.16), 1))
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", SAFETY)
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.74, 0.84, 0.62))
	return b


## Macht einen Knopf zum wichtigsten im Fenster: gelbes Schild mit dunkler Schrift
static func primary(b: Button) -> Button:
	for q in [["normal", SAFETY], ["hover", Color(1.0, 0.86, 0.36)], ["pressed", Color(0.92, 0.62, 0.04)]]:
		var s := _plate(q[1], Color(0.45, 0.27, 0.0), 0)
		s.border_width_bottom = 4
		b.add_theme_stylebox_override(q[0], s)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color(0.10, 0.075, 0.02))
	b.add_theme_font_override("font", SIGN)
	return b


## Nimmt das gelbe Schild wieder ab
static func plain(b: Button) -> Button:
	var fresh := button("")
	for k: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, fresh.get_theme_stylebox(k))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fresh.get_theme_color(k))
	b.remove_theme_font_override("font")
	fresh.free()
	return b


## Geldbetrag im laufenden Text. Die Währung sind Schraubenmuttern.
static func nuts(v: float) -> String:
	return ("%.1f nuts" if v < 10.0 else "%.0f nuts") % v
