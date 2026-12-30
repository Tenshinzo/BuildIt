class_name ToolDrill
extends RefCounted
## Akkuschrauber: Getriebe, Drehmomentring, Motorgehäuse mit Gummiauflagen, Griff, Fuß und Akku. Aus Blender bleiben Schalter, Lampe und Bohrfutter.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Spitze im Ursprung, das Gehäuse läuft entlang y, oben ist -z, der Griff zeigt nach +z.

const FOOT := 0.1815             ## Mitte von Fuß und Akku in y

# Das Gehäuse teilen sich alle Werkzeuge mit Pistolengriff (tool_power.gd). from und to: vorn und hinten, tint: Farbe des Werkzeugs
static var _body_rows := []
static var _from := 0.1130
static var _to := 0.2150
static var _shell := 6
static var _tint := 6


static func add(k: MeshKit) -> void:
	housing(k, 0.1130, 0.2150, 1.0, 6, 6)
	_clutch(k)
	stock(k, Vector3.ZERO)


## Gehäuse samt Endkappe. size macht alles gleichmäßig größer, from und to gelten danach. window: Leuchtfenster statt Lüftung
static func housing(k: MeshKit, from: float, to: float, size: float, shell: int, tint: int, window := -1) -> void:
	_from = from / size
	_to = to / size
	_shell = shell
	_tint = tint
	_body_rows = []
	for q: Array in [[0.0, 0.0258, 0.0262], [0.0015, 0.0276, 0.0284], [0.0050, 0.0292, 0.0302], [0.0110, 0.0302, 0.0316], [0.0230, 0.0309, 0.0327], [0.0520, 0.0312, 0.0333]]:
		_body_rows.append([_from + q[0], q[1], q[2]])
	_body_rows.append([_to, 0.0312, 0.0333])
	var was := k.xf
	k.xf = was * Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO)
	_body(k, window)
	k.xf = k.xf * Transform3D(Basis(), Vector3(0, _to - 0.2150, 0))
	_vents(k, window < 0 and _to - _from > 0.09)
	k.xf = was


## Griff, Fuß und Akku, um off verschoben
static func stock(k: MeshKit, off: Vector3) -> void:
	var was := k.xf
	k.xf = was * Transform3D(Basis(), off)
	_grip(k)
	_battery(k)
	k.xf = was


## Punkt auf dem Gehäuse: 0 Grad zeigt zum Griff, 90 nach rechts, 180 nach oben
static func _on(deg: float, y: float, off := 0.0) -> Vector3:
	var q := ToolHammer._at(_body_rows, y)
	var a := deg_to_rad(deg)
	return Vector3((q[1] + off) * signf(sin(a)) * pow(absf(sin(a)), 0.8), y, (q[2] + off) * signf(cos(a)) * pow(absf(cos(a)), 0.8))


## Auflage auf dem Gehäuse zwischen zwei Winkeln und zwei Kurven lo(t), hi(t) mit t = -1..1. Der Rand taucht rund ins Gehäuse
static func patch(k: MeshKit, from: float, to: float, lo: Callable, hi: Callable, off: float, nu := 26, nv := 14) -> void:
	var us := [0.0, 0.012, 0.03, 0.06]
	for i in nu - 7:
		us.append(lerpf(0.06, 0.94, (i + 1.0) / (nu - 6)))
	us.append_array([0.94, 0.97, 0.988, 1.0])
	var vs := [0.0, 0.015, 0.04, 0.08]
	for i in nv - 7:
		vs.append(lerpf(0.08, 0.92, (i + 1.0) / (nv - 6)))
	vs.append_array([0.92, 0.96, 0.985, 1.0])
	var rim := func(i: int, n: int) -> float: return [-0.4, 0.55, 0.9, 1.0][mini(mini(i, n - i), 3)]
	var g := []
	for j in vs.size():
		var row := PackedVector3Array()
		for i in us.size():
			var t: float = us[i] * 2.0 - 1.0
			row.append(_on(lerpf(from, to, us[i]), lerpf(lo.call(t), hi.call(t), vs[j]), off * minf(rim.call(i, us.size() - 1), rim.call(j, vs.size() - 1))))
		g.append(row)
	var no := []
	for j in vs.size():
		var row := PackedVector3Array()
		for i in us.size():
			var n: Vector3 = (g[mini(j + 1, vs.size() - 1)][i] - g[maxi(j - 1, 0)][i]).cross(g[j][mini(i + 1, us.size() - 1)] - g[j][maxi(i - 1, 0)]).normalized()
			row.append(n * signf(n.dot(Vector3(g[j][i].x, 0, g[j][i].z))))
		no.append(row)
	for j in vs.size() - 1:
		for i in us.size() - 1:
			k.quads(g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i], no[j][i], no[j][i + 1], no[j + 1][i + 1], no[j + 1][i], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


