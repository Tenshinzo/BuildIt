class_name Purse
extends HBoxContainer
## Geldbetrag: eine Schraubenmutter und daneben die Zahl aus gebürstetem Stahl.

static var _nut: ImageTexture

var _number: WoodText

var amount := -1.0:
	set(v):
		amount = v
		_number.text = str(int(v + 0.001))


func _init(px := 40) -> void:
	add_theme_constant_override("separation", roundi(px * 0.22))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = nut()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * px * 0.92
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	_number = WoodText.new("", px, true)
	add_child(_number)
	amount = 0.0


## Bild einer Sechskantmutter von vorn: sechs Flächen im Licht von links oben, Fase und Gewinde
static func nut() -> ImageTexture:
	if _nut:
		return _nut
	const N := 96
	const FINE := 3
	var light := Vector2(-0.55, -0.83)
	var im := Image.create(N, N, true, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var sum := Color(0, 0, 0, 0)
			for k in FINE * FINE:
				var p := (Vector2(x + (k % FINE + 0.5) / FINE, y + (k / FINE + 0.5) / FINE) / N - Vector2(0.5, 0.5)) * 2.0
				var r := p.length()
				var side := roundf(p.angle() / (TAU / 6.0)) * TAU / 6.0
				var n := Vector2.from_angle(side)
				var far := p.dot(n)              # Abstand zur Kante des Sechsecks
				if far > 0.86 or r < 0.36:
					continue
				var c := 0.66
				if far > 0.78:                   # dunkler Umriss
					c = 0.16
				elif r > 0.74:                   # abgeschrägte Ecken
					c = 0.50 + 0.34 * n.dot(light)
				elif r < 0.42:
					c = 0.14
				elif r < 0.52:                   # Gewinde, liegt andersherum im Licht
					c = 0.42 - 0.26 * p.normalized().dot(light)
				else:
					c = 0.70 + 0.14 * p.dot(light)
				sum += Color(c * 0.97, c, c * 1.05, 1.0)
			if sum.a > 0.0:
				im.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, sum.a / (FINE * FINE)))
	im.generate_mipmaps()
	_nut = ImageTexture.create_from_image(im)
	return _nut


## Preis auf einen Knopf schreiben
static func price(b: Button, v: float) -> void:
	b.text = str(int(v + 0.001))
	b.icon = nut()
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_constant_override("h_separation", 8)
