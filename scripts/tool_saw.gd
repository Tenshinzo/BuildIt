class_name ToolSaw
extends RefCounted
## Handkreissäge: Haube, Pendelhaube, Motor, Bügelgriff, Akku und Anschläge. Aus Blender bleiben Blatt und Grundplatte.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Koordinaten wie in Blender: Blatt vorn (+z), Vorschub nach +x.

const HUB := Vector3(0, 0.04, 0)
const MOTOR := Vector3(-0.004, 0.064, 0)
const BOW := -0.012              ## Mitte des Bügelgriffs
const HANDLE := [
	[0.034, 0.104, 0.0150, 0.0130], [0.029, 0.130, 0.0142, 0.0132], [0.011, 0.1500, 0.0148, 0.0138], [-0.020, 0.1600, 0.0162, 0.0150], [-0.060, 0.1630, 0.0176, 0.0158],
	[-0.098, 0.1635, 0.0172, 0.0154], [-0.124, 0.1535, 0.0156, 0.0150], [-0.1365, 0.1330, 0.0146, 0.0150], [-0.1340, 0.1120, 0.0160, 0.0165], [-0.1240, 0.0960, 0.0200, 0.0190],
]


static func add(k: MeshKit) -> void:
	_guard(k)
	_motor(k)
	_handle(k)
	battery(k)
	_shoe(k)


