class_name ToolPower
extends RefCounted
## Elektrische Hämmer und die beiden großen Schrauber. Gehäuse, Griff und Akku kommen aus ToolDrill, hier stehen Nase, Kopf und Technik.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Gerechnet wird wie beim Akkuschrauber: Achse entlang y, oben ist -z.

## Die Hämmer schlagen nach -x, ihr Griff zeigt nach unten
static func _side(k: MeshKit) -> Transform3D:
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), Vector3.ZERO)
	return was


static func _dir(i: int, n: int, turn := 0.0) -> Vector3:
	var a := TAU * i / n + turn
	return Vector3(cos(a), 0, sin(a))


## Kasten, der von der Achse weg zeigt: Rippe auf einem Drehteil
static func _rib(k: MeshKit, d: Vector3, r: float, y: float, size: Vector3, tilt := 0.0) -> void:
	k.box(d * r + Vector3(0, y, 0), size, Basis(d, Vector3.UP, d.cross(Vector3.UP)) * Basis(Vector3.BACK, -tilt), minf(0.0008, size.z * 0.3))


## Stößel: Schlagplatte mit gedrehten Ringen, Streben, Schaft mit Bund
static func ram(k: MeshKit, r: float, shaft: float, to: float) -> void:
	var was := _side(k)
	const FACE := -ToolModels.FACE
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3(0, FACE, 0), [Vector2(0, 0.0016), Vector2(r * 0.24, 0.0016), Vector2(r * 0.27, 0.0004), Vector2(r * 0.52, 0.0004), Vector2(r * 0.55, 0.0016), Vector2(r * 0.60, 0.0016), Vector2(r * 0.63, 0.0), Vector2(r * 0.88, 0.0), Vector2(r, 0.0044), Vector2(r, 0.0110), Vector2(r * 0.96, 0.0126), Vector2(r * 0.90, 0.0130)], 56)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3(0, FACE, 0), [Vector2(r * 0.94, 0.0124), Vector2(r * 0.94, 0.0165), Vector2(r * 0.88, 0.0180), Vector2(r * 0.55, 0.0200), Vector2(shaft * 1.55, 0.0240), Vector2(shaft * 1.35, 0.0300)], 56)
	for i in 6:
		var d := _dir(i, 6)
		ToolParts.loft(k, [[d * r * 0.84 + Vector3(0, FACE + 0.0180, 0), Vector3.UP * 0.0010, d.cross(Vector3.UP) * 0.0020], [d * r * 0.60 + Vector3(0, FACE + 0.0205, 0), Vector3.UP * 0.0044, d.cross(Vector3.UP) * 0.0020], [d * shaft * 1.1 + Vector3(0, FACE + 0.0260, 0), Vector3.UP * 0.0090, d.cross(Vector3.UP) * 0.0020]], 5.0, 12)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(shaft * 1.35, FACE + 0.0290), Vector2(shaft * 1.35, FACE + 0.0330), Vector2(shaft, FACE + 0.0350), Vector2(shaft, FACE + 0.0420), Vector2(shaft * 0.88, FACE + 0.0426), Vector2(shaft * 0.88, FACE + 0.0446), Vector2(shaft, FACE + 0.0452), Vector2(shaft, to), Vector2(0, to)], 36)
	k.xf = was


static func _bellows(k: MeshKit, from: float, to: float, r: float, hole: float, n: int) -> void:
	k.tone = Craft.tone(Craft.RUBBER, 7)
	var pr: Array = [Vector2(hole, from + 0.0030), Vector2(hole, from), Vector2(r * 0.74, from), Vector2(r * 0.80, from + 0.0012)]
	var step := (to - from - 0.0040) / n
	for i in n:
		var y := from + 0.0030 + i * step
		var big := lerpf(r * 0.86, r, (i + 1.0) / n)
		pr.append_array([Vector2(big * 0.96, y + step * 0.20), Vector2(big, y + step * 0.38), Vector2(big * 0.96, y + step * 0.56), Vector2(big * 0.80, y + step * 0.86), Vector2(big * 0.80, y + step)])
	k.lathe(Vector3.ZERO, pr, 44)


