class_name Craft
extends RefCounted
## Oberflächen für Werkzeug, Laternen und Geräte nach dem Vorbild der Lok: Ein Modell ist ein einziger Zeichenaufruf,
## Material und Farbe stecken in den Ecken. Muster, Abrieb und Staub rechnet shaders/craft.gdshaderinc.
## Fertig gebackene Modelle liegen in models/craft. Nach einer Änderung: godot --headless --path . -s tools/bake_craft.gd

const DIR := "res://models/craft/"

# Material, steht als Nummer / 32 im Rot der Eckenfarbe
const CAST := 0                  ## Farbe auf Gusseisen
const STEEL := 1                 ## blank
const DARK := 2                  ## brüniert, geschmiedet
const BRASS := 3
const SHELL := 4                 ## Kunststoff mit Narbung
const RUBBER := 5
const WOOD := 6                  ## braucht UV, Maserung entlang V
const LACQUER := 7               ## Lack auf Blech
const GLOW := 8
const BONE := 9
const CLOTH := 10
const GLASS := 11

## Farben, stehen als Platz / 32 im Grün der Eckenfarbe. Nur hinten anfügen.
const PALETTE: Array[Color] = [
	Color(0.115, 0.165, 0.145),      # 0 Laternengrün, fast schwarz
	Color(0.80, 0.79, 0.77),         # 1 Stahl
	Color(0.27, 0.27, 0.285),        # 2 dunkler Stahl
	Color(0.88, 0.67, 0.34),         # 3 Messing
	Color(0.10, 0.42, 0.78),         # 4 Hämmern: Blau
	Color(0.86, 0.33, 0.055),        # 5 Sägen: Orange
	Color(0.46, 0.21, 0.70),         # 6 Schrauben: Violett
	Color(0.115, 0.12, 0.13),        # 7 Gummi und schwarzer Kunststoff
	Color(0.50, 0.29, 0.16),         # 8 Griffholz
	Color(0.80, 0.80, 0.77),         # 9 helles Gehäuse
	Color(0.45, 1.0, 0.55),          # 10 grüne LED
	Color(1.0, 0.95, 0.85),          # 11 Arbeitslicht
	Color(0.35, 0.75, 1.0),          # 12 blaues Licht
	Color(1.0, 0.42, 0.20),          # 13 rotes Licht
	Color(0.75, 0.50, 1.0),          # 14 violettes Licht
	Color(0.80, 0.75, 0.62),         # 15 Knochen
	Color(0.16, 0.17, 0.19),         # 16 Graphit
	Color(0.90, 0.42, 0.05),         # 17 Warnorange
	Color(0.10, 0.34, 0.44),         # 18 Blau der Werkbank
	Color(0.60, 0.13, 0.08),         # 19 Rot
]

static var _mats := {}
static var _meshes := {}


## Eckenfarbe für MeshKit.tone. touched: wie viel die Stelle angefasst wird
static func tone(id: int, color: int, touched := 0.0) -> Color:
	return Color(id / 32.0, color / 32.0, touched, 0.5)


static func material(kind := "tool", reveal := false, act := 0) -> ShaderMaterial:
	var key := "%s%s%d" % [kind, reveal, act if reveal else 0]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % ("craft_reveal" if reveal else "craft"))
		for k: String in ["cast", "brushed", "paint"]:
			m.set_shader_parameter(k, load("res://textures/train/%s.webp" % k))
		m.set_shader_parameter("wood_a", Mats.tex("oak_a"))
		m.set_shader_parameter("wood_n", Mats.tex("oak_n"))
		var all := PALETTE.duplicate()
		all.resize(24)
		m.set_shader_parameter("palette", all)
		var set: Dictionary = {
			"tool": {},
			# Der Pfahl liegt im Bauplan entlang seiner x-Achse
			"post": {"grain": 2.2, "dirt": 0.75, "used": 0.45, "foot": 0.16, "up": Vector4(1, 0, 0, Plan.GIRDER.x * 0.5 - Plan.DEEP)},
			"lantern": {"grain": 2.6, "dirt": 0.6, "used": 0.40},
		}[kind]
		for k: String in set:
			m.set_shader_parameter(k, set[k])
		if reveal:
			m.set_shader_parameter("edge_color", Mats.TONES[act])
		_mats[key] = m
	return _mats[key]


## Fertig gebackenes Modell samt Fernstufen
static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = load(DIR + name + ".res")
	return _meshes[name]


## Bauteile, die ein eigenes gebackenes Modell haben: [Modell, Materialart]. Leer bei allen anderen.
static func part(p: Plan.Part) -> Array:
	if p.label == "Lamp post":
		return ["lamp_post", "post"]
	if p.shape == &"lantern":
		return ["lantern", "lantern"]
	return []


## Was tools/bake_craft.gd baut: Name -> MeshKit
static func models() -> Dictionary:
	var out := {}
	for name: String in ["lamp_post", "lantern"]:
		var k := MeshKit.new()
		if name == "lamp_post":
			StreetLamp.post(k)
		else:
			StreetLamp.head(k, Station.LANTERN)
		out[name] = k
	return out
