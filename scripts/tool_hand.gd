class_name ToolHand
extends RefCounted
## Handwerkzeuge aus Geometrie: Rückensäge, Japansäge, Schraubendreher und Ratsche. Die Blätter haben geschränkte Zähne.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd).

## Bügel der Rückensäge: [x, y, halbe Dicke, halbe Tiefe], von oben an der Wange hinten herum nach unten
const LOOP := [
	[0.018, 0.1060, 0.0140, 0.0118], [-0.012, 0.1270, 0.0148, 0.0122], [-0.046, 0.1400, 0.0150, 0.0126], [-0.078, 0.1350, 0.0156, 0.0134], [-0.0965, 0.1130, 0.0168, 0.0150], [-0.0985, 0.0860, 0.0186, 0.0164],
	[-0.0960, 0.0600, 0.0192, 0.0170], [-0.0935, 0.0340, 0.0182, 0.0160], [-0.0960, 0.0060, 0.0162, 0.0140], [-0.0800, -0.0170, 0.0150, 0.0128], [-0.0460, -0.0210, 0.0146, 0.0122], [-0.0120, -0.0050, 0.0146, 0.0122], [0.018, 0.0150, 0.0140, 0.0118],
]


static func saw(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.WOOD, 8, 0.35)
	ToolParts.sweep(k, LOOP, 0.0, 0.0, 12.0, 96, 0.0, 2.6)
	for q: Array in [[[-0.060, 0.1385], [-0.084, 0.1405], [-0.107, 0.1465], [-0.1230, 0.1560]], [[-0.056, -0.0205], [-0.080, -0.0220], [-0.104, -0.0270], [-0.1200, -0.0360]]]:      # Hörner
		var rows := []
		for i in 13:
			var t := i / 12.0
			var a := lerpf(0.0, 2.999, t)
			var j := int(a)
			var p := Vector2(q[0 + j][0], q[0 + j][1]).lerp(Vector2(q[1 + j][0], q[1 + j][1]), a - j)
			var d := (Vector2(q[1 + j][0], q[1 + j][1]) - Vector2(q[j][0], q[j][1])).normalized()
			var w := sqrt(1.0 - t * t)
			rows.append([Vector3(p.x, p.y, 0), Vector3(-d.y, d.x, 0) * lerpf(0.0148, 0.0105, t) * w, Vector3(0, 0, 0.0125 * lerpf(1.0, 0.8, t) * w)])
		ToolParts.loft(k, rows, 2.4, 24)
	# Wange mit geschweifter Vorderkante, die Fasen doppelt
	var edge := PackedVector2Array([Vector2(-0.016, 0.006), Vector2(0.000, 0.000), Vector2(0.040, 0.000), Vector2(0.050, 0.004), Vector2(0.055, 0.012), Vector2(0.054, 0.022), Vector2(0.049, 0.030), Vector2(0.047, 0.038), Vector2(0.050, 0.047), Vector2(0.055, 0.056), Vector2(0.055, 0.066), Vector2(0.050, 0.076), Vector2(0.046, 0.086), Vector2(0.046, 0.098), Vector2(0.040, 0.108), Vector2(0.028, 0.114), Vector2(0.000, 0.118), Vector2(-0.016, 0.112)])
	ToolParts.plate(k, edge, Transform3D(), 0.0132, 0.0026)
	k.tone = Craft.tone(Craft.RUBBER, 20)            # eingeschnittene Zierlinie
	for s: float in [-1.0, 1.0]:
		var line := []
		for i in range(4, 15):
			var p := edge[i] + (Vector2(0.018, 0.058) - edge[i]).normalized() * 0.0075
			line.append(Vector3(p.x, p.y, s * 0.0132))
		k.tube(PackedVector3Array(line), 0.0006, 6)
	k.tone = Craft.tone(Craft.LACQUER, 5)
	ToolParts.sweep(k, LOOP, 0.0, 4.55, 4.95, 6, 0.0011, 2.6)
	for s: float in [-1.0, 1.0]:                     # Messingschrauben, eine davon als Medaillon
		for q: Array in [[0.0330, 0.0220, 0.0072], [0.0300, 0.0900, 0.0072], [0.0120, 0.0560, 0.0112]]:
			var at := Vector3(q[0], q[1], s * 0.0128)
			var r: float = q[2]
			k.tone = Craft.tone(Craft.BRASS, 25)
			ToolParts.turned(k, at, Vector3(0, 0, s), [Vector2(r, 0), Vector2(r, 0.0012), Vector2(r * 0.93, 0.0019), Vector2(r * 0.80, 0.0019), Vector2(r * 0.76, 0.0014), Vector2(r * 0.70, 0.0014), Vector2(r * 0.64, 0.0022), Vector2(0, 0.0026)], 28)
			k.tone = Craft.tone(Craft.RUBBER, 23)
			if r < 0.01:
				k.box(at + Vector3(0, 0, s * 0.0024), Vector3(r * 1.25, 0.0011, 0.0008), Basis(Vector3.BACK, 0.5 + q[1] * 9.0), 0.0002)
			else:
				for i in 8:
					var a := TAU * i / 8
					k.box(at + Vector3(cos(a), sin(a), 0) * r * 0.88 + Vector3(0, 0, s * 0.0019), Vector3(0.0009, 0.0009, 0.0006), Basis(Vector3.BACK, a), 0.0002)
	_blade(k, PackedVector2Array([Vector2(0.345, 0.004), Vector2(0.348, 0.007), Vector2(0.348, 0.0960), Vector2(-0.002, 0.1200), Vector2(-0.002, 0.004)]), 0.058, 0.344, 0.0055, 0.0058, 0.35, 0.00055)
	_spine(k, Vector2(-0.004, 0.1245), Vector2(0.348, 0.1000), 0.0075)
	# Schutzleiste aus Messing vorn am Blatt
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.box(Vector3(0.0585, 0.0560, 0), Vector3(0.0050, 0.0900, 0.0062), Basis(), 0.0012)
	for y: float in [0.0220, 0.0560, 0.0900]:
		for s: float in [-1.0, 1.0]:
			ToolParts.turned(k, Vector3(0.0585, y, s * 0.0030), Vector3(0, 0, s), [Vector2(0.0017, 0), Vector2(0.0014, 0.0007), Vector2(0, 0.0009)], 10)