static func electric(k: MeshKit) -> void:
	var was := _side(k)
	ToolDrill.housing(k, 0.0250, 0.1720, 1.2, 4, 4)
	ToolDrill.stock(k, Vector3(0, -0.0330, 0.0060))
	_bellows(k, -0.0460, -0.0020, 0.0232, 0.0106, 5)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0200, -0.0050), Vector2(0.0245, -0.0048), Vector2(0.0255, -0.0030), Vector2(0.0275, 0.0020), Vector2(0.0315, 0.0090), Vector2(0.0340, 0.0130), Vector2(0.0340, 0.0200)], 56)
	for i in 12:
		_rib(k, _dir(i, 12), 0.0312, 0.0060, Vector3(0.0070, 0.0150, 0.0026), 0.42)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0320, 0.0185), Vector2(0.0352, 0.0188), Vector2(0.0364, 0.0200), Vector2(0.0364, 0.0212), Vector2(0.0350, 0.0218), Vector2(0.0350, 0.0230), Vector2(0.0364, 0.0236), Vector2(0.0364, 0.0252), Vector2(0.0352, 0.0262), Vector2(0.0320, 0.0264)], 56)
	for s: float in [-1.0, 1.0]:                     # Wahlschalter mit Zeiger und Strichen
		var at := Vector3(s * 0.0380, 0.0960, 0.0)
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, at, Vector3(s, 0, 0), [Vector2(0.0118, -0.002), Vector2(0.0118, 0.0012), Vector2(0.0108, 0.0020), Vector2(0.0088, 0.0020), Vector2(0.0086, 0.0058), Vector2(0.0078, 0.0066), Vector2(0, 0.0066)], 32)
		k.box(at + Vector3(s * 0.0072, 0, 0), Vector3(0.0050, 0.0150, 0.0036), Basis(Vector3.RIGHT, 0.7), 0.0012)
		k.tone = Craft.tone(Craft.LACQUER, 17)
		k.box(at + Vector3(s * 0.0098, 0, 0) + Basis(Vector3.RIGHT, 0.7) * Vector3(0, 0.0050, 0), Vector3(0.0008, 0.0036, 0.0014), Basis(Vector3.RIGHT, 0.7), 0.0002)
		k.tone = Craft.tone(Craft.BONE, 9)
		for i in 5:
			var b := Basis(Vector3.RIGHT, -1.2 + i * 0.6)
			k.box(at + Vector3(s * 0.0017, 0, 0) + b * Vector3(0, 0.0101, 0), Vector3(0.0008, 0.0018, 0.0006), b, 0.0001)
	k.xf = was


static func impulse(k: MeshKit) -> void:
	var was := _side(k)
	ToolDrill.housing(k, 0.0330, 0.1810, 1.2, 9, 4, 12)
	ToolDrill.stock(k, Vector3(0, -0.0360, 0.0070))
	# Topf, in dem die Führungsstangen laufen
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0260, 0.0120), Vector2(0.0260, 0.0064), Vector2(0.0380, 0.0060), Vector2(0.0410, 0.0076), Vector2(0.0420, 0.0100), Vector2(0.0420, 0.0145), Vector2(0.0400, 0.0155), Vector2(0.0400, 0.0185), Vector2(0.0420, 0.0195), Vector2(0.0420, 0.0270)], 64)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	k.lathe(Vector3.ZERO, [Vector2(0, 0.0118), Vector2(0.0262, 0.0118)], 32)
	k.tone = Craft.tone(Craft.GLOW, 12)
	k.lathe(Vector3.ZERO, [Vector2(0.0398, 0.0156), Vector2(0.0406, 0.0158), Vector2(0.0406, 0.0182), Vector2(0.0398, 0.0184)], 64)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0390, 0.0265), Vector2(0.0430, 0.0268), Vector2(0.0442, 0.0280), Vector2(0.0442, 0.0325), Vector2(0.0430, 0.0338), Vector2(0.0390, 0.0340)], 64)
	for i in 3:                                      # Buchsen der Stangen, dazwischen Kondensatoren
		var d := _dir(i, 3, -PI * 0.5)
		k.tone = Craft.tone(Craft.BRASS, 25)
		k.lathe(d * 0.0325, [Vector2(0.0034, 0.0010), Vector2(0.0056, 0.0012), Vector2(0.0060, 0.0022), Vector2(0.0060, 0.0064)], 20)
		var e := _dir(i, 3, -PI * 0.5 + PI / 3)
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.lathe(e * 0.0320, [Vector2(0, -0.0050), Vector2(0.0044, -0.0048), Vector2(0.0052, -0.0036), Vector2(0.0052, 0.0064)], 20)
		k.tone = Craft.tone(Craft.SHELL, 4)
		k.lathe(e * 0.0320, [Vector2(0.0053, -0.0012), Vector2(0.0056, -0.0010), Vector2(0.0056, 0.0040), Vector2(0.0053, 0.0042)], 20)
		ToolParts.screw(k, _dir(i, 3, -PI * 0.5 + PI / 6) * 0.0350 + Vector3(0, 0.0060, 0), Vector3.DOWN, 0.0024)
		ToolParts.screw(k, _dir(i, 3, -PI * 0.5 - PI / 6) * 0.0350 + Vector3(0, 0.0060, 0), Vector3.DOWN, 0.0024)
	k.xf = was


