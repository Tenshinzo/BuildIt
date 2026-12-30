class_name ToolDetails
extends RefCounted
## Aufkleber und Gravuren für die gebackenen Werkzeuge. Sie schmiegen sich an die Form, die aus Blender kommt.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd), im Spiel stecken sie schon im Modell.

## Felder in textures/craft/labels.webp, in Pixeln von 512 (tools/craft_labels.py)
const FIELDS := {
	"brand": Rect2(0, 0, 320, 96), "plate": Rect2(0, 104, 256, 128), "warning": Rect2(264, 104, 248, 128), "scale": Rect2(0, 240, 512, 40),
	"gears": Rect2(0, 288, 160, 80), "stamp": Rect2(168, 288, 256, 80), "battery": Rect2(0, 376, 256, 128), "turn": Rect2(432, 288, 80, 80),
}

## Werkzeug -> [Feld, Punkt vor der Fläche, wohin es schaut, wo am Aufkleber oben ist, Breite in m, Farbe darunter]
const LIST := {
	"Hammer": [["stamp", Vector3(0.0, -0.0014, 0.02), Vector3.BACK, Vector3.UP, 0.055, 1], ["stamp", Vector3(0.0, -0.0014, -0.02), Vector3.FORWARD, Vector3.UP, 0.055, 1]],
	"Circular_saw": [
		["battery", Vector3(-0.140, 0.085, 0.036), Vector3.LEFT, Vector3.UP, 0.036, 7],
		["brand", Vector3(-0.0335, 0.0960, -0.012), Vector3.FORWARD, Vector3(-0.513, 0.858, 0), 0.036, 5], ["warning", Vector3(0.0290, 0.0983, -0.012), Vector3.FORWARD, Vector3(0.446, 0.895, 0), 0.028, 5],
		["scale", Vector3(-0.015, 0.010, -0.030), Vector3.UP, Vector3.BACK, 0.150, 1],
	],
	"Powerdrill": [
		["brand", Vector3(0.030, 0.1435, 0.002), Vector3.RIGHT, Vector3.FORWARD, 0.032, 6], ["brand", Vector3(-0.030, 0.1435, 0.002), Vector3.LEFT, Vector3.FORWARD, 0.032, 6],
		["gears", Vector3(0, 0.166, -0.030), Vector3.FORWARD, Vector3.DOWN, 0.017, 7],
		["battery", Vector3(-0.030, 0.185, 0.198), Vector3.LEFT, Vector3.FORWARD, 0.034, 7], ["plate", Vector3(0.0, 0.165, 0.210), Vector3.BACK, Vector3.LEFT, 0.052, 6],
	],
}


const BIG := 100.0


static func add(k: MeshKit, name: String) -> void:
	if not LIST.has(name) or LIST[name].is_empty():
		return
	var big := PackedVector3Array()          # hundertfach vergrößert, winzige Dreiecke übersieht die Strahlprüfung sonst
	for p in k._v:
		big.append(p * BIG)
	var tree := TriangleMesh.new()
	tree.create_from_faces(big)
	for q: Array in LIST[name]:
		_stick(k, tree, FIELDS[q[0]], q[1], (q[2] as Vector3).normalized(), (q[3] as Vector3).normalized(), q[4], q[5], name + " " + q[0])


static func _stick(k: MeshKit, tree: TriangleMesh, field: Rect2, at: Vector3, out: Vector3, up: Vector3, wide: float, color: int, what: String) -> void:
	up = (up - out * up.dot(out)).normalized()
	var side := up.cross(out)
	var high := wide * field.size.y / field.size.x
	const NX := 14
	const NY := 6
	var p := []
	var n := []
	for j in NY + 1:
		for i in NX + 1:
			var from := at + side * wide * (float(i) / NX - 0.5) - up * high * (float(j) / NY - 0.5) + out * 0.05
			var hit := {}
			for tries in 6:              # genau auf einer Kante geht der Strahl manchmal hindurch
				hit = tree.intersect_ray(from * BIG, (-out + (side * 0.0021 + up * 0.0013) * tries).normalized())
				if not hit.is_empty():
					hit.position /= BIG
					break
			if hit.is_empty() or from.distance_to(hit.position) > 0.10:
				push_error("Aufkleber %s hängt in der Luft, %s: %s" % [what, from, hit])
				return
			var no: Vector3 = hit.normal
			p.append(hit.position + (no if no.dot(out) > 0.0 else -no) * 0.00035)
			n.append(no if no.dot(out) > 0.0 else -no)
	var tone := Craft.tone(Craft.LABEL, color)
	for j in NY:
		for i in NX:
			var ids := [j * (NX + 1) + i, j * (NX + 1) + i + 1, (j + 1) * (NX + 1) + i + 1, (j + 1) * (NX + 1) + i]
			var uv: Array = [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)].map(func(q: Vector2) -> Vector2: return (field.position + field.size * q / Vector2(NX, NY)) / 512.0)
			for c: int in [0, 1, 2, 0, 2, 3]:
				k.corner(p[ids[c]], (n[ids[c]] + out * 0.6).normalized(), uv[c], tone)
