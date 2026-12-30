class_name ToolModels
extends RefCounted
## Die Werkzeuge. Ihre Form steht nur in blender/Werkzeuge/*.blend, von dort kommen models/tools/*.glb
## (siehe blender/ANLEITUNG.txt). Hier wird nichts modelliert, nur geladen.
##
## Hammer: Schlagfläche bei x = -FACE. Säge: Schnittpunkt im Ursprung, Vorschub nach +x. Schrauber: Spitze im Ursprung.
## Leerobjekt "Griff": Mitte der Hand, die lokale y-Achse läuft am Griff entlang (Richtung siehe TURNED). "Dreht": was sich bewegt.

const FACE := 0.104
const THROW := {2: 0.034, 3: 0.046, 4: 0.042}      ## so weit fährt der Kopf der elektrischen Hämmer ins Gehäuse
const FILES := {
	0: "Hammer", 1: "Mallet", 2: "Electric_hammer", 3: "Jackhammer", 4: "Impulse_hammer",
	10: "Saw", 11: "Japanese_saw", 12: "Jigsaw", 13: "Circular_saw", 14: "Laser_saw",
	20: "Screwdriver", 21: "Ratchet", 22: "Powerdrill", 23: "Impact_driver", 24: "Magnet_driver",
}

## Diese Werkzeuge liegen fertig gebacken in models/craft: ein Zeichenaufruf je Teil, mit Abrieb, Staub und Aufklebern (siehe craft.gd).
## Nach einer Änderung an der .blend-Datei tools/bake_craft.gd laufen lassen.
const CRAFTED: Array[int] = [0, 1, 2, 3, 4, 10, 11, 12, 13, 14, 20, 21, 22, 23, 24]

## Seitenverkehrt zur .blend-Datei: Das Sägeblatt sitzt links, so sieht man es beim Tragen und beim Sägen.
const MIRRORED: Array[int] = [13]

## Bei diesen zeigt der Griff in der .blend-Datei zum Fuß statt zum Gerät. Daumen und Zeigefinger gehören ans Gerät.
const TURNED: Array[int] = [2, 4, 20, 21, 22, 23, 24]

static var _made := {}          ## Tätigkeit * 10 + Stufe -> {parts, spin, grip, axis}, damit jede Figur dieselben Netze benutzt


static func _load(key: int) -> Dictionary:
	if _made.has(key):
		return _made[key]
	if not ResourceLoader.exists("res://models/tools/%s.glb" % FILES[key]):      # noch kein eigenes Modell: eine Stufe darunter
		_made[key] = _load(key - 1)
		return _made[key]
	var m := blender(key)
	if key in CRAFTED:
		var tags := {}
		for q: Array in m.parts:
			tags[q[2]] = true
		m.parts = []
		for tag: String in tags:
			m.parts.append([Craft.mesh(FILES[key] + tag, "tool"), Transform3D(), tag])
	_made[key] = m
	return m


## So, wie es aus Blender kommt
static func blender(key: int) -> Dictionary:
	var scene: Node3D = (load("res://models/tools/%s.glb" % FILES[key]) as PackedScene).instantiate()
	var m := {"parts": [], "spin": Vector3.ZERO, "grip": Vector3.ZERO, "axis": Vector3.UP, "flip": Vector3(1, 1, -1) if key in MIRRORED else Vector3.ONE}
	var hub: Node3D = scene.find_child("Dreht", true, false)
	if hub:
		m.spin = _inside(hub, scene).origin
	var grip: Node3D = scene.find_child("Griff", true, false)
	if grip:
		var x := _inside(grip, scene)
		m.grip = x.origin * m.flip
		m.axis = x.basis.y.normalized() * m.flip * (-1.0 if key in TURNED else 1.0)
	for i: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var moving := hub != null and hub.is_ancestor_of(i)
		Blend.dress(i.mesh)
		var rest := i.mesh
		if not moving and (key in THROW or key == 21):
			var cut := _split(i.mesh, key == 21)
			rest = cut[0]
			m.parts.append([cut[1], _inside(i, scene), "Spin" if key == 21 else "Head"])
		m.parts.append([rest, _inside(i, hub if moving else scene), "Spin" if moving else ""])
	scene.free()
	return m


## Trennt ab, was sich bewegt, in Blender aber mit dem Gehäuse ein Teil ist: [Rest, Beweglich].
## Beim Hammer ist es alles, was vorn bis zur Schlagfläche reicht, bei der Ratsche die Klinge samt Rad unten.
static func _split(mesh: ArrayMesh, blade: bool) -> Array[ArrayMesh]:
	var axis := 1 if blade else 0
	var edge := 0.110 if blade else -0.080
	var names: Array = mesh.get_meta("names")
	var out: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	var called := [[], []]
	for f in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(f)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var least := INF
		for v in at:
			least = minf(least, v[axis])
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var both := [index, PackedInt32Array()]
		if least < edge:
			# Was zusammenhängt, bleibt zusammen. Punkte an derselben Stelle gelten als einer.
			var same := {}
			var up := PackedInt32Array()
			up.resize(at.size())
			for i in at.size():
				up[i] = same.get_or_add(at[i].snappedf(0.0001), i)
			var top := func(i: int) -> int:
				while up[i] != i:
					up[i] = up[up[i]]
					i = up[i]
				return i
			for i in range(0, index.size(), 3):
				var r: int = top.call(index[i])
				up[top.call(index[i + 1])] = r
				up[top.call(index[i + 2])] = top.call(r)
			var front := {}
			for i in at.size():
				if at[i][axis] < edge:
					front[top.call(i)] = true
			var rest := PackedInt32Array()
			var own := PackedInt32Array()
			for i in range(0, index.size(), 3):
				if front.has(top.call(index[i])):
					own.append_array(index.slice(i, i + 3))
				else:
					rest.append_array(index.slice(i, i + 3))
			both = [rest, own]
		for k in 2:
			if both[k].is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = both[k]
			out[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out[k].surface_set_material(out[k].get_surface_count() - 1, mesh.surface_get_material(f))
			called[k].append(names[f])
	for k in 2:
		out[k].set_meta("names", called[k])
	return out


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


## Stufe 0 und 1 sind Handwerkzeuge, 2 und 3 elektrisch. Was sich dreht, hängt am Knoten "Spin", was stößt, an "Head".
static func make(act: int, tier: int) -> Node3D:
	var m := _load(act * 10 + tier)
	var out := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position = m.spin
	out.add_child(spin)
	var head := Node3D.new()      # Kopf der elektrischen Hämmer
	head.name = "Head"
	out.add_child(head)
	for q: Array in m.parts:
		var i := MeshInstance3D.new()
		i.mesh = q[0]
		i.transform = q[1]
		i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		({"": out, "Spin": spin, "Head": head}[q[2]] as Node3D).add_child(i)
	return out