## Schlagkopf des Impulshammers: Platte mit Leuchtring auf drei Führungsstangen
static func anvil(k: MeshKit) -> void:
	var was := _side(k)
	const FACE := -ToolModels.FACE
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3(0, FACE, 0), [Vector2(0, 0.0014), Vector2(0.0100, 0.0014), Vector2(0.0112, 0.0002), Vector2(0.0220, 0.0002), Vector2(0.0232, 0.0014), Vector2(0.0250, 0.0014), Vector2(0.0262, 0.0), Vector2(0.0385, 0.0), Vector2(0.0425, 0.0036), Vector2(0.0425, 0.0060)], 64)
	k.tone = Craft.tone(Craft.GLOW, 12)
	k.lathe(Vector3(0, FACE, 0), [Vector2(0.0418, 0.0060), Vector2(0.0430, 0.0064), Vector2(0.0430, 0.0092), Vector2(0.0418, 0.0096)], 64)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3(0, FACE, 0), [Vector2(0.0425, 0.0096), Vector2(0.0425, 0.0140), Vector2(0.0405, 0.0160), Vector2(0.0300, 0.0164), Vector2(0.0290, 0.0150), Vector2(0.0200, 0.0150), Vector2(0.0190, 0.0170), Vector2(0.0150, 0.0230), Vector2(0.0120, 0.0240)], 64)
	for i in 12:
		if i % 4 != 0:
			_rib(k, _dir(i, 12, -PI * 0.5), 0.0245, FACE + 0.0165, Vector3(0.0130, 0.0040, 0.0022))
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0105, FACE + 0.0220), Vector2(0.0105, 0.0160), Vector2(0, 0.0160)], 32)
	for i in 3:
		var p := _dir(i, 3, -PI * 0.5) * 0.0325
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.lathe(p, [Vector2(0.0032, -0.0880), Vector2(0.0032, 0.0110), Vector2(0, 0.0110)], 18)
		k.tone = Craft.tone(Craft.DARK, 2)
		k.lathe(p, [Vector2(0.0062, -0.0890), Vector2(0.0062, -0.0830), Vector2(0.0052, -0.0810), Vector2(0.0032, -0.0806)], 6)
		k.lathe(p, [Vector2(0.0032, -0.0790), Vector2(0.0050, -0.0786), Vector2(0.0050, -0.0760), Vector2(0.0032, -0.0756)], 18)
	k.xf = was


## Kupferspulen zwischen den leuchtenden Ringen, drehen sich mit. Der Nullpunkt ist die Nabe
static func coils(k: MeshKit) -> void:
	for x: float in [-0.0235, -0.0055, 0.0125]:
		k.tone = Craft.tone(Craft.BRASS, 26)
		ToolParts.coil(k, Vector3(x, 0, 0), Vector3.RIGHT, 0.0185, 0.0036, 30, 1.45)


