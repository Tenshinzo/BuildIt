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
const LABEL := 12                ## Aufkleber und Gravur aus textures/craft/labels.webp, braucht UV

## Farben, stehen als Platz / 32 im Grün der Eckenfarbe. Nur hinten anfügen.
const PALETTE: Array[Color] = [
	Color(0.115, 0.165, 0.145),      # 0 Laternengrün, fast schwarz
	Color(0.80, 0.79, 0.77),         # 1 Stahl
	Color(0.27, 0.27, 0.285),        # 2 dunkler Stahl
	Color(0.88, 0.67, 0.34),         # 3 Messing
	Color(0.085, 0.31, 0.56),        # 4 Hämmern: Blau
	Color(0.72, 0.27, 0.055),        # 5 Sägen: Orange
	Color(0.32, 0.17, 0.48),         # 6 Schrauben: Violett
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
	Color(0.17, 0.09, 0.05),         # 20 Leder
	Color(0.95, 0.74, 0.49),         # 21 helles Holz
	Color(0.66, 0.68, 0.71),         # 22 Sägeblatt
	Color(0.05, 0.05, 0.055),        # 23 tiefes Schwarz
	Color(0.03, 0.17, 0.19),        # 24 Schneidmatte
	Color(0.55, 0.40, 0.22),         # 25 gealtertes Messing
	Color(0.78, 0.40, 0.22),         # 26 Kupferdraht
	Color(0.60, 0.45, 0.27),         # 27 Rattan und Hanf
]

## Materialnamen aus Blender -> [Material, Farbe]. Was hier fehlt, bleibt, wie es in Blender eingestellt ist.
const BLENDER := {
	"Spiel_Stahl_dunkel": [DARK, 2], "Spiel_Stahl_hell": [STEEL, 1], "Spiel_Saegeblatt": [STEEL, 22], "Spiel_Messing": [BRASS, 3], "Spiel_Eiche": [WOOD, 8],
	"Gehaeuse_blau": [SHELL, 4], "Gehaeuse_orange": [SHELL, 5], "Gehaeuse_violett": [SHELL, 6], "Gehaeuse_weiss": [SHELL, 9],
	"Kunststoff_dunkel": [SHELL, 7], "Gummi": [RUBBER, 7], "Spiel_Gummi": [RUBBER, 7],
	"Ring_blau": [LACQUER, 4], "Ring_orange": [LACQUER, 5], "Ring_violett": [LACQUER, 6],
	"LED_gruen": [GLOW, 10], "LED_weiss": [GLOW, 11], "Glut_blau": [GLOW, 12], "Glut_orange": [GLOW, 13], "Glut_violett": [GLOW, 14], "Laserstrahl": [GLOW, 13],
	"Figur_hell": [BONE, 15], "Leder": [CLOTH, 20], "Lack_rot": [LACQUER, 19],
	"Spiel_Graphit": [LACQUER, 16], "Spiel_Orange": [LACQUER, 17], "Spiel_Schublade": [LACQUER, 17], "Spiel_Weiss": [LACQUER, 9], "Spiel_Holz": [WOOD, 21],
	"Kiste_blau": [LACQUER, 4], "Lochwand_grau": [LACQUER, 16], "Schraubstock_blau": [CAST, 4], "Schneidmatte": [RUBBER, 24], "Schraubenkasten": [SHELL, 6],
	"Kasten_blau": [SHELL, 4], "Kasten_orange": [SHELL, 5], "Kasten_violett": [SHELL, 6], "Kaffee_Huelle": [SHELL, 8],
}

