class_name ToolHammer
extends RefCounted
## Zimmermannshammer, ganz aus Geometrie: geschmiedeter Kopf mit Wangenfeldern, Nagelrille, gespaltener Klaue und Stahllaschen am Stiel.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Schlagfläche bei x = -ToolModels.FACE, Stiel entlang y, Klaue nach +x.

const TOP := 0.0232              ## Oberkante am Auge
const NAIL := Vector2(-0.074, -0.043)      ## Rille für den ersten Nagel, von - bis
const POCKET := Rect2(-0.0305, -0.0145, 0.061, 0.0262)      ## vertieftes Feld auf den Wangen, x und y

## Kopf entlang x: [x, Mitte y, halbe Breite z, halbe Höhe, Rundung der Ecken 0..1, Ecken als Fase 0..1]
const HEAD := [
	[-0.0925, 0.0, 0.0235, 0.0235, 0.97, 0.0], [-0.0905, 0.0, 0.0250, 0.0250, 0.97, 0.0], [-0.0850, 0.0, 0.0250, 0.0250, 0.97, 0.0], [-0.0835, 0.0, 0.0240, 0.0240, 0.97, 0.0],
	[-0.0790, 0.0, 0.0205, 0.0205, 0.90, 0.3], [-0.0750, 0.0, 0.0180, 0.0182, 0.75, 1.0], [-0.0700, 0.0, 0.0166, 0.0172, 0.62, 1.0], [-0.0560, 0.0, 0.0160, 0.0172, 0.60, 1.0],
	[-0.0500, 0.0, 0.0166, 0.0178, 0.58, 1.0], [-0.0440, -0.0004, 0.0184, 0.0200, 0.42, 1.0], [-0.0390, -0.0010, 0.0198, 0.0228, 0.24, 1.0], [-0.0360, -0.0012, 0.0202, 0.0238, 0.17, 1.0],
	[0.0350, -0.0012, 0.0202, 0.0238, 0.17, 1.0], [0.0385, -0.0004, 0.0198, 0.0222, 0.22, 1.0], [0.0425, 0.0030, 0.0186, 0.0172, 0.32, 1.0], [0.0465, 0.0070, 0.0176, 0.0118, 0.45, 0.8], [0.0500, 0.0092, 0.0168, 0.0082, 0.60, 0.5], [0.0520, 0.0100, 0.0160, 0.0062, 0.70, 0.3],
]

## Stiel entlang y: [y, halbe Dicke x, halbe Dicke z]
const HANDLE := [
	[-0.0300, 0.0170, 0.0150], [-0.0500, 0.0166, 0.0146], [-0.0800, 0.0156, 0.0138], [-0.1050, 0.0154, 0.0138], [-0.1180, 0.0158, 0.0144],
	[-0.1192, 0.0149, 0.0135], [-0.1204, 0.0159, 0.0145], [-0.1230, 0.0161, 0.0147], [-0.1242, 0.0152, 0.0138], [-0.1254, 0.0162, 0.0149], [-0.1280, 0.0165, 0.0152], [-0.1292, 0.0156, 0.0143], [-0.1304, 0.0167, 0.0155],
	[-0.1500, 0.0186, 0.0178], [-0.1750, 0.0199, 0.0192], [-0.2000, 0.0201, 0.0195], [-0.2250, 0.0194, 0.0187], [-0.2450, 0.0190, 0.0183], [-0.2600, 0.0200, 0.0193], [-0.2700, 0.0221, 0.0212], [-0.2760, 0.0224, 0.0215], [-0.2800, 0.0212, 0.0203], [-0.2822, 0.0180, 0.0172], [-0.2830, 0.0, 0.0],
]


