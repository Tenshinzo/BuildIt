class_name ToolParts
extends RefCounted
## Was Hand und Werkzeuge über die Form aus Blender hinaus bekommen: Fingerglieder, Schraubenköpfe, Lüftung, Sägehaube.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd), im Spiel stecken die Teile schon im Modell.

## Was aus dem Blender-Modell wegfällt, weil add() es ersetzt: Werkzeug -> [[Material, Kasten]].
## Es fällt nur weg, was zusammenhängt und ganz im Kasten liegt.
const CUT := {
	"Hammer": [["Spiel_Messing", AABB(Vector3(-0.02, -0.07, -0.02), Vector3(0.04, 0.045, 0.04))]],
	"Circular_saw": [
		["Gehaeuse_orange", AABB(Vector3(-0.087, 0.018, -0.0175), Vector3(0.174, 0.109, 0.035))],
		["Kunststoff_dunkel", AABB(Vector3(-0.065, 0.05, 0.015), Vector3(0.13, 0.06, 0.005))],
		["Spiel_Stahl_dunkel", AABB(Vector3(-0.031, 0.009, 0.009), Vector3(0.062, 0.062, 0.012))],
		["Spiel_Messing", AABB(Vector3(0.02, 0.09, 0.015), Vector3(0.04, 0.03, 0.01))],
	],
	"Powerdrill": [
		["Gummi", AABB(Vector3(-0.032, 0.212, -0.034), Vector3(0.064, 0.032, 0.068))],
		["Gummi", AABB(Vector3(-0.037, 0.172, -0.014), Vector3(0.074, 0.033, 0.028))],
	],
}


## Eckenliste -> true für alles, was CUT wegnimmt
static func dropped(name: String, material: String, v: PackedVector3Array, index: PackedInt32Array) -> Dictionary:
	var boxes: Array = CUT.get(name, []).filter(func(q: Array) -> bool: return q[0] == material)
	var out := {}
	if boxes.is_empty():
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
	for box: Array in boxes:
		var inside := {}
		for i in v.size():
			var r: int = top.call(i)
			inside[r] = inside.get(r, true) and (box[1] as AABB).has_point(v[i])
		for i in v.size():
			if inside[top.call(i)]:
				out[i] = true
	return out


static func add(k: MeshKit, name: String) -> void:
	match name:
		"Hammer": _ferrule(k)
		"Circular_saw": _guard(k)
		"Powerdrill": _drill(k)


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
			k.quads(g[j][i], g[j][h], g[j + 1][h], g[j + 1][i], no[j][i], no[j][h], no[j + 1][h], no[j + 1][i], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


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


# --- Werkzeuge ---

## Zwinge am Hammerstiel: gerollte Ränder, Rillen, zwei Niete
static func _ferrule(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.BRASS, 25)
	var pr: Array = [Vector2(0.0160, -0.0660), Vector2(0.0180, -0.0660), Vector2(0.0191, -0.0650), Vector2(0.0191, -0.0636), Vector2(0.0182, -0.0626), Vector2(0.0178, -0.0600)]
	for y: float in [-0.0585, -0.0555]:
		pr.append_array([Vector2(0.0178, y - 0.0005), Vector2(0.0171, y), Vector2(0.0171, y + 0.0005), Vector2(0.0178, y + 0.0010)])
	pr.append_array([Vector2(0.0177, -0.0420), Vector2(0.0184, -0.0405), Vector2(0.0187, -0.0390), Vector2(0.0182, -0.0372), Vector2(0.0172, -0.0365), Vector2(0.0150, -0.0365)])
	k.lathe(Vector3.ZERO, pr, 40)
	for s: float in [-1.0, 1.0]:
		var was := k.xf
		k.xf = was * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK * s, Vector3.DOWN * s), Vector3(0, -0.0480, 0.0174 * s))
		k.tone = Craft.tone(Craft.DARK, 2)
		k.lathe(Vector3.ZERO, [Vector2(0.0030, 0), Vector2(0.0028, 0.0009), Vector2(0.0018, 0.0015), Vector2(0, 0.0017)], 14)
		k.xf = was