static func jack(k: MeshKit) -> void:
	var was := _side(k)
	var barrel := func(list: Array, soft: float) -> void:
		var rows := []
		for q: Array in list:
			rows.append([Vector3(0, q[0], 0), Vector3(q[1], 0, 0), Vector3(0, 0, q[2] if q.size() > 2 else q[1])])
		ToolParts.loft(k, rows, soft, 64)
	_bellows(k, -0.0160, 0.0400, 0.0350, 0.0146, 5)
	k.tone = Craft.tone(Craft.DARK, 2)               # Werkzeugaufnahme aus Guss
	k.lathe(Vector3.ZERO, [Vector2(0.0300, 0.0370), Vector2(0.0360, 0.0372), Vector2(0.0375, 0.0390), Vector2(0.0385, 0.0460), Vector2(0.0430, 0.0560), Vector2(0.0435, 0.0720)], 64)
	for i in 14:
		_rib(k, _dir(i, 14), 0.0415, 0.0560, Vector3(0.0070, 0.0240, 0.0032), 0.22)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0400, 0.0695), Vector2(0.0465, 0.0700), Vector2(0.0480, 0.0715), Vector2(0.0480, 0.0745), Vector2(0.0465, 0.0762), Vector2(0.0400, 0.0765)], 64)
	ToolParts.bolts(k, Vector3(0, 0.0698, 0), Vector3.DOWN, 0.0445, 8, 0.0026, 0.2)
	# Zylinder mit Kühlrippen
	k.tone = Craft.tone(Craft.SHELL, 4)
	var list := [[0.0760, 0.0440], [0.0760, 0.0490], [0.0775, 0.0510], [0.0800, 0.0520], [0.1040, 0.0520]]
	for i in 7:
		var y := 0.1060 + i * 0.0130
		list.append_array([[y, 0.0520], [y + 0.0006, 0.0514], [y + 0.0010, 0.0478], [y + 0.0044, 0.0478], [y + 0.0048, 0.0514], [y + 0.0054, 0.0520]])
	list.append_array([[0.2000, 0.0520], [0.2440, 0.0520], [0.2470, 0.0510], [0.2480, 0.0480]])
	barrel.call(list, 2.6)
	k.tone = Craft.tone(Craft.RUBBER, 7)             # Schutzleisten längs über die Rippen
	for i in 4:
		var a := deg_to_rad(45.0 + i * 90.0)
		var d := Vector3(cos(a), 0, sin(a))
		var rows := []
		for q: Array in [[0.0840, 0.0], [0.0842, 0.6], [0.0870, 0.95], [0.0920, 1.0], [0.2320, 1.0], [0.2370, 0.95], [0.2398, 0.6], [0.2400, 0.0]]:
			rows.append([d * 0.0560 + Vector3(0, q[0], 0), d * 0.0048 * q[1], d.cross(Vector3.UP) * 0.0090 * q[1]])
		ToolParts.loft(k, rows, 3.6, 20)
		for y: float in [0.0930, 0.1620, 0.2310]:
			ToolParts.screw(k, d * 0.0606 + Vector3(0, y, 0), d, 0.0030)
	for s: float in [-1.0, 1.0]:                     # Schild auf beiden Seiten
		k.tone = Craft.tone(Craft.SHELL, 4)
		k.box(Vector3(s * 0.0510, 0.1580, 0), Vector3(0.0060, 0.0900, 0.0400), Basis(), 0.0020)
		for y: float in [0.1170, 0.1990]:
			ToolParts.screw(k, Vector3(s * 0.0540, y, 0.0), Vector3(s, 0, 0), 0.0030)
		# Leitungen oben mit Verschraubungen und Schellen
		k.tone = Craft.tone(Craft.STEEL, 1)
		var x := s * 0.0190
		k.tube(PackedVector3Array([Vector3(x, 0.0640, -0.0390), Vector3(x, 0.0660, -0.0480), Vector3(x, 0.0710, -0.0555), Vector3(x, 0.0800, -0.0585), Vector3(x, 0.1600, -0.0585), Vector3(x, 0.2350, -0.0585), Vector3(x, 0.2440, -0.0560), Vector3(x, 0.2500, -0.0490), Vector3(x, 0.2540, -0.0400)]), 0.0042, 12)
		k.tone = Craft.tone(Craft.BRASS, 25)
		for y: float in [0.0860, 0.2300]:
			k.lathe(Vector3(x, y, -0.0585), [Vector2(0.0042, -0.0060), Vector2(0.0072, -0.0058), Vector2(0.0072, 0.0010), Vector2(0.0060, 0.0014), Vector2(0.0060, 0.0056), Vector2(0.0042, 0.0060)], 6)
		k.tone = Craft.tone(Craft.DARK, 2)
		for y: float in [0.1220, 0.1920]:
			k.box(Vector3(x, y, -0.0560), Vector3(0.0130, 0.0070, 0.0110), Basis(), 0.0014)
	k.tone = Craft.tone(Craft.STEEL, 1)              # Schild zwischen den Leitungen
	k.box(Vector3(0, 0.1580, -0.0525), Vector3(0.0180, 0.0560, 0.0030), Basis(), 0.0006)
	# Schaltgehäuse hinten
	k.tone = Craft.tone(Craft.SHELL, 7)
	barrel.call([[0.2440, 0.0450], [0.2440, 0.0500], [0.2455, 0.0525], [0.2500, 0.0535], [0.2540, 0.0535], [0.2550, 0.0520], [0.2570, 0.0520], [0.2580, 0.0530], [0.2800, 0.0525], [0.2920, 0.0490], [0.3000, 0.0420], [0.3035, 0.0330], [0.3040, 0.0]], 2.8)
	for i in 8:
		var d := _dir(i, 8, PI / 8)
		k.tone = Craft.tone(Craft.SHELL, 7)
		k.lathe(d * 0.0505, [Vector2(0.0062, 0.2420), Vector2(0.0062, 0.2590), Vector2(0.0050, 0.2606), Vector2(0, 0.2606)], 16)
		ToolParts.screw(k, d * 0.0505 + Vector3(0, 0.2606, 0), Vector3.UP, 0.0034)
	k.tone = Craft.tone(Craft.RUBBER, 23)            # Auspuff unten
	for i in 5:
		k.box(Vector3(0, 0.2660 + i * 0.0050, 0.0520), Vector3(0.0420, 0.0024, 0.0030), Basis(), 0.0008)
	# Bügel: zwei geschwungene Arme und Quergriff
	const ARM := [[0.0240, 0.2820, 0.0150, 0.0140], [0.0420, 0.2990, 0.0136, 0.0130], [0.0660, 0.3150, 0.0122, 0.0126], [0.0800, 0.3370, 0.0118, 0.0126], [0.0820, 0.3600, 0.0130, 0.0134], [0.0815, 0.3780, 0.0140, 0.0140], [0.0815, 0.3870, 0.0120, 0.0120]]
	for s: float in [-1.0, 1.0]:
		var mine := ARM.map(func(q: Array) -> Array: return [q[0] * s, q[1], q[2], q[3]])
		k.tone = Craft.tone(Craft.SHELL, 4)
		ToolParts.sweep(k, mine, 0.0, 0.0, 6.0, 36, 0.0, 3.2)
		k.tone = Craft.tone(Craft.RUBBER, 23)
		ToolParts.sweep(k, mine, 0.0, 0.3, 5.7, 36, 0.0004, 5.0, 0.0005)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		for i in 4:
			ToolParts.sweep(k, mine, 0.0, 2.15 + i * 0.32, 2.32 + i * 0.32, 3, 0.0013, 3.2)
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(s * 0.0930, 0.3750, 0), Vector3(s, 0, 0), [Vector2(0.0088, 0), Vector2(0.0088, 0.0030), Vector2(0.0078, 0.0042), Vector2(0, 0.0042)], 6)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
	var grip: Array = [Vector2(0.0150, -0.0720), Vector2(0.0190, -0.0716), Vector2(0.0196, -0.0700), Vector2(0.0190, -0.0684)]
	for i in 21:
		var y := -0.0672 + i * 0.0064
		grip.append_array([Vector2(0.0170, y), Vector2(0.0182, y + 0.0010), Vector2(0.0182, y + 0.0044), Vector2(0.0170, y + 0.0054)])
	grip.append_array([Vector2(0.0190, 0.0684), Vector2(0.0196, 0.0700), Vector2(0.0190, 0.0716), Vector2(0.0150, 0.0720)])
	ToolParts.turned(k, Vector3(0, 0.3750, 0), Vector3.RIGHT, grip, 32)
	k.tone = Craft.tone(Craft.SHELL, 17)             # Drücker vor dem Griff
	ToolParts.loft(k, [[Vector3(-0.0340, 0.3560, 0), Vector3.ZERO, Vector3.ZERO], [Vector3(-0.0338, 0.3560, 0), Vector3(0, 0.0036, 0), Vector3(0, 0, 0.0060)], [Vector3(-0.0280, 0.3545, 0), Vector3(0, 0.0052, 0), Vector3(0, 0, 0.0076)], [Vector3(0.0280, 0.3545, 0), Vector3(0, 0.0052, 0), Vector3(0, 0, 0.0076)], [Vector3(0.0338, 0.3560, 0), Vector3(0, 0.0036, 0), Vector3(0, 0, 0.0060)], [Vector3(0.0340, 0.3560, 0), Vector3.ZERO, Vector3.ZERO]], 3.0, 18)
	k.tone = Craft.tone(Craft.DARK, 2)
	for s: float in [-1.0, 1.0]:
		k.lathe(Vector3(s * 0.0200, 0, 0), [Vector2(0.0040, 0.3000), Vector2(0.0040, 0.3530)], 12)
	k.xf = was


