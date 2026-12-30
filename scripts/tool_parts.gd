class_name ToolParts
extends RefCounted
## Was Hand und Werkzeuge über die Form aus Blender hinaus bekommen: Fingerglieder, Schraubenköpfe, Lüftung, Sägehaube.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd), im Spiel stecken die Teile schon im Modell.

## Was aus dem Blender-Modell wegfällt, weil add() es ersetzt: Werkzeug -> [[Material, Kasten]].
## Es fällt nur weg, was zusammenhängt und ganz im Kasten liegt.
## Diese ersetzt add() ganz
const WHOLE := ["Hammer", "Mallet", "Saw", "Japanese_saw", "Electric_hammerHead", "Jackhammer", "JackhammerHead", "Impulse_hammerHead", "Screwdriver", "Ratchet", "RatchetSpin"]
## Umgekehrt: Nur das hier bleibt aus Blender
const KEEP := {
	"Electric_hammer": [["Gehaeuse_blau", AABB(Vector3(0.110, -0.080, -0.01), Vector3(0.030, 0.035, 0.02))]],
	"Impulse_hammer": [["Gehaeuse_blau", AABB(Vector3(0.108, -0.080, -0.01), Vector3(0.030, 0.035, 0.02))]],
	"Impact_driver": [["Gehaeuse_violett", AABB(Vector3(-0.01, 0.120, 0.044), Vector3(0.02, 0.030, 0.032))], ["LED_weiss", ALL]],
	"Magnet_driver": [["Gehaeuse_violett", AABB(Vector3(-0.01, 0.154, 0.043), Vector3(0.02, 0.030, 0.032))]],
	"Jigsaw": [["Spiel_Stahl_hell", ALL], ["LED_weiss", ALL]],
	"Laser_saw": [["Spiel_Stahl_hell", ALL], ["Glut_orange", AABB(Vector3(-0.2, 0.0, -0.05), Vector3(0.3, 0.012, 0.1))]],
}
const ALL := AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
const CUT := {
	"Circular_saw": [["Gehaeuse_orange", ALL], ["Kunststoff_dunkel", ALL], ["Spiel_Stahl_dunkel", ALL], ["Spiel_Messing", ALL], ["Gummi", ALL], ["LED_gruen", ALL]],
	"Powerdrill": [
		["Gummi", ALL], ["Kunststoff_dunkel", ALL], ["Spiel_Messing", ALL], ["Spiel_Stahl_dunkel", ALL], ["LED_gruen", ALL],
		["Gehaeuse_violett", AABB(Vector3(-0.04, 0.11, -0.04), Vector3(0.08, 0.13, 0.081))], ["Gehaeuse_violett", AABB(Vector3(-0.04, 0.11, 0.15), Vector3(0.08, 0.13, 0.08))],
	],
}


## Eckenliste -> true für alles, was CUT wegnimmt
static func dropped(name: String, material: String, v: PackedVector3Array, index: PackedInt32Array) -> Dictionary:
	var keep := KEEP.has(name)
	var boxes: Array = (KEEP if keep else CUT).get(name, []).filter(func(q: Array) -> bool: return q[0] == material)
	var out := {}
	if boxes.is_empty():
		if keep:
			for i in v.size():
				out[i] = true
		return out
	var same := {}
	var up := PackedInt32Array()
	for i in v.size():
		up.append(same.get_or_add(v[i].snappedf(0.0001), i))
	var top := func(i: int) -> int:
		while up[i] != i:
			i = up[i]
		return i
	for i in range(0, index.size(), 3):
		for j in 2:
			up[top.call(index[i + j + 1])] = top.call(index[i])
	var held := {}
	for box: Array in boxes:
		var inside := {}
		for i in v.size():
			var r: int = top.call(i)
			inside[r] = inside.get(r, true) and (box[1] as AABB).has_point(v[i])
		for i in v.size():
			if inside[top.call(i)]:
				(held if keep else out)[i] = true
	if keep:
		for i in v.size():
			if not held.has(i):
				out[i] = true
	return out