## Fäustel: zwei Bahnen, sonst wie beim Hammer
const SLEDGE := [
	[-0.0870, 0.0, 0.0320, 0.0320, 0.97, 0.0], [-0.0850, 0.0, 0.0340, 0.0340, 0.97, 0.0], [-0.0760, 0.0, 0.0340, 0.0340, 0.97, 0.0], [-0.0740, 0.0, 0.0328, 0.0328, 0.97, 0.0],
	[-0.0680, 0.0, 0.0285, 0.0285, 0.90, 0.3], [-0.0630, 0.0, 0.0262, 0.0264, 0.70, 1.0], [-0.0520, 0.0, 0.0258, 0.0262, 0.60, 1.0], [-0.0460, 0.0, 0.0276, 0.0284, 0.45, 1.0], [-0.0410, 0.0, 0.0292, 0.0306, 0.30, 1.0], [-0.0380, 0.0, 0.0296, 0.0312, 0.26, 1.0],
	[0.0380, 0.0, 0.0296, 0.0312, 0.26, 1.0], [0.0410, 0.0, 0.0292, 0.0306, 0.30, 1.0], [0.0460, 0.0, 0.0276, 0.0284, 0.45, 1.0], [0.0520, 0.0, 0.0258, 0.0262, 0.60, 1.0], [0.0600, 0.0, 0.0262, 0.0264, 0.70, 1.0], [0.0650, 0.0, 0.0285, 0.0285, 0.90, 0.3],
	[0.0700, 0.0, 0.0328, 0.0328, 0.97, 0.0], [0.0720, 0.0, 0.0340, 0.0340, 0.97, 0.0], [0.0790, 0.0, 0.0340, 0.0340, 0.97, 0.0], [0.0810, 0.0, 0.0320, 0.0320, 0.97, 0.0],
]


static func mallet(k: MeshKit) -> void:
	_head(k, SLEDGE, Rect2(-0.0300, -0.0150, 0.060, 0.0300), false, [-0.0600, -0.0570, 0.0570, 0.0600])
	for s: float in [-1.0, 1.0]:
		var was := k.xf
		k.xf = was * Transform3D(Basis(Vector3(0, 0, -s), Vector3(s, 0, 0), Vector3(0, -1, 0)), Vector3(-0.0055 if s > 0 else 0.0, 0, 0))
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.lathe(Vector3.ZERO, [Vector2(0.0318, 0.0850), Vector2(0.0338, 0.0862), Vector2(0.0350, 0.0880), Vector2(0.0350, 0.0950), Vector2(0.0343, 0.0966), Vector2(0.0300, 0.1014), Vector2(0.0285, 0.1024), Vector2(0.0200, 0.1034), Vector2(0.0100, 0.1039), Vector2(0, 0.1040)], 56)
		k.xf = was
	_eye(k, 0.0312)
	var long := []
	for q: Array in HANDLE:
		long.append([q[0] - (0.043 if q[0] < -0.21 else 0.0), q[1], q[2]])
	_handle(k, long, -0.0430)
	_straps(k)


static func add(k: MeshKit) -> void:
	_head(k, HEAD, POCKET, true, [-0.0660, -0.0625, -0.0590])
	_face(k)
	_claw(k)
	_eye(k, TOP)
	_handle(k, HANDLE, 0.0)
	_straps(k)


## Werte einer Tabelle an der Stelle at, weich zwischen den Stützstellen
static func _at(table: Array, at: float) -> Array:
	var way := signf(table[-1][0] - table[0][0])
	for i in table.size() - 1:
		if (at - table[i + 1][0]) * way <= 0.0:
			var t := clampf((at - table[i][0]) / (table[i + 1][0] - table[i][0]), 0.0, 1.0)
			var out := []
			for j in table[i].size():
				out.append(lerpf(table[i][j], table[i + 1][j], t))
			return out
	return table[-1]