## Blatt mit Zähnen von a bis b, alle step m einer, high tief. lean: wo im Zahn die Spitze sitzt. Abwechselnd nach links und rechts geschränkt
static func _blade(k: MeshKit, poly: PackedVector2Array, a: float, b: float, step: float, high: float, lean: float, half: float) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1, 0.85)
	ToolParts.plate(k, poly, Transform3D(), half, 0.0002)
	var n := int((b - a) / step)
	var base := poly[poly.size() - 1].y + 0.0004
	for i in n:
		var x := a + i * step
		var s := (1.0 if i % 2 == 0 else -1.0)
		var tip := Vector3(x + step * lean, base - high, s * half * 1.5)
		var l := Vector3(x, base, 0)
		var r := Vector3(x + step, base, 0)
		var z := Vector3(0, 0, half)
		var e := Vector3(0, 0, half * 0.25)
		for q: Array in [[l + z, r + z, tip + e, tip + e], [l - z, r - z, tip - e, tip - e], [l + z, l - z, tip - e, tip + e], [r + z, r - z, tip - e, tip + e]]:
			var no: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
			if no.dot((q[0] + q[1]) * 0.5 - (l + r + tip) / 3.0) < 0.0:
				no = -no
			k.quads(q[0], q[1], q[2], q[3], no, no, no, no)