static func add(k: MeshKit, name: String) -> void:
	match name:
		"Hammer": ToolHammer.add(k)
		"Circular_saw": ToolSaw.add(k)
		"Circular_sawSpin": ToolSaw.blade(k)
		"Powerdrill": ToolDrill.add(k)
		"PowerdrillSpin": ToolDrill.chuck(k)
		"Mallet": ToolHammer.mallet(k)
		"Saw": ToolHand.saw(k)
		"Japanese_saw": ToolHand.japanese(k)
		"Screwdriver": ToolHand.driver(k, false)
		"Ratchet": ToolHand.driver(k, true)
		"RatchetSpin": ToolHand.ratchet(k)
		"Electric_hammer": ToolPower.electric(k)
		"Electric_hammerHead": ToolPower.ram(k, 0.0310, 0.0100, -0.0220)
		"Jackhammer": ToolPower.jack(k)
		"JackhammerHead": ToolPower.ram(k, 0.0410, 0.0140, 0.0060)
		"Impulse_hammer": ToolPower.impulse(k)
		"Impulse_hammerHead": ToolPower.anvil(k)
		"Impulse_hammerSpin": ToolPower.coils(k)
		"Impact_driver": ToolPower.impact(k)
		"Impact_driverSpin": ToolPower.collet(k)
		"Magnet_driver": ToolPower.magnet(k)
		"Magnet_driverSpin": ToolPower.collet(k)
		"Jigsaw": ToolBow.jigsaw(k)
		"JigsawSpin": ToolBow.clamp(k)
		"Laser_saw": ToolBow.laser(k)
		"Laser_sawSpin": ToolBow.lens(k)


# --- Formen ---

## Körper durch eine Reihe von Querschnitten: [Mitte, halbe Breite als Vektor, halbe Höhe als Vektor]. soft: 2 Ellipse, 5 fast ein Rechteck
static func loft(k: MeshKit, rows: Array, soft := 4.0, sides := 16) -> void:
	var g := []
	for q: Array in rows:
		var row := PackedVector3Array()
		for i in sides:
			var a := TAU * (i + 0.5) / sides
			row.append(q[0] + q[1] * signf(cos(a)) * pow(absf(cos(a)), 2.0 / soft) + q[2] * signf(sin(a)) * pow(absf(sin(a)), 2.0 / soft))
		g.append(row)
	var last := rows.size() - 1
	var long := PackedFloat32Array([0.0])
	for j in last:
		long.append(long[j] + (rows[j][0] as Vector3).distance_to(rows[j + 1][0]))
	var no := []
	var lean := 0.0              # für den ganzen Körper gleich: Zeigen die Normalen nach außen oder nach innen?
	for j in rows.size():
		var row := PackedVector3Array()
		for i in sides:
			var t: Vector3 = g[j][(i + 1) % sides] - g[j][(i - 1 + sides) % sides]
			var w: Vector3 = g[mini(j + 1, last)][i] - g[maxi(j - 1, 0)][i]
			var n := w.cross(t)
			if t.length() < 0.00002 or n.length() < 1e-12:      # Spitze des Deckels
				n = Vector3.ZERO
			n = n.normalized()
			lean += n.dot(g[j][i] - rows[j][0])
			row.append(n)
		no.append(row)
	for j in rows.size():
		var ahead: Vector3 = (rows[mini(j + 1, last)][0] - rows[maxi(j - 1, 0)][0]).normalized()
		for i in sides:
			no[j][i] = ahead * (-1.0 if j == 0 else 1.0) if no[j][i] == Vector3.ZERO else no[j][i] * signf(lean)
	for j in last:
		for i in sides:
			var h := (i + 1) % sides
			var u := 0.0026 * i * 32.0 / sides          # nur Holz braucht das: Die Maserung läuft den Körper entlang
			k.quads(g[j][i], g[j][h], g[j + 1][h], g[j + 1][i], no[j][i], no[j][h], no[j + 1][h], no[j + 1][i], Vector2(u, long[j]), Vector2(u + 0.0026 * 32.0 / sides, long[j]), Vector2(u + 0.0026 * 32.0 / sides, long[j + 1]), Vector2(u, long[j + 1]))