## Fläche aus lauter Ringen gleicher Länge, die Normalen kommen aus den Nachbarn
static func skin(k: MeshKit, g: Array, uv := Callable(), paint := Callable()) -> void:
	var n: int = g[0].size()
	var last := g.size() - 1
	var no := []
	var lean := 0.0
	for j in g.size():
		var mid := Vector3.ZERO
		for p: Vector3 in g[j]:
			mid += p / n
		var row := PackedVector3Array()
		for i in n:
			var q: Vector3 = (g[mini(j + 1, last)][i] - g[maxi(j - 1, 0)][i]).cross(g[j][(i + 1) % n] - g[j][(i - 1 + n) % n]).normalized()
			lean += q.dot(g[j][i] - mid)
			row.append(q)
		no.append(row)
	for j in g.size():
		for i in n:
			no[j][i] *= signf(lean)
	for j in last:
		if paint.is_valid():
			k.tone = paint.call(j)
		for i in n:
			var h := (i + 1) % n
			var u := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			if uv.is_valid():
				u = [uv.call(i, j), uv.call(i + 1, j), uv.call(i + 1, j + 1), uv.call(i, j + 1)]
			k.quads(g[j][i], g[j][h], g[j + 1][h], g[j + 1][i], no[j][i], no[j][h], no[j + 1][h], no[j + 1][i], u[0], u[1], u[2], u[3])


## Steigt von 0 auf 1 über eine kurze Schräge
static func _in(v: float, a: float, b: float, soft: float) -> float:
	return smoothstep(a, a + soft, v) * smoothstep(b, b - soft, v)


static func _head(k: MeshKit, table: Array, field: Rect2, nail: bool, lines: Array) -> void:
	const FLAT := 16              # Punkte je Seite
	const ROUND := 5              # und je Ecke
	var dents := FastNoiseLite.new()
	dents.seed = 5
	dents.frequency = 75.0
	dents.noise_type = FastNoiseLite.TYPE_CELLULAR
	dents.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var xs := PackedFloat32Array()
	for x: Array in table:
		xs.append(x[0])
	for i in 100:
		xs.append(lerpf(table[0][0], table[-1][0], (i + 0.5) / 100.0))
	xs.sort()
	var g := []
	for x in xs:
		var q := _at(table, x)
		var w: float = q[2]
		var h: float = q[3]
		var r: float = minf(w, h) * q[4]
		var row := PackedVector3Array()
		for side in 4:            # rechts (+z), oben, links, unten, jeweils Kante und dann Ecke
			var along: float = h if side % 2 == 0 else w
			var off: float = w if side % 2 == 0 else h
			for i in FLAT + ROUND:
				var p: Vector2    # x: nach außen, y: die Kante entlang
				if i <= FLAT:
					p = Vector2(off, lerpf(-along + r, along - r, float(i) / FLAT))
				else:
					var a := PI * 0.5 * (i - FLAT) / ROUND
					var arc := Vector2(off - r, along - r) + Vector2(cos(a), sin(a)) * r
					p = arc.lerp(Vector2(off, along - r).lerp(Vector2(off - r, along), float(i - FLAT) / ROUND), q[5])
				var away := Vector2(1, 0) if i <= FLAT else Vector2.from_angle(PI * 0.5 * (i - FLAT) / ROUND)
				var out := [Vector2(p.x, p.y), Vector2(-p.y, p.x), Vector2(-p.x, -p.y), Vector2(p.y, -p.x)][side] as Vector2      # z, y
				var dir := [away, Vector2(-away.y, away.x), -away, Vector2(away.y, -away.x)][side] as Vector2
				var v := Vector3(x, q[1] + out.y, out.x)
				var push := -maxf(0.0, 0.42 - absf(dents.get_noise_3dv(v) + 0.45)) * 0.0011 * smoothstep(-0.079, -0.070, x)      # Hammerschläge vom Schmieden
				if side % 2 == 0:                 # Feld auf den Wangen mit einer feinen Leiste rundherum
					var inside := _in(x, field.position.x, field.end.x, 0.0014) * _in(v.y, field.position.y, field.end.y, 0.0014)
					push = push * (1.0 - inside) - inside * 0.0016
					push += 0.0005 * _in(x, field.position.x - 0.0030, field.end.x + 0.0030, 0.0012) * _in(v.y, field.position.y - 0.0030, field.end.y + 0.0030, 0.0012) * (1.0 - inside)
				if side == 1 and nail:            # Nagelrille, hinten quer für den Nagelkopf
					push -= 0.0030 * _in(x, NAIL.x, NAIL.y, 0.0012) * sqrt(maxf(0.0, 1.0 - pow(v.z / 0.0027, 2)))
					push -= 0.0036 * _in(x, NAIL.y - 0.0032, NAIL.y + 0.0006, 0.0009) * smoothstep(0.0075, 0.0062, absf(v.z))
				for y: float in lines:                  # drei Zierrillen am Hals, unter der Nagelrille durch
					push -= 0.0008 * smoothstep(0.0011, 0.0003, absf(x - y)) * (0.0 if side == 1 and nail else 1.0)
				row.append(v + Vector3(0, dir.y, dir.x) * push)
		g.append(row)
	k.tone = Craft.tone(Craft.DARK, 2)
	skin(k, g)


