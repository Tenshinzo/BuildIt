class_name Blend
extends RefCounted
## Lädt Modelle, deren Original eine .blend-Datei ist (siehe blender/ANLEITUNG.txt).
## Figur, Werkbank und Lager bestehen aus benannten Teilen, jedes mit seinem Gelenk als Ursprung.

const FIGURE := "figure/Figur"
const GEAR := "figure/Ausruestung"
const BENCH := "yard/Werkbank"
const SITE := "yard/Geraete"
const YARD := "yard/Lager"

static var _files := {}        ## Datei -> {Name: Netz}
static var _wood: ShaderMaterial
static var _screen: ShaderMaterial


## baked: mit den gebackenen Netzen aus models/craft/yard. false nur zum Backen
static func parts(file: String, baked := true) -> Dictionary:
	if not _files.has(file + str(baked)):
		var all := {}
		var scene: Node = (load("res://models/%s.glb" % file) as PackedScene).instantiate()
		for i: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			all[String(i.name)] = dress(i.mesh)
		scene.free()
		if baked:
			var raw := all.duplicate()
			for name: String in Craft.YARD.get(file, []):
				all[name] = Craft.yard(name, raw[name.trim_suffix("_hell")], "tool" if file == GEAR else "yard")
		_files[file + str(baked)] = all
	return _files[file + str(baked)]


static func put(file: String, name: String, to: Node3D, at := Transform3D(), shadow := true) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = parts(file)[name]
	i.transform = at
	if not shadow:
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(i)
	return i


## Dasselbe Modell ohne einzelne Stücke: drop bekommt die drei Ecken eines Dreiecks und sagt, ob es wegfällt.
static func without(mesh: Mesh, drop: Callable) -> Mesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, all.size(), 3):
			if not drop.call(v[all[i]], v[all[i + 1]], v[all[i + 2]]):
				keep.append_array(all.slice(i, i + 3))
		if keep.is_empty():
			continue
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## Materialien, die das Spiel stellt. Alle anderen kommen so, wie sie in Blender eingestellt sind.
static func _material(from: Material) -> Material:
	match from.resource_name if from else "":
		"Spiel_Eiche":
			if _wood == null:
				_wood = Mats.pbr("oak", {"triplanar": false, "scale": 5.0, "tint": Color(0.86, 0.76, 0.68), "rough_mul": 0.55, "normal_strength": 0.6, "vary": 0.0, "carried": true})
			return _wood
		"Spiel_Messing": return Mats.brass()
		"Spiel_Stahl_dunkel": return Mats.dark()
		"Spiel_Stahl_hell": return Mats.bright()
		"Spiel_Saegeblatt": return Mats.metal(0.33, Color(0.66, 0.67, 0.69))
		"Spiel_Graphit": return Mats.graphite()
		"Spiel_Orange", "Spiel_Schublade": return Mats.safety()
		"Spiel_Weiss": return Mats.shell()
		"Spiel_Gummi": return Mats.rubber()
		"Spiel_Holz": return Mats.build(&"offcut")       # auch an Drohnen, darf nicht rutschen
		"Spiel_Stein": return Mats.build(&"stone")
		"Spiel_Bildschirm":
			if _screen == null:
				_screen = ShaderMaterial.new()
				_screen.shader = load("res://shaders/screen.gdshader")
			return _screen
	return from


## Surfaces mit diesem Blender-Material, z. B. um sie je nach Stufe anders zu färben
static func surfaces(mesh: Mesh, name: String) -> Array[int]:
	var out: Array[int] = []
	var names: Array = mesh.get_meta("names", [])
	for s in names.size():
		if names[s] == name:
			out.append(s)
	return out


static func dress(mesh: Mesh) -> Mesh:
	var names := []
	for s in mesh.get_surface_count():
		var from := mesh.surface_get_material(s)
		names.append(from.resource_name if from else "")
		var own := _material(from)
		if own != from:
			mesh.surface_set_material(s, own)
	if not mesh.has_meta("names"):
		mesh.set_meta("names", names)
	return mesh