## Rücken aus gefaltetem Messing: oben Wulst, seitlich zwei Lippen, an den Enden eine Kugel
static func _spine(k: MeshKit, from: Vector2, to: Vector2, high: float) -> void:
	var d := (to - from).normalized()
	var up := Vector3(-d.y, d.x, 0)
	var a := Vector3(from.x, from.y, 0)
	var b := Vector3(to.x, to.y, 0)
	var line := func(off: float, h: float, z: float, soft: float) -> void:
		var rows := []
		for q: Array in [[0.0, 0.0], [0.0, 0.8], [0.004, 1.0], [0.25, 1.0], [0.5, 1.0], [0.75, 1.0], [0.996, 1.0], [1.0, 0.8], [1.0, 0.0]]:
			rows.append([a.lerp(b, q[0]) + up * off, up * h * q[1], Vector3(0, 0, z * q[1])])
		ToolParts.loft(k, rows, soft, 20)
	k.tone = Craft.tone(Craft.BRASS, 25)
	line.call(0.0, high, 0.0042, 5.0)
	line.call(high * 0.85, 0.0028, 0.0058, 2.0)
	line.call(-high * 0.88, 0.0011, 0.0050, 2.0)
	line.call(0.0008, 0.0007, 0.0047, 2.0)
	for t: float in [0.04, 0.35, 0.66, 0.96]:
		for s: float in [-1.0, 1.0]:
			ToolParts.turned(k, a.lerp(b, t) - up * high * 0.42 + Vector3(0, 0, s * 0.0040), Vector3(0, 0, s), [Vector2(0.0021, 0), Vector2(0.0019, 0.0008), Vector2(0.0010, 0.0014), Vector2(0, 0.0015)], 12)
	ToolParts.turned(k, b, Vector3(d.x, d.y, 0), [Vector2(0.0030, -0.002), Vector2(0.0030, 0.0020), Vector2(0.0050, 0.0040), Vector2(0.0056, 0.0070), Vector2(0.0046, 0.0100), Vector2(0, 0.0118)], 20)


const HAFT := [[-0.300, 0.0175, 0.0185], [-0.292, 0.0200, 0.0212], [-0.270, 0.0202, 0.0216], [-0.240, 0.0196, 0.0210], [-0.130, 0.0186, 0.0200], [-0.050, 0.0176, 0.0190], [-0.020, 0.0172, 0.0184]]