static func _body(k: MeshKit, window: int) -> void:
	var long := _to - _from > 0.09
	k.tone = Craft.tone(Craft.SHELL, _shell)
	var ys := []
	for d: float in [0.0, 0.0006, 0.0015, 0.0030, 0.0050, 0.0080, 0.0110, 0.0170, 0.0230]:
		ys.append(_from + d)
	for i in 6:
		ys.append(lerpf(_from + 0.0230, _to, (i + 1) / 6.0))
	var g := []
	for y: float in ys:
		var row := PackedVector3Array()
		for i in 72:
			row.append(_on(i * 5.0 + 2.5, y))
		g.append(row)
	ToolHammer.skin(k, g)
	k.tone = Craft.tone(Craft.RUBBER, 23)            # Fuge zwischen den Halbschalen, oben und unten
	for a: float in [0.0, 180.0]:
		var rows := []
		for y: float in ys:
			rows.append([_on(a, y), Vector3(0.0004, 0, 0), Vector3(0, 0, 0.0003)])
		ToolParts.loft(k, rows, 4.0, 8)
	var wrap := _to - (0.0470 if long else 0.0230)
	for s: float in [-1.0, 1.0]:
		# Gummischutz hinten, läuft an der Seite spitz nach vorn aus
		k.tone = Craft.tone(Craft.RUBBER, 7)
		patch(k, s * 28.0, s * 152.0, func(t: float) -> float: return wrap + (0.0200 if long else 0.0100) * pow(absf(t), 1.6) , func(_t: float) -> float: return _to + 0.0010, 0.0016, 34, 18)
		# abgesetztes Feld für den Schriftzug, darüber Lüftungsschlitze
		k.tone = Craft.tone(Craft.SHELL, _tint)
		patch(k, s * 62.0, s * 118.0, func(t: float) -> float: return _from + (0.0120 if long else 0.0070) + 0.0020 * t * t, func(t: float) -> float: return wrap - 0.0055 + 0.0085 * pow(absf(t), 1.6) * (1.0 if long else 0.5), 0.0011, 24, 14)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		for i in 5 if long else 3:
			var y := _from + (0.0160 if long else 0.0110) + i * 0.0072
			patch(k, s * (128.0 + i * 1.5), s * 156.0, func(_t: float) -> float: return y, func(_t: float) -> float: return y + 0.0036, 0.0012, 14, 9)
		for q: Array in [[48.0, _from + 0.0170], [48.0, _to - 0.0550], [138.0, _to - 0.0460]] if long else [[48.0, _from + 0.0120], [48.0, _to - 0.0290]]:
			var n := Vector3(s * sin(deg_to_rad(q[0])), 0, cos(deg_to_rad(q[0])))
			var p := _on(s * q[0], q[1])
			k.tone = Craft.tone(Craft.SHELL, _shell)
			ToolParts.turned(k, p - n * 0.0030, n, [Vector2(0.0052, 0.0), Vector2(0.0049, 0.0036), Vector2(0.0042, 0.0042), Vector2(0, 0.0042)], 20)
			ToolParts.screw(k, p + n * 0.0012, n, 0.0026)
		if window >= 0:                              # Leuchtfenster mit Rahmen und zwei Stegen
			var lo := _to - (0.0380 if long else 0.0215)
			var hi := _to - (0.0080 if long else 0.0045)
			k.tone = Craft.tone(Craft.SHELL, 23)
			patch(k, s * 68.0, s * 112.0, func(_t: float) -> float: return lo, func(_t: float) -> float: return hi, 0.0034, 20, 14)
			k.tone = Craft.tone(Craft.GLOW, window)
			patch(k, s * 76.0, s * 104.0, func(_t: float) -> float: return lo + 0.0035, func(_t: float) -> float: return hi - 0.0035, 0.0041, 16, 12)
			k.tone = Craft.tone(Craft.SHELL, 23)
			for i in 2:
				var y := lerpf(lo, hi, (i + 1) / 3.0)
				patch(k, s * 74.0, s * 106.0, func(_t: float) -> float: return y - 0.0008, func(_t: float) -> float: return y + 0.0008, 0.0049, 14, 9)
	# Gangschalter oben: Mulde, Schieber mit Rillen, Schild
	var mid := _from + (0.0430 if long else 0.0360)
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(Vector3(0, mid, -0.0330), Vector3(0.0190, 0.0560, 0.0042), Basis(), 0.0016)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	k.box(Vector3(0, mid - 0.0155, -0.0349), Vector3(0.0125, 0.0200, 0.0010), Basis(), 0.0004)
	k.tone = Craft.tone(Craft.SHELL, 17 if _tint != 5 else 7)
	k.box(Vector3(0, mid - 0.0190, -0.0360), Vector3(0.0110, 0.0110, 0.0034), Basis(), 0.0010)
	for i in 4:
		k.box(Vector3(0, mid - 0.0226 + i * 0.0024, -0.0379), Vector3(0.0100, 0.0011, 0.0014), Basis(), 0.0004)


