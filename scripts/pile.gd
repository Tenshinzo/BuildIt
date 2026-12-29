class_name Pile
extends Node3D
## Fertige Teile einer großen Baustelle, zusammengefasst: je Feld, Modell und Material ein MultiMesh. Das sieht gleich
## aus und spart der Grafikkarte fast alle Zeichenaufrufe. Felder statt eines Ganzen, damit Verdecktes und Fernes wegfällt.

const CELL := 12.0              ## Kantenlänge eines Feldes in Metern

var _heaps := {}                ## Schlüssel -> {node, at, who}
var _where := {}                ## Bauteil -> seine Schlüssel


func has(id: int) -> bool:
	return _where.has(id)


## what: [Modell, Material, Schatten, Sichtweite] je Bestandteil
func add(id: int, at: Transform3D, what: Array) -> void:
	if has(id):
		return
	var keys := []
	for q: Array in what:
		var mesh: Mesh = q[0]
		var key := [floori(at.origin.x / CELL), floori(at.origin.z / CELL), mesh, q[1]]
		if not _heaps.has(key):
			_heaps[key] = _heap(mesh, q[1], q[2], q[3])
		var h: Dictionary = _heaps[key]
		h.at.append(at)
		h.who.append(id)
		_fill(h)
		keys.append(key)
	_where[id] = keys


## In der Testwelt und bei "von vorn" fangen fertige Teile wieder an.
func take(id: int) -> void:
	for key: Array in _where.get(id, []):
		var h: Dictionary = _heaps[key]
		var i: int = h.who.find(id)
		h.who.remove_at(i)
		h.at.remove_at(i)
		_fill(h)
	_where.erase(id)


func _heap(mesh: Mesh, mat: Material, shadow: bool, far: float) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = far
	add_child(n)
	return {"node": n, "at": [], "who": []}


## Ein Feld hat höchstens ein paar Dutzend gleiche Teile, neu schreiben ist billig.
func _fill(h: Dictionary) -> void:
	var mm: MultiMesh = (h.node as MultiMeshInstance3D).multimesh
	mm.instance_count = h.at.size()
	for i: int in h.at.size():
		mm.set_instance_transform(i, h.at[i])