static func japanese(k: MeshKit) -> void:
	const Y := 0.045
	k.tone = Craft.tone(Craft.WOOD, 8)
	var rows := [[Vector3(-0.3040, Y, 0), Vector3.ZERO, Vector3.ZERO], [Vector3(-0.3036, Y, 0), Vector3(0, 0.0140, 0), Vector3(0, 0, 0.0148)]]
	for i in 25:
		var q := ToolHammer._at(HAFT, lerpf(-0.300, -0.010, i / 24.0))
		rows.append([Vector3(lerpf(-0.300, -0.010, i / 24.0), Y, 0), Vector3(0, q[1], 0), Vector3(0, 0, q[2])])
	ToolParts.loft(k, rows, 2.3, 36)
	# Wicklung aus Rattan, schräg gewunden, an beiden Enden abgebunden
	k.tone = Craft.tone(Craft.CLOTH, 27, 0.4)
	var g := []
	for i in 221:
		var x := lerpf(-0.232, -0.046, i / 220.0)
		var q := ToolHammer._at(HAFT, x)
		var row := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28
			var r := 0.0006 + 0.0015 * sqrt(absf(sin(PI * (x / 0.0050 + a / TAU)))) * minf(1.0, minf(i, 220 - i) / 3.0)
			row.append(Vector3(x, Y + cos(a) * (q[1] + r), sin(a) * (q[2] + r)))
		g.append(row)
	ToolHammer.skin(k, g)
	for x: float in [-0.2345, -0.0435]:
		var q := ToolHammer._at(HAFT, x)
		k.tone = Craft.tone(Craft.CLOTH, 20)
		for i in 3:
			rows = []
			for p: Array in [[-0.0011, 0.0], [-0.0008, 0.0014], [0.0, 0.0020], [0.0008, 0.0014], [0.0011, 0.0]]:
				rows.append([Vector3(x + (i - 1) * 0.0020 + p[0], Y, 0), Vector3(0, q[1] + p[1], 0), Vector3(0, 0, q[2] + p[1])])
			ToolParts.loft(k, rows, 2.0, 28)
	k.tone = Craft.tone(Craft.LACQUER, 5)
	rows = []
	for p: Array in [[-0.2690, 0.0], [-0.2690, 0.0012], [-0.2680, 0.0018], [-0.2600, 0.0018], [-0.2590, 0.0012], [-0.2590, 0.0]]:
		rows.append([Vector3(p[0], Y, 0), Vector3(0, 0.0200 + p[1], 0), Vector3(0, 0, 0.0214 + p[1])])
	ToolParts.loft(k, rows, 2.3, 32)
	# Kordel zum Aufhängen durch das Griffende
	k.tone = Craft.tone(Craft.CLOTH, 27)
	var cord := PackedVector3Array()
	for i in 21:
		var a := lerpf(-0.42, TAU - PI + 0.42, i / 20.0) + PI * 0.5
		cord.append(Vector3(-0.3130 + cos(a) * 0.0220, Y - 0.0100 + sin(a) * 0.0100, sin(a * 1.0) * 0.0040))
	k.tube(cord, 0.0016, 8)
	# Zwinge und Klemmung des Wechselblatts
	k.tone = Craft.tone(Craft.BRASS, 25)
	rows = []
	for p: Array in [[-0.0300, 0.0], [-0.0300, 0.0014], [-0.0292, 0.0022], [-0.0275, 0.0022], [-0.0265, 0.0012], [-0.0225, 0.0012], [-0.0215, 0.0006], [-0.0205, 0.0012], [-0.0195, 0.0006], [-0.0185, 0.0012], [-0.0060, 0.0012], [-0.0050, 0.0022], [-0.0020, 0.0022], [-0.0010, 0.0010], [-0.0010, -0.0060]]:
		rows.append([Vector3(p[0], Y, 0), Vector3(0, 0.0178 + p[1], 0), Vector3(0, 0, 0.0190 + p[1])])
	ToolParts.loft(k, rows, 2.3, 40)
	k.tone = Craft.tone(Craft.DARK, 2)
	var jaw := PackedVector2Array([Vector2(-0.004, 0.024), Vector2(0.018, 0.012), Vector2(0.036, 0.012), Vector2(0.044, 0.022), Vector2(0.046, 0.052), Vector2(0.040, 0.070), Vector2(0.024, 0.076), Vector2(-0.004, 0.066)])
	for s: float in [-1.0, 1.0]:
		ToolParts.plate(k, jaw, Transform3D(Basis(), Vector3(0, 0, s * 0.0038)), 0.0022, 0.0009)
		for q: Vector2 in [Vector2(0.030, 0.024), Vector2(0.030, 0.060)]:
			ToolParts.screw(k, Vector3(q.x, q.y, s * 0.0060), Vector3(0, 0, s), 0.0036)
		k.tone = Craft.tone(Craft.DARK, 2)
	k.tone = Craft.tone(Craft.BRASS, 25)             # Rändelmutter
	ToolParts.turned(k, Vector3(0.012, 0.044, 0.0060), Vector3.BACK, [Vector2(0.0080, 0), Vector2(0.0080, 0.0010), Vector2(0.0088, 0.0016), Vector2(0.0088, 0.0052), Vector2(0.0078, 0.0062), Vector2(0.0040, 0.0062), Vector2(0.0036, 0.0054), Vector2(0, 0.0054)], 14)
	_blade(k, PackedVector2Array([Vector2(0.446, 0.0050), Vector2(0.456, 0.0200), Vector2(0.450, 0.1040), Vector2(-0.002, 0.0830), Vector2(-0.002, 0.0240), Vector2(0.030, 0.0200), Vector2(0.044, 0.0140), Vector2(0.052, 0.0050)]), 0.053, 0.445, 0.0040, 0.0068, 0.62, 0.0004)
	_spine(k, Vector2(-0.003, 0.0875), Vector2(0.448, 0.1080), 0.0055)


# --- Schraubendreher ---

const HILT := [[0.1480, 0.0165], [0.1580, 0.0190], [0.1720, 0.0200], [0.1840, 0.0208], [0.2000, 0.0232], [0.2200, 0.0246], [0.2400, 0.0248], [0.2620, 0.0238], [0.2800, 0.0224], [0.2900, 0.0226], [0.3000, 0.0232], [0.3060, 0.0222], [0.3100, 0.0190]]