## Rohr mit wechselndem Querschnitt in der xy-Ebene, z ist die Mitte. keys: [x, y, halbe Dicke, halbe Tiefe], dazwischen läuft es rund.
## from und to zählen die Stützstellen, grow macht es dicker (für Auflagen), thin setzt eine feste halbe Tiefe (für die Fuge)
static func sweep(k: MeshKit, keys: Array, z: float, from: float, to: float, steps: int, grow := 0.0, soft := 3.4, thin := 0.0) -> void:
	var at := func(t: float) -> Vector4:
		var i := clampi(int(t), 0, keys.size() - 2)
		var q := []
		for j in range(i - 1, i + 3):
			var e: Array = keys[clampi(j, 0, keys.size() - 1)]
			q.append(Vector4(e[0], e[1], e[2], e[3]))
		var f := t - i
		return ((q[1] as Vector4) * 2.0 + (q[2] - q[0]) * f + (q[0] * 2.0 - q[1] * 5.0 + q[2] * 4.0 - q[3]) * f * f + (q[1] * 3.0 - q[0] - q[2] * 3.0 + q[3]) * f * f * f) * 0.5
	var rows := []
	for j in range(-1, steps + 2):
		var t := lerpf(from, to, clampf(float(j) / steps, 0.0, 1.0))
		var p: Vector4 = at.call(t)
		var d: Vector4 = at.call(minf(t + 0.02, keys.size() - 1.0)) - at.call(maxf(t - 0.02, 0.0))
		var side := Vector3(-d.y, d.x, 0).normalized()
		var g := grow if j >= 0 and j <= steps else -0.0015      # Enden der Auflage tauchen in den Griff
		rows.append([Vector3(p.x, p.y, z), side * (p.z + g), Vector3(0, 0, thin if thin > 0.0 else p.w + g)])
	loft(k, rows, soft, 28)


## Blech oder Platte aus einem Umriss: liegt in der xy-Ebene von at, halbe Dicke half, Kanten mit Fase
static func plate(k: MeshKit, poly: PackedVector2Array, at: Transform3D, half: float, bevel := 0.0004) -> void:
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var was := k.xf
	k.xf = was * at
	var n := poly.size()
	var inner := PackedVector2Array()
	var out := []
	for i in n:
		var a := (poly[i] - poly[i - 1]).normalized()
		var b := (poly[(i + 1) % n] - poly[i]).normalized()
		var m := (Vector2(a.y, -a.x) + Vector2(b.y, -b.x)).normalized()
		inner.append(poly[i] - m * bevel / maxf(m.dot(Vector2(b.y, -b.x)), 0.4))
		out.append([Vector2(a.y, -a.x), m, Vector2(b.y, -b.x)])
	for s: float in [-1.0, 1.0]:
		var top := Vector3(0, 0, s)
		var ids := Geometry2D.triangulate_polygon(inner)
		for i in range(0, ids.size(), 3):
			k.tri(Vector3(inner[ids[i]].x, inner[ids[i]].y, s * half), Vector3(inner[ids[i + 1]].x, inner[ids[i + 1]].y, s * half), Vector3(inner[ids[i + 2]].x, inner[ids[i + 2]].y, s * half), top, top, top, Vector2(inner[ids[i]].y, inner[ids[i]].x), Vector2(inner[ids[i + 1]].y, inner[ids[i + 1]].x), Vector2(inner[ids[i + 2]].y, inner[ids[i + 2]].x))
		for i in n:
			var j := (i + 1) % n
			var o: Vector2 = out[i][2]
			var nn := (Vector3(o.x, o.y, 0) + top).normalized()
			k.quad(Vector3(inner[i].x, inner[i].y, s * half), Vector3(inner[j].x, inner[j].y, s * half), Vector3(poly[j].x, poly[j].y, s * (half - bevel)), Vector3(poly[i].x, poly[i].y, s * (half - bevel)), nn, Vector2(inner[i].y, inner[i].x), Vector2(inner[j].y, inner[j].x), Vector2(poly[j].y, poly[j].x), Vector2(poly[i].y, poly[i].x))
	for i in n:
		var j := (i + 1) % n
		var o: Vector2 = out[i][2]
		var no := Vector3(o.x, o.y, 0)
		var na: Vector3 = no if o.dot(out[i][0]) < 0.8 else Vector3(out[i][1].x, out[i][1].y, 0)
		var nb: Vector3 = no if o.dot(out[j][2]) < 0.8 else Vector3(out[j][1].x, out[j][1].y, 0)
		var h := half - bevel
		k.quads(Vector3(poly[i].x, poly[i].y, -h), Vector3(poly[j].x, poly[j].y, -h), Vector3(poly[j].x, poly[j].y, h), Vector3(poly[i].x, poly[i].y, h), na, nb, nb, na, Vector2(poly[i].y, poly[i].x), Vector2(poly[j].y, poly[j].x), Vector2(poly[j].y + half, poly[j].x), Vector2(poly[i].y + half, poly[i].x))
	k.xf = was