## Schlagfläche: blank, mit Fase und Waffelmuster
static func _face(k: MeshKit) -> void:
	const X := -ToolModels.FACE
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3.ZERO)      # y des Drehteils zeigt zur Schlagfläche
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0232, 0.0905), Vector2(0.0228, 0.0932), Vector2(0.0232, 0.0944)], 48)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0222, 0.0940), Vector2(0.0246, 0.0940), Vector2(0.0252, 0.0946), Vector2(0.0252, 0.1000), Vector2(0.0247, 0.1010), Vector2(0.0218, 0.1034), Vector2(0.0208, 0.1036), Vector2(0.0203, 0.1031), Vector2(0, 0.1031)], 48)
	k.xf = was
	const PITCH := 0.0031
	for i in range(-7, 8):
		for j in range(-7, 8):
			var c := Vector2(i, j) * PITCH
			if c.length() > 0.0185:
				continue
			var tip := Vector3(X, c.y, c.x)
			for e in 4:
				var a := c + Vector2(1, 1).rotated(PI * 0.5 * e) * PITCH * 0.46
				var b := c + Vector2(1, 1).rotated(PI * 0.5 * (e + 1)) * PITCH * 0.46
				var m := (a + b) * 0.5 - c
				var n := Vector3(-1.0, m.normalized().y * 0.7, m.normalized().x * 0.7).normalized()
				k.tri(Vector3(X + 0.0009, a.y, a.x), Vector3(X + 0.0009, b.y, b.x), tip, n, n, n)