static func impact(k: MeshKit) -> void:
	ToolDrill.housing(k, 0.1110, 0.1907, 1.17, 6, 6)
	ToolDrill.stock(k, Vector3(0, -0.0220, 0.0030))
	# Schlagwerkgehäuse aus Alu-Guss: Kegel mit Rippen und Ringnuten
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0118, 0.0580), Vector2(0.0118, 0.0550), Vector2(0.0140, 0.0546), Vector2(0.0162, 0.0556), Vector2(0.0170, 0.0580), Vector2(0.0170, 0.0616), Vector2(0.0162, 0.0624), Vector2(0.0162, 0.0636), Vector2(0.0190, 0.0650), Vector2(0.0230, 0.0705), Vector2(0.0275, 0.0785), Vector2(0.0305, 0.0850), Vector2(0.0318, 0.0900), Vector2(0.0318, 0.0940)], 64)
	for i in 18:
		if i % 6 != 3:
			_rib(k, _dir(i, 18), 0.0270, 0.0780, Vector3(0.0060, 0.0190, 0.0022), 0.52)
	for x: Array in [[0.0180, 0.0115], [-0.0180, 0.0115], [0.0, 0.0215]]:      # Fassungen der drei Lampen
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.lathe(Vector3(x[0], 0.0700, x[1]), [Vector2(0.0030, -0.0014), Vector2(0.0044, -0.0014), Vector2(0.0048, -0.0006), Vector2(0.0048, 0.0060)], 20)
	k.tone = Craft.tone(Craft.RUBBER, 7)             # Gummiring mit Kerben
	var g := []
	for q: Array in [[0.0900, 0.0310, 0.0], [0.0902, 0.0335, 0.3], [0.0915, 0.0350, 0.8], [0.0935, 0.0356, 1.0], [0.1010, 0.0366, 1.0], [0.1030, 0.0362, 0.8], [0.1044, 0.0350, 0.3], [0.1046, 0.0320, 0.0]]:
		var row := PackedVector3Array()
		for i in 120:
			var a := TAU * i / 120
			row.append(Vector3(cos(a), 0, sin(a)) * (q[1] - 0.0018 * q[2] * smoothstep(0.55, 0.85, cos(a * 12.0))) + Vector3(0, q[0], 0))
		g.append(row)
	ToolHammer.skin(k, g)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0300, 0.1046), Vector2(0.0352, 0.1050), Vector2(0.0362, 0.1062), Vector2(0.0362, 0.1100), Vector2(0.0352, 0.1114), Vector2(0.0300, 0.1118)], 64)