static func driver(k: MeshKit, ratchet_: bool) -> void:
	# Heft mit tiefen Kehlen
	var ys := []
	for i in 61:
		ys.append(lerpf(0.1480, 0.3100, i / 60.0))
	var g := []
	for y: float in ys:
		var r: float = ToolHammer._at(HILT, y)[1]
		var deep := 0.0026 * smoothstep(0.1880, 0.2040, y) * smoothstep(0.2860, 0.2700, y)
		var row := PackedVector3Array()
		for i in 80:
			var a := TAU * i / 80
			row.append(Vector3(cos(a), 0, sin(a)) * (r - deep * pow(0.5 + 0.5 * cos(a * 8.0), 2.0)) + Vector3(0, y, 0))
		g.append(row)
	ToolHammer.skin(k, g, func(i: int, j: int) -> Vector2: return Vector2(i * 0.0019, ys[j]), func(j: int) -> Color: return Craft.tone(Craft.WOOD, 8, smoothstep(0.075, 0.035, absf(ys[j] - 0.225)) * 0.8))
	# Schlagkappe mit Sechskant
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0205, 0.3070), Vector2(0.0205, 0.3090), Vector2(0.0195, 0.3112), Vector2(0.0150, 0.3135), Vector2(0.0130, 0.3135), Vector2(0.0126, 0.3128), Vector2(0.0108, 0.3128)], 40)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0104, 0.3120), Vector2(0.0104, 0.3150), Vector2(0.0094, 0.3160), Vector2(0, 0.3164)], 6)
	k.tone = Craft.tone(Craft.LACQUER, 6)
	k.lathe(Vector3.ZERO, [Vector2(0.0222, 0.2880), Vector2(0.0242, 0.2882), Vector2(0.0248, 0.2892), Vector2(0.0250, 0.2935), Vector2(0.0248, 0.2978), Vector2(0.0242, 0.2988), Vector2(0.0222, 0.2990)], 48)
	# Zwinge: gerändeltes Band zwischen zwei Wülsten, vernietet
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0150, 0.1450), Vector2(0.0196, 0.1450), Vector2(0.0210, 0.1458), Vector2(0.0214, 0.1472), Vector2(0.0208, 0.1486), Vector2(0.0202, 0.1492), Vector2(0.0202, 0.1520), Vector2(0.0204, 0.1540)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.0206, 0.1640), Vector2(0.0206, 0.1770), Vector2(0.0214, 0.1782), Vector2(0.0222, 0.1796), Vector2(0.0222, 0.1812), Vector2(0.0214, 0.1824), Vector2(0.0200, 0.1828)], 48)
	g = []
	for q: Array in [[0.1535, 0.0204, 0.0], [0.1540, 0.0208, 0.4], [0.1550, 0.0210, 1.0], [0.1630, 0.0210, 1.0], [0.1640, 0.0208, 0.4], [0.1645, 0.0204, 0.0]]:
		var row := PackedVector3Array()
		for i in 144:
			var a := TAU * i / 144
			row.append(Vector3(cos(a), 0, sin(a)) * (q[1] + 0.0006 * q[2] * (1.0 if i % 4 < 2 else -1.0)) + Vector3(0, q[0], 0))
		g.append(row)
	ToolHammer.skin(k, g)
	for i in 3:
		var a := TAU * i / 3
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(cos(a) * 0.0204, 0.1705, sin(a) * 0.0204), Vector3(cos(a), 0, sin(a)), [Vector2(0.0022, 0), Vector2(0.0020, 0.0008), Vector2(0, 0.0012)], 12)
	if not ratchet_:
		k.tone = Craft.tone(Craft.DARK, 2)
		k.lathe(Vector3.ZERO, [Vector2(0.0080, 0.1230), Vector2(0.0110, 0.1236), Vector2(0.0122, 0.1250), Vector2(0.0122, 0.1290), Vector2(0.0112, 0.1302), Vector2(0.0112, 0.1330), Vector2(0.0150, 0.1370), Vector2(0.0172, 0.1400), Vector2(0.0172, 0.1450), Vector2(0.0150, 0.1456)], 40)
		_shank(k)
		return
	# Gehäuse der Sperrklinke mit Umschalter
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0200, 0.1350), Vector2(0.0236, 0.1352), Vector2(0.0242, 0.1360), Vector2(0.0242, 0.1420), Vector2(0.0230, 0.1440), Vector2(0.0190, 0.1462)], 48)
	for i in 4:
		var a := TAU * (i + 0.5) / 4
		ToolParts.screw(k, Vector3(cos(a) * 0.0240, 0.1392, sin(a) * 0.0240), Vector3(cos(a), 0, sin(a)), 0.0020)
	k.tone = Craft.tone(Craft.LACQUER, 17)
	k.box(Vector3(0, 0.1392, -0.0250), Vector3(0.0090, 0.0050, 0.0040), Basis(), 0.0012)
	for i in 3:
		k.box(Vector3((i - 1) * 0.0022, 0.1392, -0.0270), Vector3(0.0010, 0.0044, 0.0012), Basis(), 0.0003)


