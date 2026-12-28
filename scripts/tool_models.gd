class_name ToolModels
extends RefCounted
## Die Werkzeuge. Ihre Form steht nur in blender/Werkzeuge/*.blend, von dort kommen models/tools/*.glb
## (siehe blender/ANLEITUNG.txt). Hier wird nichts modelliert, nur geladen.
##
## Hammer: Schlagfläche bei x = -FACE. Säge: Schnittpunkt im Ursprung, Vorschub nach +x. Schrauber: Spitze im Ursprung.
## Leerobjekt "Griff": Mitte der Hand, die lokale y-Achse läuft am Griff entlang. "Dreht": was sich bewegt.

const FACE := 0.104
const FILES := {
	0: "Hammer", 1: "Mallet", 2: "Electric_hammer", 3: "Jackhammer",
	10: "Saw", 11: "Japanese_saw", 12: "Jigsaw", 13: "Circular_saw",
	20: "Screwdriver", 21: "Ratchet", 22: "Powerdrill", 23: "Impact_driver",
}

static var _made := {}          ## Tätigkeit * 10 + Stufe -> {parts, spin, grip, axis}, damit jede Figur dieselben Netze benutzt
static var _wood: ShaderMaterial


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
	return from


static func dress(mesh: Mesh) -> Mesh:
	for s in mesh.get_surface_count():
		var own := _material(mesh.surface_get_material(s))
		if own != mesh.surface_get_material(s):
			mesh.surface_set_material(s, own)
	return mesh


static func _load(key: int) -> Dictionary:
	if _made.has(key):
		return _made[key]
	var scene: Node3D = (load("res://models/tools/%s.glb" % FILES[key]) as PackedScene).instantiate()
	var m := {"parts": [], "spin": Vector3.ZERO, "grip": Vector3.ZERO, "axis": Vector3.UP}
	var hub: Node3D = scene.find_child("Dreht", true, false)
	if hub:
		m.spin = _inside(hub, scene).origin
	var grip: Node3D = scene.find_child("Griff", true, false)
	if grip:
		var x := _inside(grip, scene)
		m.grip = x.origin
		m.axis = x.basis.y.normalized()
	for i: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var moving := hub != null and hub.is_ancestor_of(i)
		dress(i.mesh)
		m.parts.append([i.mesh, _inside(i, hub if moving else scene), moving])
	scene.free()
	_made[key] = m
	return m


static func _inside(n: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D()
	while n != root:
		x = n.transform * x
		n = n.get_parent()
	return x


## Griffmitte und Griffrichtung im Raum des Werkzeugs
static func grip(act: int, tier: int) -> Array[Vector3]:
	var m := _load(act * 10 + tier)
	return [m.grip, m.axis]


static func hub(act: int, tier: int) -> Vector3:
	return _load(act * 10 + tier).spin


## Stufe 0 und 1 sind Handwerkzeuge, 2 und 3 elektrisch. Was sich dreht, hängt am Knoten "Spin".
static func make(act: int, tier: int) -> Node3D:
	var m := _load(act * 10 + tier)
	var out := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position = m.spin
	out.add_child(spin)
	for q: Array in m.parts:
		var i := MeshInstance3D.new()
		i.mesh = q[0]
		i.transform = q[1]
		i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(spin if q[2] else out).add_child(i)
	return out