## Haube aus zwei Schalen: Profil (Radius, z) um die Nabe gedreht, von from bis to Grad
static func _shell(k: MeshKit, outer: Array, inner: Array, from: float, to: float, steps: int, a: Color, b: Color) -> void:
	var at := func(p: Vector2, i: int) -> Vector3:
		var w := deg_to_rad(lerpf(from, to, float(i) / steps))
		return HUB + Vector3(cos(w) * p.x, sin(w) * p.x, p.y)
	for side in 2:
		var pr: Array = [outer, inner][side]
		k.tone = [a, b][side]
		var flat := []
		for i in pr.size() - 1:
			var d: Vector2 = pr[i + 1] - pr[i]
			flat.append(Vector2(-d.y, d.x).normalized() * (1.0 if side == 0 else -1.0))
		for i in pr.size() - 1:
			var np: Vector2 = flat[i] if i == 0 or flat[i].dot(flat[i - 1]) < 0.6 else (flat[i] + flat[i - 1]).normalized()
			var nq: Vector2 = flat[i] if i == pr.size() - 2 or flat[i].dot(flat[i + 1]) < 0.6 else (flat[i] + flat[i + 1]).normalized()
			for j in steps:
				var n := []
				for e: Array in [[np, j], [np, j + 1], [nq, j + 1], [nq, j]]:
					n.append((at.call(e[0], e[1]) - HUB as Vector3).normalized())
				k.quads(at.call(pr[i], j), at.call(pr[i], j + 1), at.call(pr[i + 1], j + 1), at.call(pr[i + 1], j), n[0], n[1], n[2], n[3], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	k.tone = a
	for i: int in [0, steps]:
		var w := deg_to_rad(from if i == 0 else to)
		var n := Vector3(sin(w), -cos(w), 0) * (1.0 if i == 0 else -1.0)
		for j in outer.size() - 1:
			k.quad(at.call(outer[j], i), at.call(outer[j + 1], i), at.call(inner[j + 1], i), at.call(inner[j], i), n)


static func _on(deg: float, r: float, z: float) -> Vector3:
	return HUB + Vector3(cos(deg_to_rad(deg)) * r, sin(deg_to_rad(deg)) * r, z)


## Kastenprofil, das um die Nabe läuft: Rippen und Wülste auf der Haube
static func _arc(k: MeshKit, r: float, z: float, from: float, to: float, wide: float, high: float) -> void:
	var rows := []
	for i in 25:
		var a := lerpf(from, to, i / 24.0)
		var s := 0.0 if i == 0 or i == 24 else 1.0
		rows.append([_on(a, r, z), (_on(a, 1.0, 0.0) - HUB) * wide * s, Vector3(0, 0, high * s)])
	ToolParts.loft(k, rows, 4.0, 10)


static func _guard(k: MeshKit) -> void:
	const ORANGE := 5
	# Haube: Stufe außen, vertiefte Rinne, umlaufender Wulst. Hinten zu, vorn um die Nabe offen
	var outer := [Vector2(0.0520, 0.0148), Vector2(0.0580, 0.0148), Vector2(0.0588, 0.0162), Vector2(0.0776, 0.0162), Vector2(0.0784, 0.0146), Vector2(0.0800, 0.0144), Vector2(0.0806, 0.0160), Vector2(0.0836, 0.0160), Vector2(0.0858, 0.0140), Vector2(0.0862, 0.0110),
		Vector2(0.0862, 0.0060), Vector2(0.0846, 0.0048), Vector2(0.0846, -0.0048), Vector2(0.0862, -0.0060), Vector2(0.0862, -0.0110), Vector2(0.0850, -0.0145), Vector2(0.0800, -0.0160), Vector2(0.0, -0.0160)]
	var inner := []
	for p: Vector2 in outer:
		inner.append(Vector2(minf(p.x, 0.0815), clampf(p.y, -0.0125, 0.0120)))
	_shell(k, outer, inner, 22, 197, 44, Craft.tone(Craft.SHELL, ORANGE), Craft.tone(Craft.DARK, 2))
	# blanker Einsatz am Rand der Öffnung
	var lip := [Vector2(0.0512, 0.0118), Vector2(0.0508, 0.0160), Vector2(0.0514, 0.0168), Vector2(0.0540, 0.0168), Vector2(0.0548, 0.0160), Vector2(0.0548, 0.0140)]
	_shell(k, lip, lip.map(func(p: Vector2) -> Vector2: return Vector2(p.x + 0.0004, 0.0125)), 22, 197, 44, Craft.tone(Craft.STEEL, 1), Craft.tone(Craft.STEEL, 1))
	# Versteifungsrippen zwischen den Aufklebern, dazu Kühlschlitze
	k.tone = Craft.tone(Craft.SHELL, ORANGE)
	for a: float in [29, 33.5, 38, 156, 160.5, 165, 169.5, 174]:
		var out := _on(a, 1.0, 0.0) - HUB
		var rows := []
		for q: Array in [[0.0605, 0.0], [0.0608, 0.8], [0.0620, 1.0], [0.0745, 1.0], [0.0757, 0.8], [0.0760, 0.0]]:
			rows.append([_on(a, q[0], 0.0162), Vector3(-out.y, out.x, 0) * 0.0011 * q[1], Vector3(0, 0, 0.0016) * q[1]])
		ToolParts.loft(k, rows, 3.0, 10)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	for a: float in [83, 87.5, 92, 96.5, 101]:
		var out := _on(a, 1.0, 0.0) - HUB
		var rows := []
		for q: Array in [[0.0625, 0.0], [0.0628, 0.8], [0.0640, 1.0], [0.0730, 1.0], [0.0742, 0.8], [0.0745, 0.0]]:
			rows.append([_on(a, q[0], 0.0160), Vector3(-out.y, out.x, 0) * 0.0014 * q[1], Vector3(0, 0, 0.0006) * q[1]])
		ToolParts.loft(k, rows, 3.0, 10)
	for a: float in [25.0, 45.5, 77.0, 107.0, 150.0, 191.0]:
		k.tone = Craft.tone(Craft.SHELL, ORANGE)      # Dom, in dem die Schraube sitzt
		ToolParts.turned(k, _on(a, 0.0835, 0.0135), Vector3.BACK, [Vector2(0.0050, -0.010), Vector2(0.0050, 0.0030), Vector2(0.0044, 0.0037), Vector2(0.0, 0.0037)], 20)
		ToolParts.screw(k, _on(a, 0.0835, 0.0172), Vector3.BACK, 0.0027)
	# Pendelhaube: schaut vorn unter der festen Haube heraus, mit Hebel
	var steel := Craft.tone(Craft.STEEL, 22)
	var low := [Vector2(0.0460, 0.0100), Vector2(0.0780, 0.0100), Vector2(0.0800, 0.0090), Vector2(0.0806, 0.0070), Vector2(0.0806, -0.0070), Vector2(0.0800, -0.0090), Vector2(0.0780, -0.0100), Vector2(0.0460, -0.0100)]
	_shell(k, low, low.map(func(p: Vector2) -> Vector2: return Vector2(minf(p.x, 0.0790), clampf(p.y, -0.0085, 0.0085))), 7, 30, 10, steel, steel)
	k.tone = Craft.tone(Craft.DARK, 2)
	_arc(k, 0.0640, 0.0104, 9, 24, 0.0030, 0.0010)
	k.tone = Craft.tone(Craft.DARK, 2)
	var arm := []
	for q: Array in [[0.056, 14, 0.0104, 0.0], [0.057, 14, 0.0110, 0.0040], [0.072, 13, 0.0120, 0.0038], [0.084, 11, 0.0150, 0.0036], [0.094, 9, 0.0165, 0.0036], [0.0985, 8.5, 0.0165, 0.0030], [0.0995, 8.5, 0.0165, 0.0]]:
		arm.append([_on(q[1], q[0], q[2]), Vector3(0, q[3], 0), Vector3(0, 0, 0.0013 if q[3] > 0.0 else 0.0)])
	ToolParts.loft(k, arm, 5.0, 14)
	ToolParts.screw(k, _on(14, 0.060, 0.0124), Vector3.BACK, 0.0024)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	var grip: Array = [Vector2(0.0, -0.001), Vector2(0.0052, -0.001)]
	for i in 4:
		grip.append_array([Vector2(0.0052, 0.0010 + i * 0.0026), Vector2(0.0045, 0.0016 + i * 0.0026), Vector2(0.0045, 0.0026 + i * 0.0026), Vector2(0.0052, 0.0032 + i * 0.0026)])
	grip.append_array([Vector2(0.0050, 0.0122), Vector2(0.0038, 0.0132), Vector2(0.0, 0.0134)])
	ToolParts.turned(k, _on(9, 0.094, 0.0178), Vector3.BACK, grip, 20)
	# Spannflansch mit Sechskantschraube
	k.tone = Craft.tone(Craft.DARK, 2)
	ToolParts.turned(k, HUB, Vector3.BACK, [Vector2(0.0200, 0.0012), Vector2(0.0200, 0.0040), Vector2(0.0190, 0.0050), Vector2(0.0165, 0.0050), Vector2(0.0160, 0.0044), Vector2(0.0140, 0.0044), Vector2(0.0135, 0.0060), Vector2(0.0120, 0.0070), Vector2(0.0110, 0.0085), Vector2(0, 0.0085)], 40)
	for i in 4:
		var a := 45.0 + i * 90.0
		ToolParts.turned(k, _on(a, 0.0178, 0.0050), Vector3.BACK, [Vector2(0.0016, -0.0010), Vector2(0.0016, 0.0004), Vector2(0.0, 0.0006)], 10)
	k.tone = Craft.tone(Craft.STEEL, 1)
	ToolParts.turned(k, HUB, Vector3.BACK, [Vector2(0.0104, 0.0080), Vector2(0.0104, 0.0092), Vector2(0.0098, 0.0096), Vector2(0.0, 0.0096)], 28)
	ToolParts.turned(k, HUB, Vector3.BACK, [Vector2(0.0082, 0.0090), Vector2(0.0082, 0.0142), Vector2(0.0072, 0.0150), Vector2(0.0040, 0.0150), Vector2(0.0036, 0.0140), Vector2(0, 0.0140)], 6)


static func _motor(k: MeshKit) -> void:
	var back := Vector3.FORWARD
	k.tone = Craft.tone(Craft.DARK, 2)              # Getriebegehäuse aus Guss
	ToolParts.turned(k, MOTOR, back, [Vector2(0.0480, 0.0120), Vector2(0.0490, 0.0170), Vector2(0.0480, 0.0230), Vector2(0.0440, 0.0290), Vector2(0.0420, 0.0340), Vector2(0.0385, 0.0350)], 48)
	for i in 6:
		var a := TAU * (i + 0.5) / 6
		var p := MOTOR + Vector3(cos(a), sin(a), 0) * 0.0445
		k.tone = Craft.tone(Craft.DARK, 2)
		ToolParts.turned(k, p, back, [Vector2(0.0056, 0.012), Vector2(0.0054, 0.0310), Vector2(0.0046, 0.0320), Vector2(0, 0.0320)], 16)
		ToolParts.screw(k, p + back * 0.0320, back, 0.0030)
	k.tone = Craft.tone(Craft.SHELL, 5)             # Motor mit Kühlrippen
	ToolParts.turned(k, MOTOR, back, [Vector2(0.0385, 0.0335), Vector2(0.0385, 0.0370), Vector2(0.0365, 0.0390), Vector2(0.0365, 0.0760), Vector2(0.0385, 0.0780), Vector2(0.0385, 0.0830), Vector2(0.0370, 0.0840)], 48)
	for i in 26:
		var a := TAU * i / 26
		var out := Vector3(cos(a), sin(a), 0)
		k.box(MOTOR + out * 0.0372 + back * 0.0575, Vector3(0.0030, 0.0022, 0.0375), Basis(out, Vector3(-out.y, out.x, 0), Vector3.BACK), 0.0006)
	k.tone = Craft.tone(Craft.RUBBER, 23)           # Luftspalt mit Stegen
	ToolParts.turned(k, MOTOR, back, [Vector2(0.0345, 0.0830), Vector2(0.0345, 0.0920)], 40)
	k.tone = Craft.tone(Craft.SHELL, 7)
	for i in 18:
		var a := TAU * i / 18
		var out := Vector3(cos(a), sin(a), 0)
		k.box(MOTOR + out * 0.0360 + back * 0.0875, Vector3(0.0040, 0.0035, 0.0090), Basis(out, Vector3(-out.y, out.x, 0), Vector3.BACK), 0.0006)
	ToolParts.turned(k, MOTOR, back, [Vector2(0.0360, 0.0910), Vector2(0.0385, 0.0914), Vector2(0.0392, 0.0930), Vector2(0.0392, 0.1010), Vector2(0.0378, 0.1070), Vector2(0.0340, 0.1115), Vector2(0.0290, 0.1130), Vector2(0.0285, 0.1115), Vector2(0.0, 0.1115)], 48)
	for i in 10:                                     # Gitter im Deckel
		var a := TAU * i / 10
		var out := Vector3(cos(a), sin(a), 0)
		k.box(MOTOR + out * 0.0205 + back * 0.1120, Vector3(0.0150, 0.0030, 0.0030), Basis(out, Vector3(-out.y, out.x, 0), Vector3.BACK), 0.0008)
	k.tone = Craft.tone(Craft.BRASS, 25)
	ToolParts.turned(k, MOTOR, back, [Vector2(0.0128, 0.1110), Vector2(0.0128, 0.1134), Vector2(0.0116, 0.1142), Vector2(0.0106, 0.1134), Vector2(0.0, 0.1134)], 32)
	for i in 4:
		var a := TAU * (i + 0.5) / 4
		ToolParts.screw(k, MOTOR + Vector3(cos(a), sin(a), 0) * 0.0315 + back * 0.1122, back, 0.0026)
	for s: float in [-1.0, 1.0]:                     # Kappen der Kohlebürsten
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, MOTOR + Vector3(s * 0.0375, 0, 0) + back * 0.0970, Vector3(s, 0, 0), [Vector2(0.0056, 0), Vector2(0.0056, 0.0030), Vector2(0.0050, 0.0036), Vector2(0, 0.0036)], 16)