## Klaue: zwei geschwungene Zinken, dazwischen der Spalt zum Nägelziehen, die Spitzen blank geschliffen
static func _claw(k: MeshKit) -> void:
	var path := func(t: float) -> Vector3: return Vector3(lerpf(0.0430, 0.1120, t) - 0.004 * t * t, 0.0088 + 0.0135 * t - 0.0440 * t * t, 0.0)
	var part := func(from: float, to: float, s: float, steps: int) -> Array:
		var rows := []
		for i in steps + 1:
			var t := lerpf(from, to, float(i) / maxi(steps, 1))
			var p: Vector3 = path.call(t)
			var d: Vector3 = (path.call(t + 0.01) - path.call(t - 0.01)).normalized()
			var up := Vector3(-d.y, d.x, 0)
			var gap := 0.0060 * pow(maxf(0.0, (t - 0.20) / 0.80), 0.85)
			var wide := lerpf(0.0166, 0.0196, smoothstep(0.0, 0.75, t)) - 0.0030 * smoothstep(0.88, 1.0, t)
			var thick := lerpf(0.0078, 0.0010, pow(t, 0.80))
			rows.append([p + Vector3(0, 0, s * (gap + wide) * 0.5) - up * thick * 0.2, Vector3(0, 0, (wide - gap) * 0.5), up * thick])
		return rows
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.DARK, 2)
		var root: Array = part.call(0.0, 0.80, s, 26)
		ToolParts.loft(k, root, 5.0, 20)
		k.tone = Craft.tone(Craft.STEEL, 1)
		var tip: Array = part.call(0.80, 1.0, s, 8)
		tip.append([tip[-1][0], tip[-1][1] * 0.0, tip[-1][2] * 0.0])
		ToolParts.loft(k, tip, 5.0, 20)
		# Innenkante des Spalts, angeschliffen, damit sie unter den Nagelkopf fasst
		var rows := []
		for i in 15:
			var t := lerpf(0.26, 0.97, i / 14.0)
			var q: Array = part.call(t, t, s, 0)[0]
			var up: Vector3 = q[2]
			rows.append([q[0] - Vector3(0, 0, s * (q[1] as Vector3).z * 1.0) + up * 0.42, Vector3(0, 0, 0.0011), up.normalized() * minf(0.0014, up.length() * 0.6)])
		ToolParts.loft(k, rows, 2.0, 8)
	# Steg zwischen den Zinken, dort ist noch nichts gespalten
	k.tone = Craft.tone(Craft.DARK, 2)
	var web := []
	for i in 9:
		var t := lerpf(0.0, 0.26, i / 8.0)
		var q: Array = part.call(t, t, 1.0, 0)[0]
		web.append([Vector3(q[0].x, q[0].y, 0), Vector3(0, 0, 0.0075), q[2] * (0.985 if i < 8 else 0.80)])
	ToolParts.loft(k, web, 5.0, 16)


## Auge: Kragen, darin das Stielende mit Holzkeil und Ringkeil
static func _eye(k: MeshKit, top: float) -> void:
	var was := k.xf
	var oval := Basis(Vector3(1.35, 0, 0), Vector3.UP, Vector3(0, 0, 1))
	k.xf = was * Transform3D(oval, Vector3(0, top - 0.0010, 0))
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0142, 0.0004), Vector2(0.0139, 0.0024), Vector2(0.0131, 0.0031), Vector2(0.0122, 0.0029), Vector2(0.0118, 0.0020), Vector2(0.0116, 0.0002)], 48)
	k.tone = Craft.tone(Craft.WOOD, 8)
	k.lathe(Vector3.ZERO, [Vector2(0.0117, 0.0004), Vector2(0.0113, 0.0036), Vector2(0.0104, 0.0043), Vector2(0.0060, 0.0047), Vector2(0, 0.0048)], 40)
	k.xf = was
	k.tone = Craft.tone(Craft.WOOD, 21)
	k.box(Vector3(0, top + 0.0032, 0), Vector3(0.0265, 0.0026, 0.0026), Basis(Vector3.UP, 0.16), 0.0005)
	k.tone = Craft.tone(Craft.STEEL, 1)
	for x: float in [-0.0072, 0.0072]:
		k.lathe(Vector3(x, top + 0.0024, 0), [Vector2(0.0046, 0), Vector2(0.0046, 0.0018), Vector2(0.0042, 0.0022), Vector2(0.0036, 0.0022), Vector2(0.0033, 0.0018), Vector2(0.0033, 0)], 20)
	# Kragen unter dem Kopf, dort steckt der Stiel im Eisen
	k.tone = Craft.tone(Craft.DARK, 2)
	var rows := []
	for q: Array in [[-0.0200, 1.24], [-0.0262, 1.22], [-0.0300, 1.12], [-0.0360, 1.09], [-0.0372, 1.13], [-0.0400, 1.13], [-0.0412, 1.09], [-0.0412, 0.96]]:
		rows.append([Vector3(0, q[0], 0), Vector3(0.0178 * q[1], 0, 0), Vector3(0, 0, 0.0158 * q[1])])
	ToolParts.loft(k, rows, 2.6, 40)


