class_name ToolDetails
extends RefCounted
## Aufkleber und Gravuren für die gebackenen Werkzeuge. Sie schmiegen sich an die Form, die aus Blender kommt.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd), im Spiel stecken sie schon im Modell.

## Felder in textures/craft/labels.webp, in Pixeln von 512 (tools/craft_labels.py)
const FIELDS := {
	"brand": Rect2(0, 0, 320, 96), "plate": Rect2(0, 104, 256, 128), "warning": Rect2(264, 104, 248, 128), "scale": Rect2(0, 240, 512, 40),
	"gears": Rect2(0, 288, 160, 80), "stamp": Rect2(168, 288, 256, 80), "battery": Rect2(0, 376, 256, 128), "turn": Rect2(432, 288, 80, 80), "etched": Rect2(264, 376, 248, 128),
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
	"Mallet": [["stamp", Vector3(0.0, 0.0, 0.03), Vector3.BACK, Vector3.UP, 0.054, 1], ["stamp", Vector3(0.0, 0.0, -0.03), Vector3.FORWARD, Vector3.UP, 0.054, 1]],
	"Saw": [["etched", Vector3(0.190, 0.060, 0.005), Vector3.BACK, Vector3(0.07, 1, 0), 0.074, 1], ["etched", Vector3(0.190, 0.060, -0.005), Vector3.FORWARD, Vector3(0.07, 1, 0), 0.074, 1]],
	"Japanese_saw": [["etched", Vector3(0.150, 0.055, 0.005), Vector3.BACK, Vector3.UP, 0.058, 1], ["etched", Vector3(0.150, 0.055, -0.005), Vector3.FORWARD, Vector3.UP, 0.058, 1]],
	"Electric_hammer": [
		["brand", Vector3(0.0620, 0.0, 0.035), Vector3.BACK, Vector3.UP, 0.036, 4], ["brand", Vector3(0.0620, 0.0, -0.035), Vector3.FORWARD, Vector3.UP, 0.036, 4],
		["gears", Vector3(0.0890, 0.036, 0), Vector3.UP, Vector3.LEFT, 0.020, 7], ["battery", Vector3(0.1520, -0.2040, 0.030), Vector3.BACK, Vector3.UP, 0.034, 7],
	],
	"Impulse_hammer": [
		["brand", Vector3(0.0720, 0.0, 0.035), Vector3.BACK, Vector3.UP, 0.040, 4], ["brand", Vector3(0.0720, 0.0, -0.035), Vector3.FORWARD, Vector3.UP, 0.040, 4],
		["gears", Vector3(0.0970, 0.036, 0), Vector3.UP, Vector3.LEFT, 0.020, 7], ["battery", Vector3(0.1490, -0.2050, 0.030), Vector3.BACK, Vector3.UP, 0.034, 7],
	],
	"Jackhammer": [
		["brand", Vector3(0.1580, 0.0, 0.050), Vector3.BACK, Vector3.UP, 0.066, 4], ["brand", Vector3(0.1580, 0.0, -0.050), Vector3.FORWARD, Vector3.UP, 0.066, 4],
		["warning", Vector3(0.2700, 0.0, 0.050), Vector3.BACK, Vector3.UP, 0.026, 7], ["warning", Vector3(0.2700, 0.0, -0.050), Vector3.FORWARD, Vector3.UP, 0.026, 7],
	],
	"Impact_driver": [
		["brand", Vector3(0.034, 0.1380, 0.002), Vector3.RIGHT, Vector3.FORWARD, 0.029, 6], ["brand", Vector3(-0.034, 0.1380, 0.002), Vector3.LEFT, Vector3.FORWARD, 0.029, 6],
		["battery", Vector3(-0.030, 0.1630, 0.2010), Vector3.LEFT, Vector3.FORWARD, 0.034, 7],
	],
	"Magnet_driver": [
		["brand", Vector3(0.034, 0.1660, 0.002), Vector3.RIGHT, Vector3.FORWARD, 0.029, 6], ["brand", Vector3(-0.034, 0.1660, 0.002), Vector3.LEFT, Vector3.FORWARD, 0.029, 6],
		["battery", Vector3(-0.030, 0.1950, 0.2000), Vector3.LEFT, Vector3.FORWARD, 0.034, 7],
	],
	"Jigsaw": [
		["brand", Vector3(-0.0660, 0.0620, 0.030), Vector3.BACK, Vector3.UP, 0.040, 5], ["brand", Vector3(-0.0660, 0.0620, -0.030), Vector3.FORWARD, Vector3.UP, 0.040, 5],
		["battery", Vector3(-0.182, 0.0970, 0.0), Vector3.LEFT, Vector3.UP, 0.036, 7],
	],
	"Lager_Schrauben": [["brand", Vector3(0.130, 0.330, 0.410), Vector3.BACK, Vector3.UP, 0.190, 7], ["brand", Vector3(0.130, 0.330, -0.410), Vector3.FORWARD, Vector3.UP, 0.190, 7]],
	"Lager_Glas": [["warning", Vector3(-0.240, 1.802, 0.0), Vector3.RIGHT, Vector3.UP, 0.120, 7]],
	"Lager_Holz": [["warning", Vector3(0.460, 1.200, 0.30), Vector3.RIGHT, Vector3.UP, 0.120, 7], ["brand", Vector3(0.460, 1.200, -0.20), Vector3.RIGHT, Vector3.UP, 0.170, 7]],
	"Materialkiste": [["brand", Vector3(0.038, 0.239, -0.260), Vector3.FORWARD, Vector3.UP, 0.080, 7], ["brand", Vector3(-0.038, 0.239, 0.260), Vector3.BACK, Vector3.UP, 0.080, 7]],
	"Flutlichtmast": [["brand", Vector3(0.0, 0.235, -0.240), Vector3.FORWARD, Vector3.UP, 0.230, 17], ["brand", Vector3(0.0, 0.380, 0.240), Vector3.BACK, Vector3.UP, 0.260, 17], ["warning", Vector3(0.222, 0.410, -0.240), Vector3.FORWARD, Vector3.UP, 0.070, 7]],
	"Drohne": [["brand", Vector3(0.0, 0.100, -0.045), Vector3.UP, Vector3.FORWARD, 0.050, 7]],
	"Aufzug_Rahmen": [["warning", Vector3(0.601, 1.420, -0.350), Vector3.BACK, Vector3.UP, 0.060, 7], ["warning", Vector3(-0.601, 1.420, -0.350), Vector3.BACK, Vector3.UP, 0.060, 7]],
	"Lager_Stein": [["brand", Vector3(-0.750, 0.130, -0.12), Vector3.LEFT, Vector3.UP, 0.150, 7]],
	"Stufe3": [["brand", Vector3(0.300, 1.173, 0.230), Vector3.FORWARD, Vector3.UP, 0.045, 7]],
	"Laser_saw": [
		["brand", Vector3(-0.0660, 0.0755, 0.030), Vector3.BACK, Vector3.UP, 0.040, 5], ["brand", Vector3(-0.0660, 0.0755, -0.030), Vector3.FORWARD, Vector3.UP, 0.040, 5],
		["warning", Vector3(0.0020, 0.0975, 0.028), Vector3.BACK, Vector3.UP, 0.022, 9], ["warning", Vector3(0.0020, 0.0975, -0.028), Vector3.FORWARD, Vector3.UP, 0.022, 9],
		["battery", Vector3(-0.187, 0.1070, 0.0), Vector3.LEFT, Vector3.UP, 0.036, 7],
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
	var tone := Craft.tone(Craft.LABEL, color, 0.85 if field == FIELDS.etched else 0.0)
	for j in NY:
		for i in NX:
			var ids := [j * (NX + 1) + i, j * (NX + 1) + i + 1, (j + 1) * (NX + 1) + i + 1, (j + 1) * (NX + 1) + i]
			var uv: Array = [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)].map(func(q: Vector2) -> Vector2: return (field.position + field.size * q / Vector2(NX, NY)) / 512.0)
			for c: int in [0, 1, 2, 0, 2, 3]:
				k.corner(p[ids[c]], (n[ids[c]] + out * 0.6).normalized(), uv[c], tone)
