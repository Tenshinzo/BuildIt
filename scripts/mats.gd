class_name Mats
extends RefCounted
## Alle Materialien, je einmal angelegt und von allen Teilen gemeinsam benutzt.

const TONES: Array[Color] = [Color(0.16, 0.62, 1.0), Color(1.0, 0.50, 0.10), Color(0.74, 0.30, 1.0), Color(0.10, 0.85, 0.60), Color(1.0, 0.26, 0.40)]

## Bauteil-Material -> [Textur, Einstellungen]. Farbe und Muster hängen bei oak und stone vom Ort ab, damit jedes
## Teil anders aussieht. Was sich bewegt, braucht offcut (Holz) oder rubble (Stein), sonst rutscht die Textur.
## rock, veneer, shale und cast sind gepackt und brauchen zwei Zugriffe (cast einen), die übrigen bis zu zwölf.
const BUILD := {
	&"stone": ["rock", {"turned": true, "scale": 0.8, "normal_strength": 0.9, "base": Color(0.66, 0.68, 0.70), "calm": 0.86, "draw": 0.75, "chip": 0.7, "rough_mul": 1.0, "age": 0.2, "vary": 0.10}],
	&"plaster": ["rock", {"scale": 0.6, "base": Color(0.93, 0.93, 0.91), "calm": 0.97, "draw": 0.12, "rough_mul": 1.05, "normal_strength": 0.28, "vary": 0.01, "age": 0.06}],
	&"oak": ["veneer", {"triplanar": false, "scale": 0.8, "normal_strength": 1.6, "base": Color(0.80, 0.62, 0.42), "calm": 0.72, "draw": 1.3, "rough_mul": 1.2, "vary": 0.10}],
	&"offcut": ["veneer", {"triplanar": false, "scale": 0.8, "normal_strength": 1.6, "base": Color(0.80, 0.62, 0.42), "calm": 0.72, "draw": 1.3, "rough_mul": 1.2, "vary": 0.0, "carried": true}],
	&"rubble": ["rock", {"scale": 0.8, "normal_strength": 0.9, "base": Color(0.66, 0.68, 0.70), "calm": 0.86, "draw": 0.75, "rough_mul": 1.0, "vary": 0.0, "carried": true}],
	&"walnut": ["veneer", {"triplanar": false, "scale": 0.8, "normal_strength": 1.4, "base": Color(0.34, 0.215, 0.135), "calm": 0.90, "draw": 1.5, "rough_mul": 0.95, "vary": 0.08}],
	&"mahogany": ["veneer", {"triplanar": false, "scale": 0.8, "normal_strength": 1.4, "base": Color(0.50, 0.25, 0.16), "calm": 0.92, "draw": 1.4, "rough_mul": 0.85, "vary": 0.06}],
	&"maple": ["veneer", {"triplanar": false, "scale": 0.8, "normal_strength": 1.2, "base": Color(0.90, 0.75, 0.54), "calm": 0.85, "draw": 1.0, "rough_mul": 0.95, "vary": 0.06}],
	&"limestone": ["rock", {"turned": true, "scale": 0.8, "normal_strength": 0.75, "base": Color(0.83, 0.77, 0.66), "calm": 0.88, "draw": 0.65, "chip": 0.6, "rough_mul": 0.95, "vary": 0.07}],
	&"steel": ["cast", {"scale": 1.6, "base": Color(0.30, 0.345, 0.40), "calm": 0.9, "draw": 0.6, "chip": 0.8, "rough_mul": 0.80, "normal_strength": 0.30, "vary": 0.05, "age": 0.04}],
	&"iron": ["cast", {"scale": 1.6, "base": Color(0.115, 0.13, 0.145), "calm": 0.9, "draw": 0.3, "chip": 0.9, "rough_mul": 0.80, "normal_strength": 0.3, "vary": 0.03, "age": 0.04}],
	&"gravel": ["gravel", {"scale": 0.625, "normal_strength": 1.4, "tint": Color(1.18, 1.17, 1.15), "age": 0.15, "vary": 0.05}],
	&"pebble": ["rock", {"turned": true, "scale": 1.6, "normal_strength": 1.0, "base": Color(0.40, 0.385, 0.365), "calm": 0.8, "draw": 1.0, "rough_mul": 1.1, "age": 0.15, "vary": 0.16}],
	&"slate": ["shale", {"scale": 1.1, "base": Color(0.20, 0.215, 0.24), "calm": 0.93, "draw": 0.8, "chip": 0.5, "rough_mul": 0.80, "normal_strength": 0.8, "vary": 0.12, "age": 0.05}],
	&"slate_plain": ["shale", {"scale": 1.0, "base": Color(0.14, 0.15, 0.17), "calm": 1.0, "draw": 0.4, "rough_mul": 0.7, "normal_strength": 0.3, "age": 0.05}],
}