static func _handle(k: MeshKit, table: Array, low: float) -> void:
	const SIDES := 40
	var ys := []
	for i in table.size() - 1:
		var steps := maxi(1, int(absf(table[i + 1][0] - table[i][0]) / 0.006))
		for j in steps:
			ys.append(lerpf(table[i][0], table[i + 1][0], float(j) / steps))
	ys.append(table[-1][0])
	var g := []
	for y: float in ys:
		var q := _at(table, y)
		var row := PackedVector3Array()
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			row.append(Vector3(q[1] * signf(cos(a)) * pow(absf(cos(a)), 0.86), y, q[2] * signf(sin(a)) * pow(absf(sin(a)), 0.86)))
		g.append(row)
	skin(k, g, func(i: int, j: int) -> Vector2: return Vector2(i * 0.0026, ys[j]),
		func(j: int) -> Color: return Craft.tone(Craft.WOOD, 8, smoothstep(0.085, 0.045, absf(ys[j] + 0.2))))
	k.tone = Craft.tone(Craft.LACQUER, 4)
	var rows := []
	for q: Array in [[-0.2470, 0.0186], [-0.2470, 0.0199], [-0.2480, 0.0204], [-0.2550, 0.0208], [-0.2560, 0.0204], [-0.2560, 0.0190]]:
		rows.append([Vector3(0, q[0] + low, 0), Vector3(q[1], 0, 0), Vector3(0, 0, q[1] - 0.0007)])
	ToolParts.loft(k, rows, 2.3, 32)


## Stahllaschen, die vom Kopf auf beiden Seiten den Stiel hinunterlaufen, vernietet und von zwei Messingbändern gehalten
static func _straps(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.DARK, 2)
		var rows := []
		for q: Array in [[-0.0385, 0.70], [-0.0386, 0.76], [-0.0500, 0.76], [-0.0650, 0.70], [-0.0850, 0.62], [-0.0980, 0.62], [-0.1020, 0.72], [-0.1055, 0.76], [-0.1090, 0.70], [-0.1115, 0.52], [-0.1130, 0.28], [-0.1134, 0.0]]:
			var z: float = _at(HANDLE, q[0])[2]
			rows.append([Vector3(0, q[0], s * (z + 0.0004)), Vector3(0.0100 * q[1], 0, 0), Vector3(0, 0, 0.0014 if q[1] > 0.0 else 0.0)])
		ToolParts.loft(k, rows, 6.0, 20)
		for y: float in [-0.0560, -0.0780, -0.1055]:
			var was := k.xf
			k.xf = was * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK * s, Vector3.DOWN * s), Vector3(0, y, s * (_at(HANDLE, y)[2] + 0.0017)))
			k.tone = Craft.tone(Craft.STEEL, 1)
			k.lathe(Vector3.ZERO, [Vector2(0.0031, 0), Vector2(0.0030, 0.0008), Vector2(0.0022, 0.0015), Vector2(0.0010, 0.0018), Vector2(0, 0.0018)], 16)
			k.xf = was
	k.tone = Craft.tone(Craft.BRASS, 25)
	for y: float in [-0.0480, -0.0920]:
		var q := _at(HANDLE, y)
		var rows := []
		for p: Vector2 in [Vector2(-0.0045, 0.0), Vector2(-0.0045, 0.0022), Vector2(-0.0038, 0.0029), Vector2(-0.0024, 0.0029), Vector2(-0.0018, 0.0023), Vector2(0.0018, 0.0023), Vector2(0.0024, 0.0029), Vector2(0.0038, 0.0029), Vector2(0.0045, 0.0022), Vector2(0.0045, 0.0)]:
			rows.append([Vector3(0, y + p.x, 0), Vector3(q[1] + p.y * 0.8, 0, 0), Vector3(0, 0, q[2] + p.y)])
		ToolParts.loft(k, rows, 2.4, 40)