## Lüftungsgitter an beiden Seiten und eine verschraubte Endkappe
static func _vents(k: MeshKit, sides: bool) -> void:
	for s: float in [-1.0, 1.0] if sides else []:
		var mid := 90.0 * s
		k.tone = Craft.tone(Craft.RUBBER, 23)
		ToolParts.bow(k, 0.1925, 0.0325, mid - 25, mid + 25, 0.0145, 0.0022, 1.0, 9.0, 24)
		k.tone = Craft.tone(Craft.SHELL, 7)       # Rahmen
		for e: float in [-1.0, 1.0]:
			ToolParts.bow(k, 0.1925 + e * 0.0148, 0.0338, mid - 28, mid + 28, 0.0014, 0.0026, 1.0, 4.0, 10)
			ToolParts.bow(k, 0.1925, 0.0338, mid + e * 26.6 - 1.7, mid + e * 26.6 + 1.7, 0.0155, 0.0026, 1.0, 6.0, 12)
		k.tone = Craft.tone(Craft.SHELL, _tint)       # schräge Lamellen
		for i in 5:
			var y := 0.1925 + (i - 2) * 0.0052
			var rows := []
			for j in 9:
				var a := mid + lerpf(-25.0, 25.0, j / 8.0)
				var out := ToolParts._on(a, 1.0, 0.0)
				rows.append([ToolParts._on(a, 0.0344, y), (Vector3.UP * 0.8 + out * 0.6) * 0.0019, (out * 0.8 - Vector3.UP * 0.6) * 0.0006])
			ToolParts.loft(k, rows, 3.0, 8)
	# Endkappe mit Fuge, Rand und Gitter
	var cap := func(list: Array) -> void:
		var rows := []
		for q: Vector2 in list:
			rows.append([Vector3(0, q.y, 0), Vector3.RIGHT * 0.0318 * q.x, Vector3.BACK * 0.0338 * q.x])
		ToolParts.loft(k, rows, 2.5, 48)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	cap.call([Vector2(0.95, 0.2050), Vector2(0.95, 0.2200)])
	k.tone = Craft.tone(Craft.SHELL, 7)
	cap.call([Vector2(0.95, 0.2166), Vector2(1.035, 0.2166), Vector2(1.05, 0.2176), Vector2(1.05, 0.2200), Vector2(1.035, 0.2212), Vector2(1.00, 0.2216), Vector2(1.00, 0.2230), Vector2(1.015, 0.2236), Vector2(1.005, 0.2285), Vector2(0.955, 0.2345), Vector2(0.90, 0.2366), Vector2(0.86, 0.2370), Vector2(0.84, 0.2362), Vector2(0.82, 0.2362), Vector2(0.80, 0.2370), Vector2(0.62, 0.2376)])
	k.tone = Craft.tone(Craft.BRASS, 25)
	cap.call([Vector2(0.62, 0.2360), Vector2(0.62, 0.2386), Vector2(0.60, 0.2394), Vector2(0.56, 0.2394), Vector2(0.54, 0.2378), Vector2(0.54, 0.2310)])
	k.tone = Craft.tone(Craft.RUBBER, 23)
	cap.call([Vector2(0.56, 0.2312), Vector2(0.0, 0.2312)])
	k.tone = Craft.tone(Craft.STEEL, 1)              # Lüfterrad hinter dem Gitter
	ToolParts.turned(k, Vector3(0, 0.2312, 0), Vector3.UP, [Vector2(0.0050, 0), Vector2(0.0050, 0.0024), Vector2(0.0040, 0.0032), Vector2(0, 0.0032)], 20)
	for i in 9:
		var a := TAU * i / 9
		var d := Vector3(cos(a), 0, sin(a))
		k.box(Vector3(0, 0.2325, 0) + d * 0.0105, Vector3(0.0115, 0.0008, 0.0052), Basis(d, Vector3.UP, d.cross(Vector3.UP)) * Basis(Vector3.RIGHT, 0.55), 0.0002)
	k.tone = Craft.tone(Craft.SHELL, 7)
	for i in 3:                                      # Gitter aus Ringen und Speichen
		var r: float = [0.0062, 0.0105, 0.0148][i]
		var ring := PackedVector3Array()
		for j in 32:
			ring.append(Vector3(cos(TAU * j / 32) * r, 0.2378, sin(TAU * j / 32) * r * 1.06))
		k.tube(ring, 0.0009, 6, true)
	for i in 6:
		var d := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6))
		k.box(Vector3(0, 0.2376, 0) + d * 0.0115, Vector3(0.0130, 0.0022, 0.0018), Basis(d, Vector3.UP, d.cross(Vector3.UP)), 0.0004)
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		ToolParts.screw(k, Vector3(cos(deg_to_rad(a)) * 0.0246, 0.2371, sin(deg_to_rad(a)) * 0.0262), Vector3.UP, 0.0027)