## Was sich an der Ratsche dreht: Zahnrad zwischen zwei Scheiben, Klinge
static func ratchet(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	var g := []
	for q: Array in [[0.1110, 0.0], [0.1112, 1.0], [0.1290, 1.0], [0.1292, 0.0]]:
		var row := PackedVector3Array()
		for i in 120:                 # 24 Sägezähne
			var a := TAU * i / 120
			row.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.0170, 0.0205 + 0.0030 * [0.0, 0.25, 0.5, 0.75, 1.0][i % 5], q[1]) + Vector3(0, q[0], 0))
		g.append(row)
	ToolHammer.skin(k, g)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0080, 0.0990), Vector2(0.0120, 0.0992), Vector2(0.0140, 0.1010), Vector2(0.0180, 0.1040), Vector2(0.0240, 0.1050), Vector2(0.0250, 0.1060), Vector2(0.0250, 0.1100), Vector2(0.0242, 0.1112), Vector2(0.0170, 0.1114)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.0170, 0.1286), Vector2(0.0242, 0.1288), Vector2(0.0250, 0.1298), Vector2(0.0250, 0.1326), Vector2(0.0242, 0.1336), Vector2(0.0190, 0.1338)], 48)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0250, 0.1068), Vector2(0.0256, 0.1072), Vector2(0.0256, 0.1088), Vector2(0.0250, 0.1092)], 48)
	for i in 6:                       # Bohrungen in der Scheibe
		var a := TAU * i / 6
		k.tone = Craft.tone(Craft.RUBBER, 23)
		ToolParts.turned(k, Vector3(cos(a) * 0.0195, 0.1046, sin(a) * 0.0195), Vector3(cos(a) * 0.15, -1, sin(a) * 0.15), [Vector2(0.0022, -0.001), Vector2(0.0022, 0.0004), Vector2(0, 0.0004)], 12)
	_shank(k)


## Klinge: Sechskantansatz, runder Schaft mit Ringen, brünierte Spitze
static func _shank(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0060, 0.0880), Vector2(0.0088, 0.0900), Vector2(0.0088, 0.1280)], 6)
	k.lathe(Vector3.ZERO, [Vector2(0.0048, 0.0230), Vector2(0.0058, 0.0240), Vector2(0.0058, 0.0300), Vector2(0.0052, 0.0304), Vector2(0.0052, 0.0314), Vector2(0.0058, 0.0318), Vector2(0.0058, 0.0338), Vector2(0.0052, 0.0342), Vector2(0.0052, 0.0352), Vector2(0.0058, 0.0356), Vector2(0.0060, 0.0900)], 28)
	k.tone = Craft.tone(Craft.DARK, 2)
	ToolParts.loft(k, [[Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3(0.0058, 0, 0), Vector3(0, 0, 0.0009)], [Vector3(0, 0.0060, 0), Vector3(0.0062, 0, 0), Vector3(0, 0, 0.0013)], [Vector3(0, 0.0120, 0), Vector3(0.0060, 0, 0), Vector3(0, 0, 0.0024)], [Vector3(0, 0.0180, 0), Vector3(0.0053, 0, 0), Vector3(0, 0, 0.0040)], [Vector3(0, 0.0235, 0), Vector3(0.0050, 0, 0), Vector3(0, 0, 0.0050)]], 2.8, 28)