## Lage, in der die y-Achse eines Drehteils nach out zeigt
static func facing(at: Vector3, out: Vector3) -> Transform3D:
	out = out.normalized()
	var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, out, x.cross(out)), at)


## Drehteil, dessen Achse nach out zeigt
static func turned(k: MeshKit, at: Vector3, out: Vector3, pr: Array, sides := 24) -> void:
	var was := k.xf
	k.xf = was * facing(at, out)
	k.lathe(Vector3.ZERO, pr, sides)
	k.xf = was


## Kranz aus n Schrauben um eine Achse
static func bolts(k: MeshKit, at: Vector3, out: Vector3, r: float, n: int, size: float, turn := 0.0) -> void:
	var x := facing(at, out)
	for i in n:
		var a := TAU * i / n + turn
		screw(k, x * Vector3(cos(a) * r, 0, sin(a) * r), out, size)


## Gewickelte Spule um eine Achse: r Mitte des Rings, thin sein halber Querschnitt, turns Windungen
static func coil(k: MeshKit, at: Vector3, out: Vector3, r: float, thin: float, turns: int, high := 1.0) -> void:
	var x := facing(at, out)
	var g := []
	for j in 12:
		var b := TAU * j / 12
		var row := PackedVector3Array()
		for i in turns * 4:
			var a := TAU * i / (turns * 4)
			var t := thin * (1.0 + 0.13 * cos(a * turns))
			row.append(x * (Vector3(cos(a), 0, sin(a)) * (r + cos(b) * t) + Vector3.UP * sin(b) * t * high))
		g.append(row)
	g.append(g[0])
	for j in 12:
		var n := turns * 4
		for i in n:
			var h := (i + 1) % n
			var no := []
			for q: Array in [[j, i], [j, h], [j + 1, h], [j + 1, i]]:
				var a: float = TAU * q[1] / n
				var b: float = TAU * q[0] / 12
				no.append((x.basis * (Vector3(cos(a), 0, sin(a)) * cos(b) + Vector3.UP * sin(b) + Vector3(-sin(a), 0, cos(a)) * 0.5 * sin(a * turns))).normalized())
			k.quads(g[j][i], g[j][h], g[j + 1][h], g[j + 1][i], no[0], no[1], no[2], no[3], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## Punkt auf einem Kreis um den Griff: 0 Grad zeigt zum Handgelenk, 90 Grad nach rechts
static func _on(deg: float, r: float, y: float) -> Vector3:
	return Vector3(sin(deg_to_rad(deg)) * r, y, cos(deg_to_rad(deg)) * r)


const ENDS := [[0.0, 0.0], [0.0, 0.55], [0.035, 0.86], [0.10, 1.0], [0.5, 1.0], [0.90, 1.0], [0.965, 0.86], [1.0, 0.55], [1.0, 0.0]]

## Gebogenes Stück um den Griff, an beiden Enden gerundet
static func bow(k: MeshKit, y: float, r: float, from: float, to: float, wide: float, thick: float, taper := 1.0, soft := 4.0, sides := 16) -> void:
	var rows := []
	for q: Array in ENDS:
		var a := lerpf(from, to, q[0])
		var s: float = q[1] * lerpf(1.0, taper, q[0])
		rows.append([_on(a, r, y), Vector3.UP * wide * s, _on(a, 1.0, 0.0) * thick * s])
	loft(k, rows, soft, sides)


## Schraube mit Schlitzkreuz, schaut nach out
static func screw(k: MeshKit, at: Vector3, out: Vector3, r: float, head := Craft.STEEL, color := 1) -> void:
	var was := k.xf
	var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	k.xf = was * Transform3D(Basis(x, out, x.cross(out)), at)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	k.lathe(Vector3.ZERO, [Vector2(r * 1.30, -r * 0.3), Vector2(r * 1.30, r * 0.05), Vector2(r * 0.9, r * 0.08)], 12)
	k.tone = Craft.tone(head, color)
	k.lathe(Vector3.ZERO, [Vector2(r, 0), Vector2(r, r * 0.35), Vector2(r * 0.80, r * 0.58), Vector2(0, r * 0.62)], 12)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	for turn in 2:
		k.box(Vector3(0, r * 0.60, 0), Vector3(r * 1.15, r * 0.10, r * 0.26) if turn == 0 else Vector3(r * 0.26, r * 0.10, r * 1.15), Basis(), 0.0001)
	k.xf = was


# --- Hand ---
# Im Raum der Faust: Der Griff läuft durch den Ursprung entlang y, das Handgelenk sitzt bei z = Arm.WRIST.

const PITCH := 0.0208            ## Abstand der Finger
const FINGERS := [-0.0318, -0.0110, 0.0098, 0.0306]      ## kleiner Finger bis Zeigefinger

static func palm(k: MeshKit) -> void:
	# Mittelhand aus dunklem Guss, liegt hinten um den Griff
	k.tone = Craft.tone(Craft.SHELL, 16)
	bow(k, -0.0005, 0.0335, -60, 66, 0.0425, 0.0085, 1.0, 5.0, 24)
	# Handrücken: helle Schale in zwei Hälften mit Fuge
	k.tone = Craft.tone(Craft.BONE, 15)
	bow(k, 0.0215, 0.0425, -47, 47, 0.0185, 0.0042, 1.0, 6.0, 20)
	bow(k, -0.0225, 0.0425, -47, 47, 0.0185, 0.0042, 1.0, 6.0, 20)
	for y: float in [0.0215, -0.0225]:
		for a: float in [-39.0, 39.0]:
			for up: float in [-0.0115, 0.0115]:
				screw(k, _on(a, 0.0464, y + up), _on(a, 1.0, 0.0), 0.0019)
	# Fassung und Kugel des Handgelenks
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0225, 0.040), Vector2(0.0225, 0.0480), Vector2(0.0212, 0.0496), Vector2(0.0185, 0.0496), Vector2(0.0172, 0.0480), Vector2(0.0172, 0.0440)], 28)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0213, 0.0494), Vector2(0.0213, 0.0506), Vector2(0.0190, 0.0506), Vector2(0.0188, 0.0494)], 28)
	k.tone = Craft.tone(Craft.RUBBER, 7)      # Faltenbalg
	var folds: Array = [Vector2(0.0172, 0.046)]
	for i in 3:
		folds.append_array([Vector2(0.0178 - i * 0.0006, 0.0505 + i * 0.0042), Vector2(0.0150 - i * 0.0006, 0.0526 + i * 0.0042)])
	k.lathe(Vector3.ZERO, folds, 24)
	k.tone = Craft.tone(Craft.DARK, 2)
	var ball: Array = []
	for i in 11:
		var a := lerpf(-0.9, PI * 0.5, i / 10.0)
		ball.append(Vector2(cos(a) * 0.0148, 0.0640 + sin(a) * 0.0148))
	k.lathe(Vector3.ZERO, ball, 24)
	k.xf = was
	# Schubstangen vom Handgelenk zu den Knöcheln, auf der Seite, auf der die Finger ansetzen
	for i in 4:
		var y: float = FINGERS[i]
		var a := _on(29, 0.0490, y * 0.86)
		var b := _on(58, 0.0440, y)
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.tube(PackedVector3Array([a, a.lerp(b, 0.5) + _on(44, 0.0012, 0.0), b]), 0.0016, 8)
		k.tone = Craft.tone(Craft.DARK, 2)
		k.tube(PackedVector3Array([a - (b - a) * 0.22, a, a.lerp(b, 0.42) + _on(44, 0.0010, 0.0)]), 0.0029, 10)