static func _clutch(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.BRASS, 25)
	k.lathe(Vector3.ZERO, [Vector2(0.0250, 0.1090), Vector2(0.0272, 0.1096), Vector2(0.0278, 0.1108), Vector2(0.0278, 0.1128), Vector2(0.0272, 0.1138), Vector2(0.0250, 0.1140)], 56)
	k.tone = Craft.tone(Craft.RUBBER, 7)             # Einstellring mit Griffmulden
	var g := []
	for q: Array in [[0.0948, 0.0225, 0.0], [0.0950, 0.0250, 0.2], [0.0962, 0.0262, 0.8], [0.0980, 0.0266, 1.0], [0.1040, 0.0268, 1.0], [0.1052, 0.0266, 0.7], [0.1056, 0.0262, 0.0], [0.1062, 0.0260, 0.0], [0.1068, 0.0266, 0.0], [0.1092, 0.0266, 0.0], [0.1096, 0.0255, 0.0]]:
		var row := PackedVector3Array()
		for i in 112:
			var a := TAU * i / 112
			row.append(Vector3(cos(a), 0, sin(a)) * (q[1] + 0.0013 * q[2] * smoothstep(-0.35, 0.35, cos(a * 16.0))) + Vector3(0, q[0], 0))
		g.append(row)
	ToolHammer.skin(k, g)
	k.tone = Craft.tone(Craft.BONE, 9)               # Stufenstriche
	for i in 24:
		var a := TAU * i / 24
		var d := Vector3(cos(a), 0, sin(a))
		k.box(d * 0.0267 + Vector3(0, 0.1080, 0), Vector3(0.0004, 0.0018 if i % 4 else 0.0024, 0.0006 if i % 4 else 0.0011), Basis(d, Vector3.UP, d.cross(Vector3.UP)), 0.0001)
	k.tone = Craft.tone(Craft.LACQUER, 17)           # Zeiger auf dem Gehäuse
	k.box(Vector3(0, 0.1195, -0.0307), Vector3(0.0030, 0.0060, 0.0010), Basis(), 0.0003)