## Lager, Werkbank und Geräte: Diese Teile haben ein gebackenes Netz in models/craft/yard. Schilder, Lampen und Hologramme behalten eigene Flächen.
const YARD := {
	Blend.YARD: ["Lager_Stein", "Lager_Holz", "Lager_Schrauben", "Lager_Glas", "Schild_Stein", "Schild_Holz", "Schild_Schrauben", "Schild_Glas", "Schild_Werkbank"],
	Blend.BENCH: ["Stufe1", "Stufe2", "Stufe2_hell", "Stufe3", "Stufe4", "Stufe5"],
	Blend.SITE: ["Materialkiste", "Baustrahler", "Flutlichtmast", "Drohne", "Drohnenrotor", "Drohnenladung", "Kaffeetisch", "Seilpfosten", "Aufzug_Rahmen", "Aufzug_Plattform", "Spendenbox"],
	Blend.GEAR: ["Jetpack", "Zusatztanks", "Schwebeduesen", "Leitflossen", "Energiezelle", "Frachtrucksack", "Funkgeraet", "Fussduese", "Haken", "Kaffeebecher", "Kartenrolle", "Kletterfuss", "Klettermanschette_links", "Klettermanschette_rechts",
		"Schubsgewehr", "Schweissset", "Schweissbrenner", "Schwebekiste", "Schwebemodul", "Seilrolle", "Visier"],
}
const PLANK := 0.235             ## Die Maserung von Handgriffen ist feiner als die von Brettern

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
		all.resize(28)
		m.set_shader_parameter("palette", all)
		m.set_shader_parameter("labels", load("res://textures/craft/labels.webp"))
		var set: Dictionary = {
			"tool": {"stain": 0.62, "dirt": 0.75, "used": 0.85},
			"arm": {"grain": 5.0, "used": 0.8, "dirt": 0.7, "stain": 0.6},
			# Der Pfahl liegt im Bauplan entlang seiner x-Achse
			"post": {"grain": 2.2, "dirt": 0.75, "used": 0.45, "foot": 0.16, "up": Vector4(1, 0, 0, Plan.GIRDER.x * 0.5 - Plan.DEEP)},
			"lantern": {"grain": 2.6, "dirt": 0.6, "used": 0.40},
			"yard": {"grain": 2.6, "dirt": 0.7, "used": 0.62, "stain": 0.6},
		}[kind]
		for k: String in set:
			m.set_shader_parameter(k, set[k])
		if reveal:
			m.set_shader_parameter("edge_color", Mats.TONES[act])
		_mats[key] = m
	return _mats[key]


## Fertig gebackenes Modell samt Fernstufen
## kind: Dieses Material gehört fest zum Netz, sonst setzt es, wer das Netz zeigt.
static func mesh(name: String, kind := "") -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = load(DIR + name + ".res")
		if kind:
			(_meshes[name] as Mesh).surface_set_material(0, material(kind))
	return _meshes[name]


## Dasselbe Modell an vielen Stellen, ein Zeichenaufruf
static func many(name: String, at: Array) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.mesh = mesh(name)
	n.multimesh.instance_count = at.size()
	for i in at.size():
		n.multimesh.set_instance_transform(i, at[i])
	n.material_override = material("yard")
	return n


## Bauteile, die ein eigenes gebackenes Modell haben: [Modell, Materialart]. Leer bei allen anderen.
static func part(p: Plan.Part) -> Array:
	if p.label == "Lamp post":
		return ["lamp_post", "post"]
	if p.shape == &"lantern":
		return ["lantern", "lantern"]
	return []


## Netze mit Blender-Materialien zu einer einzigen Fläche verbinden. parts: [[Netz, Lage]], grip: wo die Hand sitzt, dort ist alles speckig
## other: andere Zuordnung für einzelne Materialien, null lässt sie weg. called: Name, unter dem ToolParts.CUT Stücke wegnimmt
static func forge(k: MeshKit, parts: Array, grip := Vector3.INF, axis := Vector3.UP, other := {}, called := "") -> void:
	for q: Array in parts:
		var mesh: Mesh = q[0]
		var at: Transform3D = q[1]
		var names: Array = mesh.get_meta("names")
		for s in mesh.get_surface_count():
			if other.has(names[s]) and other[names[s]] == null:
				continue
			if not BLENDER.has(names[s]):
				push_error("Craft.BLENDER kennt %s nicht" % names[s])
				continue
			var kind: Array = other.get(names[s], BLENDER[names[s]])
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
			var gone := ToolParts.dropped(called, names[s], v, a[Mesh.ARRAY_INDEX])
			for i: int in a[Mesh.ARRAY_INDEX]:
				if gone.has(i):
					continue
				var p := at * v[i]
				var held := 0.0
				if grip != Vector3.INF:
					var d := p - grip
					held = smoothstep(0.085, 0.045, absf(d.dot(axis))) * smoothstep(0.075, 0.045, (d - axis * d.dot(axis)).length())
				k.corner(p, (at.basis * n[i]).normalized(), u[i] if u else Vector2.ZERO, tone(kind[0], kind[1], held))