## Sägehaube: hinten zu, vorn um die Nabe offen, damit man das Blatt sieht. In den Koordinaten aus Blender liegt das Blatt vorn (+z).
static func _guard(k: MeshKit) -> void:
	const HUB := Vector3(0, 0.04, 0)
	var outer := [Vector2(0.0520, 0.0155), Vector2(0.0790, 0.0155), Vector2(0.0832, 0.0140), Vector2(0.0848, 0.0105), Vector2(0.0848, -0.0105), Vector2(0.0832, -0.0140), Vector2(0.0790, -0.0155), Vector2(0.0, -0.0155)]
	var inner := [Vector2(0.0520, 0.0125), Vector2(0.0780, 0.0125), Vector2(0.0806, 0.0115), Vector2(0.0818, 0.0090), Vector2(0.0818, -0.0090), Vector2(0.0806, -0.0115), Vector2(0.0780, -0.0125), Vector2(0.0, -0.0125)]
	const FROM := 22.0
	const TO := 197.0
	const STEPS := 40
	var at := func(p: Vector2, i: int) -> Vector3:
		var a := deg_to_rad(lerpf(FROM, TO, float(i) / STEPS))
		return HUB + Vector3(cos(a) * p.x, sin(a) * p.x, p.y)
	var sweep := func(p: Vector2, q: Vector2, np: Vector2, nq: Vector2) -> void:
		for i in STEPS:
			var n := []
			for e: Array in [[np, i], [np, i + 1], [nq, i + 1], [nq, i]]:
				n.append((at.call(e[0], e[1]) - HUB as Vector3).normalized())
			k.quads(at.call(p, i), at.call(p, i + 1), at.call(q, i + 1), at.call(q, i), n[0], n[1], n[2], n[3], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	k.tone = Craft.tone(Craft.SHELL, 5)
	for side in 2:
		var pr: Array = [outer, inner][side]
		k.tone = Craft.tone(Craft.SHELL, 5) if side == 0 else Craft.tone(Craft.DARK, 2)
		var flat := []
		for i in pr.size() - 1:
			var d: Vector2 = pr[i + 1] - pr[i]
			flat.append(Vector2(-d.y, d.x).normalized() * (1.0 if side == 0 else -1.0))
		for i in pr.size() - 1:
			var np: Vector2 = flat[i] if i == 0 else (flat[i] + flat[i - 1]).normalized()
			var nq: Vector2 = flat[i] if i == pr.size() - 2 else (flat[i] + flat[i + 1]).normalized()
			if (pr[i] - pr[i + 1] as Vector2).length() > 0.015:      # ebene Wände bleiben eben
				np = flat[i]
				nq = flat[i]
			sweep.call(pr[i], pr[i + 1], np, nq)
	k.tone = Craft.tone(Craft.STEEL, 1)          # blanker Rand um die Öffnung
	sweep.call(Vector2(0.0520, 0.0166), Vector2(0.0520, 0.0120), Vector2(-1, 0), Vector2(-1, 0))
	sweep.call(Vector2(0.0520, 0.0166), Vector2(0.0545, 0.0166), Vector2(0, 1), Vector2(0, 1))
	sweep.call(Vector2(0.0545, 0.0166), Vector2(0.0545, 0.0150), Vector2(1, 0), Vector2(1, 0))
	k.tone = Craft.tone(Craft.SHELL, 5)
	for i: int in [0, STEPS]:
		var a := deg_to_rad(FROM if i == 0 else TO)
		var n := Vector3(sin(a), -cos(a), 0) * (1.0 if i == 0 else -1.0)
		for j in outer.size() - 1:
			k.quad(at.call(outer[j], i), at.call(outer[j + 1], i), at.call(inner[j + 1], i), at.call(inner[j], i), n)
	# Spannflansch mit Sechskantschraube, klein genug, dass das Blatt frei liegt
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), HUB)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0185, 0.0015), Vector2(0.0185, 0.0050), Vector2(0.0172, 0.0066), Vector2(0.0120, 0.0070), Vector2(0.0110, 0.0085), Vector2(0, 0.0085)], 32)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0082, 0.0080), Vector2(0.0082, 0.0138), Vector2(0.0072, 0.0148), Vector2(0, 0.0148)], 6)
	k.xf = was
	for a: float in [40.0, 92.0, 150.0, 186.0]:
		screw(k, HUB + Vector3(cos(deg_to_rad(a)) * 0.0725, sin(deg_to_rad(a)) * 0.0725, 0.0156), Vector3.BACK, 0.0026)