## Gepackte Texturen (tools/surface_textures.py) und ihre mittlere Helligkeit, 0: ohne Farbtextur
const PACKED := {"rock": 0.127, "veneer": 0.245, "shale": 0.055, "cast": 0.0}

## Oberflächen, die ein Modell selbst mitbringt (MeshKit.tone). So hat ein einziges Teil mehrere Hölzer, Lack und Messing
## und braucht trotzdem nur einen Zeichenaufruf. Der Alphawert sagt dem Shader, was es ist.
const STAIN := 0.8               ## gebeiztes Holz, die Maserung bleibt
const LACQUER := 0.6             ## Lack, Leder, Papier, Glasur
const VEINED := 0.4              ## polierter Marmor
const METAL := 0.2
const WALNUT := Color(0.40, 0.27, 0.18, STAIN)
const MAHOGANY := Color(0.47, 0.285, 0.205, STAIN)
const HONEY := Color(0.86, 0.70, 0.48, STAIN)
const EBONY := Color(0.20, 0.16, 0.14, STAIN)
const GREEN := Color(0.16, 0.31, 0.26, LACQUER)
const CREAM := Color(0.90, 0.86, 0.76, LACQUER)
const OXBLOOD := Color(0.45, 0.13, 0.11, LACQUER)
const LEATHER := Color(0.48, 0.29, 0.17, LACQUER)
const SOOT := Color(0.13, 0.14, 0.14, LACQUER)
const WHITE_MARBLE := Color(0.91, 0.90, 0.87, VEINED)
const GREEN_MARBLE := Color(0.20, 0.30, 0.26, VEINED)
const BRASS := Color(0.90, 0.70, 0.40, METAL)
const CAST := Color(0.30, 0.31, 0.32, METAL)

static var _cache := {}


## Eckenfarbe für die i-te Platte in einem Bauteil: Das Steinmuster fängt dort woanders an und liegt anders herum
static func piece(i: int) -> Color:
	return Color(fmod(0.13 + i * 0.6180, 1.0), fmod(0.41 + i * 0.7549, 1.0), fmod(0.27 + i * 0.5698, 1.0), 1.0)


## Dasselbe für Marmorfliesen, deren Farbe schon vergeben ist: Der Zufall steckt im letzten Stück des Alphawerts
static func veined(c: Color, i: int) -> Color:
	return Color(c, VEINED - 0.06 + (i * 7 % 29) * 0.004)


static func tex(name: String) -> Texture2D:
	return load("res://textures/%s.webp" % name)