static func _handle(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.sweep(k, HANDLE, BOW, 0.0, 9.0, 60)
	ToolParts.sweep(k, [[-0.104, 0.094, 0.0130, 0.0120], [-0.086, 0.078, 0.0110, 0.0115], [-0.070, 0.074, 0.0125, 0.0120], [-0.055, 0.076, 0.0150, 0.0120]], BOW, 0.0, 3.0, 16)
	k.tone = Craft.tone(Craft.RUBBER, 23)            # Fuge zwischen den Halbschalen
	ToolParts.sweep(k, HANDLE, BOW, 0.2, 8.8, 60, 0.00035, 6.0, 0.00045)
	k.tone = Craft.tone(Craft.RUBBER, 7)             # weiche Auflage, hinten mit Rippen
	ToolParts.sweep(k, HANDLE, BOW, 2.55, 5.75, 28, 0.0011)
	for i in 6:
		ToolParts.sweep(k, HANDLE, BOW, 6.0 + i * 0.24, 6.13 + i * 0.24, 3, 0.0012)
	# Kragen, wo der Bügel in Haube und Akkuschacht übergeht
	k.tone = Craft.tone(Craft.SHELL, 7)
	ToolParts.sweep(k, HANDLE, BOW, 0.45, 0.62, 3, 0.0016)
	for q: Array in [[0.0305, 0.1230], [0.0030, 0.1540], [-0.1330, 0.1060], [-0.0790, 0.0760]]:
		var z := 0.0128 if q[1] > 0.08 else 0.0112
		k.tone = Craft.tone(Craft.SHELL, 5)
		ToolParts.turned(k, Vector3(q[0], q[1], BOW + z - 0.002), Vector3.BACK, [Vector2(0.0052, 0.0), Vector2(0.0050, 0.0030), Vector2(0.0044, 0.0036), Vector2(0, 0.0036)], 18)
		ToolParts.screw(k, Vector3(q[0], q[1], BOW + z + 0.0016), Vector3.BACK, 0.0026)
	# Schalter und Einschaltsperre
	k.tone = Craft.tone(Craft.SHELL, 7)
	var rows := []
	for q: Array in [[-0.064, 0.1450, 0.0], [-0.0635, 0.1448, 0.0050], [-0.058, 0.1425, 0.0068], [-0.045, 0.1400, 0.0072], [-0.032, 0.1410, 0.0068], [-0.0265, 0.1435, 0.0050], [-0.026, 0.1440, 0.0]]:
		rows.append([Vector3(q[0], q[1], BOW), Vector3(0, q[2], 0), Vector3(0, 0, q[2])])
	ToolParts.loft(k, rows, 3.0, 16)
	k.tone = Craft.tone(Craft.SHELL, 19)
	ToolParts.turned(k, Vector3(-0.0100, 0.1575, BOW), Vector3.BACK, [Vector2(0.0050, 0.0), Vector2(0.0050, 0.0165), Vector2(0.0042, 0.0176), Vector2(0, 0.0178)], 18)
	# Zusatzgriff vorn, gerippt, mit Kappe
	var out := Vector3(0.62, 0.78, 0).normalized()
	var root := Vector3(0.0500, 0.0890, BOW)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.turned(k, root, out, [Vector2(0.0175, 0.0), Vector2(0.0150, 0.0060), Vector2(0.0120, 0.0110), Vector2(0.0110, 0.0170), Vector2(0.0125, 0.0200), Vector2(0.0125, 0.0225), Vector2(0.0110, 0.0232)], 32)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	var knob: Array = [Vector2(0.0100, 0.0225), Vector2(0.0118, 0.0240)]
	for i in 5:
		var r: float = [0.0140, 0.0160, 0.0172, 0.0174, 0.0166][i]
		var h := 0.0262 + i * 0.0050
		knob.append_array([Vector2(r, h), Vector2(r + 0.0004, h + 0.0016), Vector2(r, h + 0.0030), Vector2(r - 0.0013, h + 0.0036), Vector2(r - 0.0013, h + 0.0044)])
	knob.append_array([Vector2(0.0150, 0.0520), Vector2(0.0118, 0.0550)])
	ToolParts.turned(k, root, out, knob, 36)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.turned(k, root, out, [Vector2(0.0120, 0.0546), Vector2(0.0112, 0.0562), Vector2(0.0060, 0.0572), Vector2(0, 0.0574)], 28)
	ToolParts.screw(k, root + out * 0.0572, out, 0.0024)


static func battery(k: MeshKit, dock := true) -> void:
	var c := Vector3(-0.118, 0, -0.030)
	var pack := func(list: Array, tone: Color) -> void:
		k.tone = tone
		var rows := []
		if list[0][1] < -0.002:                      # Boden
			rows.append([c + Vector3(0, list[0][0], 0), Vector3.ZERO, Vector3.ZERO])
		for q: Array in list:
			rows.append([c + Vector3(0, q[0], 0), Vector3(0.0265 + q[1], 0, 0), Vector3(0, 0, 0.0305 + q[1])])
		ToolParts.loft(k, rows, 7.0, 44)
	var list := [[0.0240, -0.0050], [0.0246, -0.0022], [0.0262, -0.0004], [0.0290, 0.0]]
	for i in 4:                                      # Rillen unten herum
		var y := 0.0335 + i * 0.0062
		list.append_array([[y, 0.0], [y + 0.0007, -0.0013], [y + 0.0020, -0.0013], [y + 0.0027, 0.0]])
	list.append_array([[0.0620, 0.0], [0.0940, 0.0], [0.0950, -0.0014], [0.0980, -0.0014]])
	pack.call(list, Craft.tone(Craft.SHELL, 7))
	pack.call([[0.0560, -0.0006], [0.0562, 0.0009], [0.0580, 0.0011], [0.0598, 0.0009], [0.0600, -0.0006]], Craft.tone(Craft.RUBBER, 5))
	k.tone = Craft.tone(Craft.SHELL, 5)              # Schacht, geht in den Bügel über
	var rows := []
	for q: Array in [[0.0955, 0.0262, 0.0302, -0.030], [0.0955, 0.0285, 0.0325, -0.030], [0.0965, 0.0292, 0.0332, -0.030], [0.1010, 0.0292, 0.0332, -0.030], [0.1050, 0.0280, 0.0318, -0.029], [0.1090, 0.0245, 0.0270, -0.025], [0.1130, 0.0200, 0.0215, -0.018], [0.1170, 0.0170, 0.0175, -0.013]]:
		rows.append([Vector3(-0.118 - (q[0] - 0.0955) * 0.6, q[0], q[3]), Vector3(q[1], 0, 0), Vector3(0, 0, q[2])])
	if dock:
		ToolParts.loft(k, rows, 5.0, 36)
	for s: float in [-1.0, 1.0]:                     # Entriegelung mit Griffrillen
		var z := c.z + s * 0.0305
		k.tone = Craft.tone(Craft.SHELL, 5)
		k.box(Vector3(-0.118, 0.0795, z), Vector3(0.0240, 0.0150, 0.0036), Basis(), 0.0014)
		k.tone = Craft.tone(Craft.RUBBER, 23)
		for i in 4:
			k.box(Vector3(-0.118, 0.0750 + i * 0.0030, z + s * 0.0017), Vector3(0.0180, 0.0010, 0.0008), Basis(), 0.0003)
	k.tone = Craft.tone(Craft.RUBBER, 23)            # Ladeanzeige
	k.box(Vector3(-0.1448, 0.0665, -0.030), Vector3(0.0014, 0.0068, 0.0320), Basis(), 0.0005)
	k.tone = Craft.tone(Craft.GLOW, 10)
	for i in 4:
		k.box(Vector3(-0.1456, 0.0665, -0.030 + (i - 1.5) * 0.0068), Vector3(0.0010, 0.0024, 0.0042), Basis(), 0.0003)


## Grundplatte: Sicken, Tiefen- und Gehrungsverstellung, Parallelanschlag
static func _shoe(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	for z: float in [-0.0660, -0.0560]:
		var rows := []
		for q: Array in [[-0.138, 0.0], [-0.136, 0.7], [-0.133, 1.0], [0.060, 1.0], [0.063, 0.7], [0.065, 0.0]]:
			rows.append([Vector3(q[0], 0.0030, z), Vector3(0, 0, 0.0024 * q[1]), Vector3(0, 0.0014 * q[1], 0)])
		ToolParts.loft(k, rows, 2.0, 12)
	# Führungsbogen für die Schnitttiefe, hinten neben der Haube
	var arc := []
	var slot := []
	for i in 17:
		var a := lerpf(203.0, 160.0, i / 16.0)
		var s := 1.0 if i < 16 else 0.75
		arc.append([_on(a, 0.0960, 0.0225), (_on(a, 1.0, 0.0) - HUB) * 0.0062 * s, Vector3(0, 0, 0.0011)])
		if i > 2 and i < 15:
			slot.append([_on(a, 0.0960, 0.0225), (_on(a, 1.0, 0.0) - HUB) * (0.0019 if i > 3 and i < 14 else 0.0), Vector3(0, 0, 0.0014)])
	arc.push_front([arc[0][0], arc[0][1] * 0.0, arc[0][2] * 0.0])
	arc.append([arc[-1][0], arc[-1][1] * 0.0, arc[-1][2] * 0.0])
	ToolParts.loft(k, arc, 8.0, 16)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	ToolParts.loft(k, slot, 6.0, 12)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.box(Vector3(-0.0900, 0.0050, 0.0225), Vector3(0.0200, 0.0045, 0.0110), Basis(), 0.0010)
	k.tone = Craft.tone(Craft.STEEL, 1)              # Klemmschraube mit Hebel
	ToolParts.turned(k, _on(176, 0.0960, 0.0225), Vector3.BACK, [Vector2(0.0062, 0.0010), Vector2(0.0062, 0.0030), Vector2(0.0054, 0.0036), Vector2(0, 0.0036)], 20)
	k.tone = Craft.tone(Craft.SHELL, 5)
	var lever := []
	for q: Array in [[-0.0060, 0.0], [-0.0058, 0.0042], [0.0, 0.0056], [0.0070, 0.0046], [0.0170, 0.0036], [0.0230, 0.0040], [0.0252, 0.0030], [0.0256, 0.0]]:
		lever.append([_on(176, 0.0960, 0.0282) + Vector3(-0.35, 0.94, 0) * q[0], Vector3(0.94, 0.35, 0) * q[1], Vector3(0, 0, 0.0026 if q[1] > 0.0 else 0.0)])
	ToolParts.loft(k, lever, 3.2, 16)
	# Winkelbogen vorn: steht quer, mit Langloch und Flügelmutter
	var fan := PackedVector2Array([Vector2(-0.030, 0.0), Vector2(0.030, 0.0)])
	for i in 17:
		var a := PI * i / 16
		fan.append(Vector2(cos(a) * 0.0290, 0.0060 + sin(a) * 0.0290))
	var x := Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(0.0870, 0.0025, -0.0480))
	k.tone = Craft.tone(Craft.DARK, 2)
	ToolParts.plate(k, fan, x, 0.0014)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	var cut := []
	for i in 15:
		var a := lerpf(0.35, PI - 0.35, i / 14.0)
		var d := x.basis * Vector3(cos(a), sin(a), 0)
		cut.append([x * Vector3(cos(a) * 0.0215, 0.0060 + sin(a) * 0.0215, 0), d * (0.0020 if i > 0 and i < 14 else 0.0), Vector3.RIGHT * 0.0018])
	ToolParts.loft(k, cut, 6.0, 12)
	k.tone = Craft.tone(Craft.BONE, 9)               # Gradstriche
	for i in 9:
		var a := lerpf(0.45, PI - 0.45, i / 8.0)
		k.box(x * Vector3(cos(a) * 0.0264, 0.0060 + sin(a) * 0.0264, 0.0015), Vector3(0.0004, 0.0007, 0.0034 if i % 4 == 0 else 0.0022), Basis(x.basis.z, x.basis * Vector3(-sin(a), cos(a), 0), x.basis * Vector3(cos(a), sin(a), 0)), 0.0001)
	k.tone = Craft.tone(Craft.BRASS, 25)
	var nut := x * Vector3(0.0, 0.0275, 0.0018)
	ToolParts.turned(k, nut, Vector3.RIGHT, [Vector2(0.0066, 0), Vector2(0.0062, 0.0030), Vector2(0.0046, 0.0062), Vector2(0.0, 0.0066)], 20)
	for s: float in [-1.0, 1.0]:
		ToolParts.loft(k, [[nut + Vector3(0.0020, 0, s * 0.0030), Vector3(0.0016, 0, 0), Vector3(0, 0.0030, 0)], [nut + Vector3(0.0050, 0.0010, s * 0.0085), Vector3(0.0013, 0, 0), Vector3(0, 0.0044, 0)], [nut + Vector3(0.0072, 0.0018, s * 0.0130), Vector3(0.0010, 0, 0), Vector3(0, 0.0040, 0)], [nut + Vector3(0.0078, 0.0018, s * 0.0146), Vector3.ZERO, Vector3.ZERO]], 2.4, 14)
	k.tone = Craft.tone(Craft.DARK, 2)               # Ausleger vom Winkelbogen zum Getriebe
	ToolParts.loft(k, [[Vector3(0.0870, 0.0230, -0.0420), Vector3(0, 0.0070, 0), Vector3(0, 0, 0.0016)], [Vector3(0.0700, 0.0280, -0.0330), Vector3(0, 0.0080, 0), Vector3(0, 0, 0.0016)], [Vector3(0.0380, 0.0420, -0.0240), Vector3(0, 0.0110, 0), Vector3(0, 0, 0.0020)]], 6.0, 14)
	# Parallelanschlag: Vierkant durch zwei Laschen, am Ende die Führung
	k.tone = Craft.tone(Craft.STEEL, 22)
	k.box(Vector3(0.0935, 0.0080, 0.0000), Vector3(0.0080, 0.0030, 0.1720), Basis(), 0.0005)
	k.box(Vector3(0.0800, 0.0085, 0.0870), Vector3(0.0560, 0.0150, 0.0030), Basis(), 0.0010)
	k.tone = Craft.tone(Craft.DARK, 2)
	for z: float in [-0.0680, 0.0300]:
		k.box(Vector3(0.0935, 0.0072, z), Vector3(0.0130, 0.0082, 0.0100), Basis(), 0.0012)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.turned(k, Vector3(0.0935, 0.0110, 0.0300), Vector3.UP, [Vector2(0.0030, 0), Vector2(0.0030, 0.0030), Vector2(0.0072, 0.0034), Vector2(0.0076, 0.0046), Vector2(0.0076, 0.0082), Vector2(0.0068, 0.0092), Vector2(0, 0.0094)], 9)
	# Schnittanzeiger an der Vorderkante
	k.tone = Craft.tone(Craft.LACQUER, 19)
	k.box(Vector3(0.1010, 0.0046, 0.0), Vector3(0.0120, 0.0016, 0.0024), Basis(Vector3.BACK, 0.5), 0.0003)


## Blatt: Dehnschlitze mit Bohrung und ein gedrehter Ring, auf beiden Seiten
static func blade(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.RUBBER, 23)
		for i in 4:
			var from := 20.0 + i * 90.0
			var rows := []
			for j in 13:
				var t := j / 12.0
				var a := deg_to_rad(from + 34.0 * t)
				var r := 0.0500 + 0.0100 * sin(t * PI)
				var d := Vector3(cos(a), sin(a), 0)
				rows.append([d * r + Vector3(0, 0, s * 0.0010), d * 0.0007, Vector3(0, 0, 0.0004)])
			ToolParts.loft(k, rows, 3.0, 8)
			for t: float in [0.0, 34.0]:
				var a := deg_to_rad(from + t)
				ToolParts.turned(k, Vector3(cos(a), sin(a), 0) * 0.0500 + Vector3(0, 0, s * 0.0009), Vector3(0, 0, s), [Vector2(0.0019, 0), Vector2(0.0018, 0.0005), Vector2(0, 0.0005)], 12)
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(0, 0, s * 0.0008), Vector3(0, 0, s), [Vector2(0.0300, 0), Vector2(0.0298, 0.0006), Vector2(0.0280, 0.0006), Vector2(0.0278, 0.0)], 48)