## Akkuschrauber: Lüftungsgitter an beiden Seiten und eine verschraubte Endkappe. Das Gehäuse läuft entlang y, oben ist -z.
static func _drill(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var mid := 90.0 * s
		k.tone = Craft.tone(Craft.RUBBER, 23)
		bow(k, 0.1885, 0.0325, mid - 25, mid + 25, 0.0155, 0.0022, 1.0, 9.0, 24)
		k.tone = Craft.tone(Craft.SHELL, 7)       # Rahmen
		for e: float in [-1.0, 1.0]:
			bow(k, 0.1885 + e * 0.0158, 0.0335, mid - 28, mid + 28, 0.0014, 0.0024, 1.0, 4.0, 10)
			bow(k, 0.1885, 0.0335, mid + e * 26.6 - 1.7, mid + e * 26.6 + 1.7, 0.0165, 0.0024, 1.0, 6.0, 12)
		k.tone = Craft.tone(Craft.SHELL, 6)       # schräge Lamellen
		for i in 5:
			var y := 0.1885 + (i - 2) * 0.0056
			var rows := []
			for j in 9:
				var a := mid + lerpf(-25.0, 25.0, j / 8.0)
				var out := _on(a, 1.0, 0.0)
				rows.append([_on(a, 0.0341, y), (Vector3.UP * 0.8 + out * 0.6) * 0.0019, (out * 0.8 - Vector3.UP * 0.6) * 0.0006])
			loft(k, rows, 3.0, 8)
	# Endkappe mit Fuge, Rand und Gitter
	var cap := func(list: Array) -> void:
		var rows := []
		for q: Vector2 in list:
			rows.append([Vector3(0, q.y, 0), Vector3.RIGHT * 0.0318 * q.x, Vector3.BACK * 0.0338 * q.x])
		loft(k, rows, 2.5, 40)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	cap.call([Vector2(0.93, 0.2050), Vector2(0.93, 0.2200)])
	k.tone = Craft.tone(Craft.RUBBER, 7)
	cap.call([Vector2(0.90, 0.2146), Vector2(0.985, 0.2146), Vector2(1.0, 0.2156), Vector2(1.0, 0.2200), Vector2(0.985, 0.2270), Vector2(0.945, 0.2335), Vector2(0.90, 0.2362), Vector2(0.87, 0.2370)])
	k.tone = Craft.tone(Craft.SHELL, 7)
	cap.call([Vector2(0.87, 0.2370), Vector2(0.60, 0.2376)])
	k.tone = Craft.tone(Craft.BRASS, 25)
	cap.call([Vector2(0.60, 0.2370), Vector2(0.60, 0.2384), Vector2(0.58, 0.2388), Vector2(0.55, 0.2388), Vector2(0.54, 0.2370), Vector2(0.54, 0.2355)])
	k.tone = Craft.tone(Craft.RUBBER, 23)
	cap.call([Vector2(0.56, 0.2358), Vector2(0.0, 0.2358)])
	k.tone = Craft.tone(Craft.SHELL, 7)
	for i in 5:
		var z := (i - 2) * 0.0064
		var half := sqrt(maxf(0.0178 * 0.0178 - z * z, 0.0)) * 0.96
		k.box(Vector3(0, 0.2370, z), Vector3(half * 2.0, 0.0030, 0.0030), Basis(Vector3.RIGHT, 0.5), 0.0005)
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		screw(k, Vector3(cos(deg_to_rad(a)) * 0.0246, 0.2371, sin(deg_to_rad(a)) * 0.0262), Vector3.UP, 0.0027)