static func _grip(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
	var rows := []
	for q: Array in [[0.020, 0.1760, 0.0205, 0.0290], [0.034, 0.1770, 0.0190, 0.0262], [0.050, 0.1782, 0.0174, 0.0236], [0.070, 0.1797, 0.0166, 0.0220], [0.090, 0.1816, 0.0168, 0.0218], [0.110, 0.1836, 0.0168, 0.0218], [0.130, 0.1852, 0.0172, 0.0226], [0.146, 0.1850, 0.0190, 0.0260], [0.156, 0.1836, 0.0220, 0.0320], [0.162, 0.1825, 0.0260, 0.0390]]:
		rows.append([Vector3(0, q[1], q[0]), Vector3(q[2], 0, 0), Vector3(0, q[3], 0)])
	ToolParts.loft(k, rows, 2.8, 32)
	k.tone = Craft.tone(Craft.SHELL, _tint)              # Rücken in Gehäusefarbe, eingelassen
	rows = []
	for q: Array in [[0.030, 0.2034, 0.0], [0.031, 0.2036, 0.5], [0.036, 0.2022, 0.9], [0.050, 0.2008, 1.0], [0.090, 0.2025, 0.9], [0.130, 0.2070, 1.0], [0.144, 0.2095, 0.9], [0.149, 0.2115, 0.5], [0.150, 0.2120, 0.0]]:
		rows.append([Vector3(0, q[1] - 0.0004, q[0]), Vector3(0.0090 * q[2], 0, 0), Vector3(0, 0.0022 * q[2], 0)])
	ToolParts.loft(k, rows, 3.0, 18)
	k.tone = Craft.tone(Craft.SHELL, 9)              # Umschalter für die Drehrichtung
	for s: float in [-1.0, 1.0]:
		ToolParts.turned(k, Vector3(s * 0.0170, 0.1640, 0.0370), Vector3(s, 0, 0), [Vector2(0.0050, 0), Vector2(0.0050, 0.0048), Vector2(0.0043, 0.0056), Vector2(0.0, 0.0058)], 20)


static func _battery(k: MeshKit) -> void:
	var c := Vector3(0, FOOT, 0)
	var pack := func(list: Array, soft: float) -> void:
		var rows := []
		for q: Array in list:
			rows.append([c + Vector3(0, 0, q[0]), Vector3(0.0330 + q[1], 0, 0), Vector3(0, 0.0500 + q[1], 0)])
		rows.append([rows[-1][0], Vector3.ZERO, Vector3.ZERO])
		ToolParts.loft(k, rows, soft, 56)
	k.tone = Craft.tone(Craft.SHELL, _tint)              # Fuß
	var rows := []
	for q: Array in [[0.1540, 0.0190, 0.0290], [0.1575, 0.0240, 0.0370], [0.1610, 0.0295, 0.0450], [0.1650, 0.0322, 0.0488], [0.1680, 0.0330, 0.0500], [0.1758, 0.0330, 0.0500], [0.1770, 0.0318, 0.0488], [0.1770, 0.0290, 0.0460]]:
		rows.append([c + Vector3(0, 0, q[0]), Vector3(q[1], 0, 0), Vector3(0, q[2], 0)])
	ToolParts.loft(k, rows, 5.0, 56)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	pack.call([[0.1765, -0.0020], [0.1795, -0.0020]], 6.0)
	k.tone = Craft.tone(Craft.SHELL, 7)              # Akku mit Rillen
	pack.call([[0.1782, -0.0040], [0.1782, -0.0012], [0.1792, 0.0], [0.2084, 0.0], [0.2090, -0.0012], [0.2100, -0.0012], [0.2106, 0.0], [0.2128, 0.0], [0.2134, -0.0012], [0.2144, -0.0012], [0.2150, 0.0], [0.2172, 0.0], [0.2178, -0.0012], [0.2188, -0.0012], [0.2194, 0.0], [0.2235, 0.0], [0.2262, -0.0010], [0.2278, -0.0030], [0.2282, -0.0060]], 6.0)
	k.tone = Craft.tone(Craft.RUBBER, _tint)
	pack.call([[0.2114, -0.0006], [0.2115, 0.0007], [0.2119, 0.0008], [0.2123, 0.0007], [0.2124, -0.0006]], 6.0)
	for sx: float in [-1.0, 1.0]:                    # Eckpuffer
		for sy: float in [-1.0, 1.0]:
			k.tone = Craft.tone(Craft.RUBBER, 7)
			ToolParts.loft(k, [[c + Vector3(sx * 0.0275, sy * 0.0440, 0.2040), Vector3(0.0040, 0, 0), Vector3(0, 0.0045, 0)], [c + Vector3(sx * 0.0280, sy * 0.0448, 0.2060), Vector3(0.0062, 0, 0), Vector3(0, 0.0064, 0)], [c + Vector3(sx * 0.0280, sy * 0.0448, 0.2255), Vector3(0.0062, 0, 0), Vector3(0, 0.0064, 0)], [c + Vector3(sx * 0.0270, sy * 0.0436, 0.2292), Vector3(0.0048, 0, 0), Vector3(0, 0.0050, 0)], [c + Vector3(sx * 0.0270, sy * 0.0436, 0.2292), Vector3.ZERO, Vector3.ZERO]], 3.0, 18)
			ToolParts.screw(k, c + Vector3(sx * 0.0332, sy * 0.0370, 0.1715), Vector3(sx, 0, 0), 0.0025)
		# Entriegelung mit Rillen
		k.tone = Craft.tone(Craft.SHELL, _tint)
		k.box(Vector3(sx * 0.0332, 0.1520, 0.1880), Vector3(0.0036, 0.0230, 0.0120), Basis(), 0.0013)
		k.tone = Craft.tone(Craft.RUBBER, 23)
		for i in 5:
			k.box(Vector3(sx * 0.0350, 0.1440 + i * 0.0040, 0.1880), Vector3(0.0008, 0.0013, 0.0086), Basis(), 0.0003)
	# Rückseite: Kontaktdeckel mit Kühlschlitzen
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(Vector3(0, FOOT + 0.0500, 0.1945), Vector3(0.0380, 0.0028, 0.0200), Basis(), 0.0010)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	for i in 6:
		k.box(Vector3((i - 2.5) * 0.0054, FOOT + 0.0512, 0.1945), Vector3(0.0026, 0.0010, 0.0140), Basis(), 0.0004)
	k.box(Vector3(0, FOOT - 0.0500, 0.1865), Vector3(0.0360, 0.0014, 0.0085), Basis(), 0.0005)      # Rahmen um die Ladeanzeige
	k.tone = Craft.tone(Craft.GLOW, 10)
	for i in 4:
		k.box(Vector3((i - 1.5) * 0.0076, FOOT - 0.0508, 0.1865), Vector3(0.0048, 0.0010, 0.0028), Basis(), 0.0003)
	# Gürtelclip aus Federstahl, links
	k.tone = Craft.tone(Craft.STEEL, 22)
	var clip := []
	for q: Array in [[0.0336, 0.1440, 0.0], [0.0342, 0.1440, 0.9], [0.0345, 0.1530, 1.0], [0.0368, 0.1580, 1.0], [0.0405, 0.1620, 1.0], [0.0418, 0.1680, 1.0], [0.0416, 0.1880, 0.95], [0.0392, 0.2020, 0.85], [0.0384, 0.2080, 0.80], [0.0396, 0.2130, 0.75], [0.0420, 0.2165, 0.65], [0.0424, 0.2170, 0.0]]:
		clip.append([Vector3(-q[0], q[1], 0.1700), Vector3(0, 0, 0.0056 * q[2]), Vector3(0.0009 if q[2] > 0.0 else 0.0, 0.0003, 0)])
	ToolParts.loft(k, clip, 6.0, 16)
	ToolParts.screw(k, Vector3(-0.0354, 0.1486, 0.1700), Vector3.LEFT, 0.0030)
	# Halter mit zwei Ersatzbits, rechts
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(Vector3(0.0350, 0.1840, 0.1705), Vector3(0.0066, 0.0160, 0.0100), Basis(), 0.0012)
	for z: float in [0.1678, 0.1732]:
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(0.0362, 0.1700, z), Vector3.UP, [Vector2(0, 0), Vector2(0.0008, 0.0002), Vector2(0.0016, 0.0050), Vector2(0.0018, 0.0070), Vector2(0.0024, 0.0085), Vector2(0.0024, 0.0270), Vector2(0.0020, 0.0276), Vector2(0, 0.0276)], 6)