## Bitaufnahme mit Schiebehülse, dreht sich mit
static func collet(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	var pr: Array = [Vector2(0.0050, 0.0345), Vector2(0.0086, 0.0345), Vector2(0.0098, 0.0352), Vector2(0.0104, 0.0368)]
	for i in 4:
		pr.append_array([Vector2(0.0112, 0.0376 + i * 0.0026), Vector2(0.0116, 0.0382 + i * 0.0026), Vector2(0.0112, 0.0390 + i * 0.0026), Vector2(0.0106, 0.0396 + i * 0.0026)])
	pr.append(Vector2(0.0106, 0.0480))
	k.lathe(Vector3.ZERO, pr, 36)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0042, 0.0220), Vector2(0.0056, 0.0224), Vector2(0.0058, 0.0236), Vector2(0.0058, 0.0290), Vector2(0.0054, 0.0300), Vector2(0.0042, 0.0302)], 24)


static func magnet(k: MeshKit) -> void:
	ToolDrill.housing(k, 0.1380, 0.2207, 1.17, 9, 6, 14)
	ToolDrill.stock(k, Vector3(0, 0.0100, 0.0020))
	k.tone = Craft.tone(Craft.DARK, 2)               # Spulenkern
	k.lathe(Vector3.ZERO, [Vector2(0.0125, 0.0700), Vector2(0.0125, 0.0655), Vector2(0.0200, 0.0652), Vector2(0.0245, 0.0668), Vector2(0.0262, 0.0700), Vector2(0.0262, 0.0740), Vector2(0.0250, 0.0748), Vector2(0.0250, 0.0762), Vector2(0.0285, 0.0790), Vector2(0.0320, 0.0880), Vector2(0.0338, 0.0980), Vector2(0.0338, 0.1035), Vector2(0.0326, 0.1050), Vector2(0.0270, 0.1052), Vector2(0.0270, 0.1340)], 64)
	for i in 3:                                      # drei Wicklungen zwischen Scheiben, dahinter glüht es
		var y := 0.1090 + i * 0.0094
		k.tone = Craft.tone(Craft.BRASS, 26)
		ToolParts.coil(k, Vector3(0, y, 0), Vector3.UP, 0.0296, 0.0034, 44, 0.85)
		k.tone = Craft.tone(Craft.GLOW, 14)
		k.lathe(Vector3.ZERO, [Vector2(0.0300, y + 0.0026), Vector2(0.0334, y + 0.0027), Vector2(0.0334, y + 0.0036), Vector2(0.0300, y + 0.0037)], 56)
		k.tone = Craft.tone(Craft.DARK, 2)
		k.lathe(Vector3.ZERO, [Vector2(0.0270, y + 0.0036), Vector2(0.0342, y + 0.0037), Vector2(0.0350, y + 0.0043), Vector2(0.0350, y + 0.0055), Vector2(0.0342, y + 0.0061), Vector2(0.0270, y + 0.0062)], 56)
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0300, 0.1328), Vector2(0.0352, 0.1332), Vector2(0.0362, 0.1344), Vector2(0.0362, 0.1378), Vector2(0.0352, 0.1390), Vector2(0.0300, 0.1394)], 64)
	for i in 3:                                      # drei Magnetarme mit Kupferwicklung und leuchtender Spitze
		var d := _dir(i, 3, -PI * 0.5)
		var t := d.cross(Vector3.UP)
		k.tone = Craft.tone(Craft.DARK, 2)
		var rows := []
		for q: Array in [[0.0300, 0.1030, 0.0050, 0.0080], [0.0345, 0.0960, 0.0050, 0.0080], [0.0378, 0.0850, 0.0044, 0.0072], [0.0372, 0.0700, 0.0040, 0.0064], [0.0330, 0.0560, 0.0040, 0.0060], [0.0282, 0.0460, 0.0044, 0.0062], [0.0262, 0.0425, 0.0044, 0.0062]]:
			rows.append([d * q[0] + Vector3(0, q[1], 0), (d + Vector3.UP * (0.0850 - q[1]) * -12.0).normalized() * q[2], t * q[3]])
		ToolParts.loft(k, rows, 4.0, 20)
		ToolParts.screw(k, d * 0.0392 + Vector3(0, 0.0930, 0), (d + Vector3.UP * -0.2).normalized(), 0.0030)
		k.tone = Craft.tone(Craft.BRASS, 26)
		for j in 6:
			var y := 0.0790 - j * 0.0032
			var r: float = lerpf(0.0378, 0.0350, j / 5.0)
			var ring := PackedVector3Array()
			for h in 14:
				var a := TAU * h / 14
				ring.append(d * (r + cos(a) * 0.0060) + t * sin(a) * 0.0086 + Vector3(0, y - cos(a) * 0.0006, 0))
			k.tube(ring, 0.0016, 6, true)
		k.tone = Craft.tone(Craft.STEEL, 1)
		var tip := (Vector3.DOWN - d * 0.75).normalized()
		ToolParts.loft(k, [[d * 0.0275 + Vector3(0, 0.0445, 0), d.rotated(t, -0.6) * 0.0058, t * 0.0078], [d * 0.0238 + Vector3(0, 0.0385, 0), d.rotated(t, -0.6) * 0.0058, t * 0.0078]], 4.0, 20)
		k.tone = Craft.tone(Craft.GLOW, 14)
		ToolParts.loft(k, [[d * 0.0240 + Vector3(0, 0.0388, 0), d.rotated(t, -0.6) * 0.0050, t * 0.0070], [d * 0.0212 + Vector3(0, 0.0345, 0), d.rotated(t, -0.6) * 0.0044, t * 0.0062], [d * 0.0205 + Vector3(0, 0.0333, 0), d.rotated(t, -0.6) * 0.0030, t * 0.0046], [d * 0.0205 + tip * 0.0001 + Vector3(0, 0.0333, 0), Vector3.ZERO, Vector3.ZERO]], 4.0, 20)