## Was tools/bake_craft.gd baut: Name -> MeshKit
static func models(only := PackedStringArray()) -> Dictionary:
	var skip := func(name: String) -> bool: return not only.is_empty() and not name in only
	var out := {}
	for name: String in ["lamp_post", "lantern"]:
		if skip.call(name):
			continue
		var k := MeshKit.new()
		if name == "lamp_post":
			StreetLamp.post(k)
		else:
			StreetLamp.head(k, Station.LANTERN)
		out[name] = k
	for key: int in ToolModels.CRAFTED:
		var m := ToolModels.blender(key)
		for tag: String in ["", "Spin", "Head"]:
			var mine: Array = m.parts.filter(func(q: Array) -> bool: return q[2] == tag)
			if mine and not skip.call(ToolModels.FILES[key] + tag):
				var k := MeshKit.new()
				if not ToolModels.FILES[key] + tag in ToolParts.WHOLE:
					forge(k, mine, m.grip * m.flip if tag == "" else Vector3.INF, m.axis * m.flip, {"Spiel_Messing": [BRASS, 25]}, ToolModels.FILES[key] + tag)
				ToolParts.add(k, ToolModels.FILES[key] + tag)
				if key in ToolModels.MIRRORED:
					_mirror(k)
				ToolDetails.add(k, ToolModels.FILES[key] + tag)
				out[ToolModels.FILES[key] + tag] = k
	for q: Array in [["Faust", ToolParts.palm], ["Faust_Finger", ToolParts.fingers]]:
		if skip.call(q[0]):
			continue
		var k := MeshKit.new()
		q[1].call(k)
		out[q[0]] = k
	for piece: String in ["Oberarm_rechts", "Unterarm_rechts"]:
		if skip.call(piece):
			continue
		var k := MeshKit.new()
		forge(k, [[Robot.part(piece), Transform3D()]])
		out[piece] = k
	for file: String in YARD:
		for name: String in YARD[file]:
			if skip.call("yard/" + name):
				continue
			var from: Mesh = Blend.parts(file, false)[name.trim_suffix("_hell")]
			var other := {"Spiel_Schublade": [LACQUER, 9]} if name.ends_with("_hell") else {}
			for n: String in from.get_meta("names"):
				if not BLENDER.has(n) or (file == Blend.GEAR or YardParts.KEEP.has(name) and not n in YardParts.KEEP[name]):
					other[n] = null
			var k := MeshKit.new()
			forge(k, [[from, Transform3D()]], Vector3.INF, Vector3.UP, other)
			if file == Blend.GEAR:
				KitParts.add(k, name)
			else:
				YardParts.add(k, name)
			ToolDetails.add(k, name)
			_planks(k)
			out["yard/" + name] = k
	for q: Array in [["handcar", Handcar.body], ["handcar_wheel", Handcar.wheel], ["handcar_lever", Handcar.lever], ["steel_rack", Yard.steel_rack], ["steel_cart", KitParts.cart], ["steel_cart_wheel", KitParts.cart_wheel],
			["rig_base", RigParts.crane_base], ["rig_bay", RigParts.crane_bay], ["rig_head", RigParts.crane_head], ["rig_jib", RigParts.crane_jib], ["rig_tip", RigParts.crane_tip], ["rig_trolley", RigParts.crane_trolley], ["rig_hook", RigParts.crane_hook],
			["rig_lock", RigParts.scaffold_lock], ["rig_clamp", RigParts.scaffold_clamp], ["rig_foot", RigParts.scaffold_foot]]:
		if skip.call(q[0]):
			continue
		var k := MeshKit.new()
		q[1].call(k)
		_planks(k)
		out[q[0]] = k
	return out


## Vorn und hinten tauschen
static func _mirror(k: MeshKit) -> void:
	for i in k._v.size():
		k._v[i].z = -k._v[i].z
		k._n[i].z = -k._n[i].z
	for i in range(0, k._v.size(), 3):
		var v := k._v[i + 1]; k._v[i + 1] = k._v[i + 2]; k._v[i + 2] = v
		var n := k._n[i + 1]; k._n[i + 1] = k._n[i + 2]; k._n[i + 2] = n
		var u := k._u[i + 1]; k._u[i + 1] = k._u[i + 2]; k._u[i + 2] = u
		var c := k._c[i + 1]; k._c[i + 1] = k._c[i + 2]; k._c[i + 2] = c


static func _planks(k: MeshKit) -> void:
	for i in k._u.size():
		if roundi(k._c[i].r * 32.0) == WOOD:
			k._u[i] *= PLANK


## Gebackenes Netz für ein Teil aus Blender: Fläche 0 ist Craft, dahinter kommt, was Craft nicht kennt (Lampen, Schilder, Stein).
static func yard(name: String, from: Mesh, kind := "yard") -> Mesh:
	var mesh: ArrayMesh = (load(DIR + "yard/" + name + ".res") as ArrayMesh).duplicate()
	mesh.surface_set_material(0, material(kind))
	var names: Array = from.get_meta("names")
	var all := ["Craft"]
	for s in names.size():
		if names[s] == "Schweissglas" if kind == "tool" else not BLENDER.has(names[s]):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(s))
			mesh.surface_set_material(mesh.get_surface_count() - 1, from.surface_get_material(s))
			all.append(names[s])
	mesh.set_meta("names", all)
	return mesh