## Bohrfutter: Ringe, Fuge und drei Spannbacken um das Bit. Dreht sich mit.
static func chuck(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0215, 0.0640), Vector2(0.0228, 0.0645), Vector2(0.0231, 0.0655), Vector2(0.0228, 0.0665), Vector2(0.0215, 0.0670)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.0215, 0.0900), Vector2(0.0232, 0.0905), Vector2(0.0236, 0.0920), Vector2(0.0232, 0.0938), Vector2(0.0205, 0.0942)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.0070, 0.0400), Vector2(0.0092, 0.0400), Vector2(0.0102, 0.0408), Vector2(0.0108, 0.0450)], 36)
	for i in 3:
		var a := TAU * i / 3 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		ToolParts.loft(k, [[Vector3(0, 0.0330, 0) + d * 0.0046, d * 0.0008, d.cross(Vector3.UP) * 0.0018], [Vector3(0, 0.0345, 0) + d * 0.0052, d * 0.0018, d.cross(Vector3.UP) * 0.0024], [Vector3(0, 0.0440, 0) + d * 0.0062, d * 0.0028, d.cross(Vector3.UP) * 0.0026]], 5.0, 12)
	k.tone = Craft.tone(Craft.BRASS, 25)             # Bithalter
	k.lathe(Vector3.ZERO, [Vector2(0.0042, 0.0220), Vector2(0.0056, 0.0224), Vector2(0.0058, 0.0236), Vector2(0.0058, 0.0290), Vector2(0.0054, 0.0300), Vector2(0.0042, 0.0302)], 24)