static func _joint(k: MeshKit, at: Vector3, wide: float, r: float) -> void:
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(at, [Vector2(0, -wide), Vector2(r * 0.86, -wide), Vector2(r, -wide + r * 0.14), Vector2(r, wide - r * 0.14), Vector2(r * 0.86, wide), Vector2(0, wide)], 18)
	k.tone = Craft.tone(Craft.STEEL, 1)
	for s: float in [-1.0, 1.0]:
		k.lathe(at + Vector3.UP * (s * (wide + 0.0004)), [Vector2(0, -0.0006), Vector2(r * 0.52, -0.0006), Vector2(r * 0.44, 0.0006), Vector2(0, 0.0006)] if s > 0 else [Vector2(0, -0.0006), Vector2(r * 0.44, -0.0006), Vector2(r * 0.52, 0.0006), Vector2(0, 0.0006)], 12)


## Ein Finger aus Gliedern: at Winkel der Gelenke, dazwischen liegt je ein Glied mit Deckschale
static func _finger(k: MeshKit, y: float, at: Array, r: float, wide: float, thick: float) -> void:
	for i in at.size() - 1:
		var a: float = at[i]
		var b: float = at[i + 1]
		var way := signf(b - a)
		var tip := i == at.size() - 2
		var s := 1.0 - i * 0.055
		_joint(k, _on(a, r + 0.0006, y), wide * s * 0.97, thick * 0.96)
		var gap := 9.0 * way
		k.tone = Craft.tone(Craft.SHELL, 16)
		bow(k, y, r, a + gap, b - (0.0 if tip else gap), wide * s, thick * s, 0.84 if tip else 0.95)
		if tip:       # Gummikuppe
			k.tone = Craft.tone(Craft.RUBBER, 7, 0.6)
			bow(k, y, r - 0.0006, lerpf(a, b, 0.42), b + 3.0 * way, wide * s * 0.98, thick * s * 0.98, 0.80)
		k.tone = Craft.tone(Craft.BONE, 15)
		bow(k, y, r + thick * s * 0.80, a + gap * 1.7, lerpf(a, b, 0.52) if tip else b - gap * 1.7, wide * s * 0.80, thick * 0.42, 0.93, 5.0)
		if not tip:
			screw(k, _on((a + b) * 0.5, r + thick * s * 0.80 + thick * 0.40, y), _on((a + b) * 0.5, 1.0, 0.0), 0.0017)


static func fingers(k: MeshKit) -> void:
	for i in 4:
		var bend: float = [-3.0, 1.0, 3.0, -1.0][i]
		_finger(k, FINGERS[i], [64.0, 130.0 + bend, 192.0 + bend * 2.0, 246.0 + bend * 2.0 - (8.0 if i == 0 else 0.0)], 0.0310, 0.0094 if i else 0.0088, 0.0073)
	_finger(k, 0.0520, [-50.0, -112.0, -172.0], 0.0315, 0.0098, 0.0080)
	k.tone = Craft.tone(Craft.SHELL, 16)        # Daumenballen
	bow(k, 0.0440, 0.0335, -14, -58, 0.0120, 0.0088)