static func pbr(name: String, opts := {}, reveal := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % ("pbr_reveal" if reveal else "pbr"))
	if PACKED.has(name):
		m.set_shader_parameter("packed", true)
		m.set_shader_parameter("tex_normal", tex("train/cast" if name == "cast" else "build/%s_s" % name))
		m.set_shader_parameter("colored", PACKED[name] > 0.0)
		if PACKED[name] > 0.0:
			m.set_shader_parameter("tex_albedo", tex("build/%s_c" % name))
			m.set_shader_parameter("lum", PACKED[name])
	else:
		m.set_shader_parameter("tex_albedo", tex(name + "_a"))
		m.set_shader_parameter("tex_normal", tex(name + "_n"))
		m.set_shader_parameter("tex_orm", tex(name + "_o"))
	m.set_shader_parameter("marble", tex("build/marble"))
	if name == "iron":
		m.set_shader_parameter("tex_metal", tex("iron_m"))
	for k: String in opts:
		m.set_shader_parameter(k, opts[k])
	return m


static func build(name: StringName, reveal := false, tone := 0) -> ShaderMaterial:
	var key := "%s%s%d" % [name, reveal, tone if reveal else 0]
	if not _cache.has(key):
		var m := pbr(BUILD[name][0], BUILD[name][1], reveal)
		if reveal:
			m.set_shader_parameter("edge_color", TONES[tone])
		_cache[key] = m
	return _cache[key]


static func holo() -> ShaderMaterial:
	if not _cache.has("holo"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/holo.gdshader")
		_cache["holo"] = m
	return _cache["holo"]


static func glass() -> ShaderMaterial:
	if not _cache.has("glass"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/glass.gdshader")
		_cache["glass"] = m
	return _cache["glass"]


## Klares Fensterglas, das Glas des Hauses ist ein buntes Fenster
static func clear() -> StandardMaterial3D:
	if not _cache.has("clear"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.62, 0.78, 0.80, 0.18)
		m.roughness = 0.06
		m.metallic_specular = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache["clear"] = m
	return _cache["clear"]


static func metal(rough: float, color: Color) -> StandardMaterial3D:
	var key := "metal%s%s" % [rough, color]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.metallic = 0.85
		m.roughness = rough
		m.albedo_color = color
		m.normal_enabled = true
		m.normal_texture = tex("plain_n")
		m.normal_scale = 0.25
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 4.0
		_cache[key] = m
	return _cache[key]


static func brass() -> StandardMaterial3D: return metal(0.26, Color(0.86, 0.60, 0.27))
static func dark() -> StandardMaterial3D: return metal(0.36, Color(0.30, 0.31, 0.335))
static var _bead: ShaderMaterial

static func bead() -> ShaderMaterial:
	if _bead == null:
		_bead = ShaderMaterial.new()
		_bead.shader = load("res://shaders/bead.gdshader")
	return _bead


## Blaugrau lackierter Baustahl, matt mit leichtem Glanz
static func steel() -> StandardMaterial3D: return metal(0.42, Color(0.36, 0.42, 0.49))
static func bright() -> StandardMaterial3D: return metal(0.20, Color(0.74, 0.75, 0.77))
static func iron() -> StandardMaterial3D: return metal(0.48, Color(0.23, 0.22, 0.22))


static func paint(c: Color, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## Pulverbeschichtetes Blech und Kunststoff der Werkbank und der Lager
static func coat(c: Color, rough := 0.42) -> StandardMaterial3D:
	var key := "coat%s%s" % [rough, c]
	if not _cache.has(key):
		var m := paint(c, rough)
		m.metallic = 0.12
		m.clearcoat_enabled = true
		m.clearcoat = 0.35
		m.clearcoat_roughness = 0.35
		m.normal_enabled = true
		m.normal_texture = tex("plain_n")
		m.normal_scale = 0.12
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 3.0
		_cache[key] = m
	return _cache[key]


static func graphite() -> StandardMaterial3D: return coat(Color(0.105, 0.115, 0.130))
static func safety() -> StandardMaterial3D: return coat(Color(0.93, 0.40, 0.012), 0.40)
static func shell() -> StandardMaterial3D: return coat(Color(0.80, 0.82, 0.83), 0.34)
static func rubber() -> StandardMaterial3D: return coat(Color(0.035, 0.037, 0.042), 0.85)


static func glowing(c: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy)
	return m
