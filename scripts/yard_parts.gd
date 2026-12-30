class_name YardParts
extends RefCounted
## Lager und Schilder aus Geometrie. Von Blender bleiben Steinblöcke, Bodenplatten, Leuchtflächen und die losen Schrauben.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Werkbank (scripts/bench_parts.gd) und Geräte (scripts/gear_parts.gd) nutzen die Helfer hier.

## Name -> Materialien, die aus Blender bleiben. Alles andere baut add() neu.
const KEEP := {
	"Lager_Stein": [], "Lager_Holz": [], "Lager_Schrauben": ["Spiel_Messing"], "Lager_Glas": [],
	"Schild_Stein": [], "Schild_Holz": [], "Schild_Schrauben": [], "Schild_Glas": [], "Schild_Werkbank": [],
	"Stufe1": [], "Stufe2": [], "Stufe2_hell": [], "Stufe3": [], "Stufe4": ["Spiel_Weiss", "Spiel_Orange"], "Stufe5": [],
	"Kaffeetisch": [], "Materialkiste": [], "Seilpfosten": [], "Spendenbox": [], "Drohne": [], "Drohnenrotor": [], "Drohnenladung": [],
	"Baustrahler": [], "Flutlichtmast": [], "Aufzug_Rahmen": [], "Aufzug_Plattform": [],
}
const WIDE := {"Schild_Stein": 0.425, "Schild_Glas": 0.425, "Schild_Holz": 0.376, "Schild_Schrauben": 0.474, "Schild_Werkbank": 0.621}


static func add(k: MeshKit, name: String) -> void:
	match name:
		"Lager_Stein": stones(k)
		"Lager_Holz": wood(k)
		"Lager_Schrauben": screws(k)
		"Lager_Glas": glass(k)
		"Stufe1": BenchParts.trestles(k)
		"Stufe2": BenchParts.steel(k, 17)
		"Stufe2_hell": BenchParts.steel(k, 9)
		"Stufe3": BenchParts.station(k)
		"Stufe4": BenchParts.canopy(k)
		"Stufe5": BenchParts.lab(k)
		_:
			if WIDE.has(name):
				board(k, WIDE[name])
			else:
				GearParts.add(k, name)


# --- Helfer ---

static func dark(k: MeshKit) -> void: k.tone = Craft.tone(Craft.LACQUER, 16)
static func orange(k: MeshKit) -> void: k.tone = Craft.tone(Craft.LACQUER, 17)
static func iron(k: MeshKit) -> void: k.tone = Craft.tone(Craft.DARK, 2)
static func bright(k: MeshKit) -> void: k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
static func rubber(k: MeshKit) -> void: k.tone = Craft.tone(Craft.RUBBER, 7)
static func black(k: MeshKit) -> void: k.tone = Craft.tone(Craft.RUBBER, 23)


static func box(k: MeshKit, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.003) -> void:
	k.box(Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(x1 - x0, y1 - y0, z1 - z0), Basis(), bevel)


## Strebe von a nach b, wide quer dazu, deep in Richtung out
static func strut(k: MeshKit, a: Vector3, b: Vector3, wide: float, deep: float, out: Vector3, bevel := 0.002) -> void:
	var y := (b - a).normalized()
	var x := y.cross(out).normalized()
	k.box((a + b) * 0.5, Vector3(wide, a.distance_to(b), deep), Basis(x, y, x.cross(y)), bevel)


## Sechskantschraube mit Scheibe. Lässt die Farbe auf Stahl stehen.
static func bolt(k: MeshKit, at: Vector3, out: Vector3, r := 0.008) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1)
	ToolParts.turned(k, at, out, [Vector2(r * 1.55, 0), Vector2(r * 1.55, r * 0.22), Vector2(r * 0.9, r * 0.24)], 14)
	ToolParts.turned(k, at, out, [Vector2(r, r * 0.2), Vector2(r, r * 0.95), Vector2(r * 0.86, r * 1.12), Vector2(0, r * 1.12)], 6)


## Dreieckiges Knotenblech in der Ecke at, zeigt entlang a und b
static func gusset(k: MeshKit, at: Vector3, a: Vector3, b: Vector3, half := 0.003) -> void:
	var u := a.normalized()
	var v := b.normalized()
	var p := PackedVector2Array([Vector2.ZERO, Vector2(a.length(), 0), Vector2(a.length(), a.length() * 0.22), Vector2(b.length() * 0.22, b.length()), Vector2(0, b.length())])
	ToolParts.plate(k, p, Transform3D(Basis(u, v, u.cross(v)), at), half, 0.001)


## Fußplatte mit vier Ankern
static func foot(k: MeshKit, at: Vector3, wide: float, deep: float) -> void:
	iron(k)
	k.box(at + Vector3(0, 0.005, 0), Vector3(wide, 0.010, deep), Basis(), 0.002)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p := at + Vector3(x * (wide * 0.5 - 0.020), 0.010, z * (deep * 0.5 - 0.020))
			bolt(k, p, Vector3.UP, 0.0075)
			k.lathe(p, [Vector2(0.0036, 0.006), Vector2(0.0036, 0.018), Vector2(0, 0.019)], 8)


## Reihe dunkler Schlitze auf einer Fläche: von a nach b, long quer dazu, out aus der Fläche
static func slots(k: MeshKit, a: Vector3, b: Vector3, n: int, wide: float, long: float, out: Vector3) -> void:
	black(k)
	var x := (b - a).normalized()
	for i in n:
		k.box(a.lerp(b, (i + 0.5) / n), Vector3(wide, long, 0.0016), Basis(x, out.cross(x), out), 0.0005)


## Band um einen rechteckigen Stapel, quer zu z: [x0, x1, y0, y1], mit Plombe oben
static func band(k: MeshKit, r: Array, z: float, wide := 0.019) -> void:
	k.tone = Craft.tone(Craft.DARK, 2)
	const T := 0.0016
	box(k, r[0] - T, r[1] + T, r[3], r[3] + T, z - wide * 0.5, z + wide * 0.5, 0.0004)
	box(k, r[0] - T, r[1] + T, r[2] - T, r[2], z - wide * 0.5, z + wide * 0.5, 0.0004)
	box(k, r[0] - T, r[0], r[2], r[3], z - wide * 0.5, z + wide * 0.5, 0.0004)
	box(k, r[1], r[1] + T, r[2], r[3], z - wide * 0.5, z + wide * 0.5, 0.0004)
	bright(k)
	box(k, r[0] - 0.0045, r[0] - T, lerpf(r[2], r[3], 0.55), lerpf(r[2], r[3], 0.55) + 0.034, z - wide * 0.62, z + wide * 0.62, 0.0012)


## Offener Sichtkasten, Öffnung nach -z: at ist die Mitte des Bodens
static func tray(k: MeshKit, at: Vector3, w: float, d: float, h: float, low: float, tint: int) -> void:
	var paint := Craft.tone(Craft.SHELL, tint)
	k.tone = paint
	var t := 0.0035
	var side := PackedVector2Array([Vector2(-d * 0.5, 0), Vector2(d * 0.5, 0), Vector2(d * 0.5, h), Vector2(d * 0.05, h), Vector2(-d * 0.42, low + 0.004), Vector2(-d * 0.5, low)])
	for s: float in [-1.0, 1.0]:
		ToolParts.plate(k, side, Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), at + Vector3(s * (w * 0.5 - t * 0.5), 0, 0)), t * 0.5, 0.0006)
		for i in 3:                    # Sicken
			var z := d * (0.10 + i * 0.13)
			k.box(at + Vector3(s * w * 0.5, h * 0.46, z), Vector3(0.004, h * 0.72, d * 0.045), Basis(), 0.0014)
		for q: Array in [[side[2], side[3]], [side[3], side[4]]]:      # Randwulst
			k.tube(PackedVector3Array([at + Vector3(s * w * 0.5, q[0].y, q[0].x), at + Vector3(s * w * 0.5, q[1].y, q[1].x)]), 0.0034, 8)
	var e := w * 0.5
	box(k, at.x - e, at.x + e, at.y, at.y + t, at.z - d * 0.5, at.z + d * 0.5, 0.001)
	box(k, at.x - e, at.x + e, at.y, at.y + h, at.z + d * 0.5 - t, at.z + d * 0.5, 0.001)
	box(k, at.x - e, at.x + e, at.y, at.y + low, at.z - d * 0.5, at.z - d * 0.5 + t, 0.001)
	k.tube(PackedVector3Array([at + Vector3(-e, low, -d * 0.5), at + Vector3(e, low, -d * 0.5)]), 0.0038, 8)
	k.tube(PackedVector3Array([at + Vector3(-e, h, d * 0.5), at + Vector3(e, h, d * 0.5)]), 0.0034, 8)
	card(k, at + Vector3(0, low * 0.46, -d * 0.5), w * 0.56, low * 0.42)
	k.tone = paint


## Etikettenhalter mit bedrucktem Kärtchen, schaut nach -z
static func card(k: MeshKit, at: Vector3, w: float, h: float) -> void:
	bright(k)
	k.box(at + Vector3(0, 0, -0.0008), Vector3(w + 0.008, h + 0.007, 0.0016), Basis(), 0.0005)
	k.tone = Craft.tone(Craft.BONE, 9)
	k.box(at + Vector3(0, 0.001, -0.0018), Vector3(w, h, 0.0010), Basis(), 0.0003)
	black(k)
	k.box(at + Vector3(-w * 0.10, h * 0.22, -0.0024), Vector3(w * 0.62, h * 0.18, 0.0006), Basis(), 0.0001)
	k.box(at + Vector3(-w * 0.20, -h * 0.14, -0.0024), Vector3(w * 0.42, h * 0.10, 0.0006), Basis(), 0.0001)
	for i in 7:
		k.box(at + Vector3(w * (0.18 + i * 0.035), -h * 0.20, -0.0024), Vector3(w * (0.010 + 0.010 * (i * 5 % 3)), h * 0.30, 0.0006), Basis(), 0.0001)


## Schublade, schaut nach -z: Front mit Falz, durchgehende Griffleiste, Etikett. key: mit Schloss
static func drawer(k: MeshKit, x0: float, x1: float, y0: float, y1: float, z: float, tint: int, key := false) -> void:
	var paint := Craft.tone(Craft.LACQUER, tint)
	black(k)
	box(k, x0 - 0.004, x1 + 0.004, y0 - 0.004, y1 + 0.004, z + 0.012, z + 0.024, 0.001)
	k.tone = paint
	box(k, x0, x1, y0, y1, z, z + 0.018, 0.004)
	box(k, x0 + 0.018, x1 - 0.018, y0 + 0.012, y1 - 0.042, z - 0.0035, z + 0.004, 0.003)
	# Griffmulde: gebogene Leiste aus Aluminium
	k.tone = Craft.tone(Craft.STEEL, 1, 0.8)
	var pr: Array = [[-0.004, 0.0], [-0.020, 0.002], [-0.0260, -0.004], [-0.0265, -0.012], [-0.0225, -0.0175], [-0.0190, -0.0140], [-0.0215, -0.0085], [-0.0180, -0.0035], [-0.004, -0.0045]]
	var c := Vector2(-0.0160, -0.0060)
	for i in pr.size():
		var a := Vector2(pr[i][0], pr[i][1])
		var j := (i + 1) % pr.size()
		var b := Vector2(pr[j][0], pr[j][1])
		var no := Vector2((b - a).y, -(b - a).x).normalized()
		if i in [0, 1, 2, 3]:
			no = no if no.dot((a + b) * 0.5 - c) > 0.0 else -no
		else:
			no = no if i in [4, 8] or no.dot((a + b) * 0.5 - c) < 0.0 else -no
		var n3 := Vector3(0, no.y, no.x)
		var o := Vector3(0, y1 - 0.012, z)
		var l := Vector3(x0 + 0.010, 0, 0)
		var r := Vector3(x1 - 0.010, 0, 0)
		var pa := o + Vector3(0, a.y, a.x)
		var pb := o + Vector3(0, b.y, b.x)
		k.quads(l + pa, r + pa, r + pb, l + pb, n3, n3, n3, n3)
	k.tone = Craft.tone(Craft.SHELL, 7)
	for x: float in [x0 + 0.010, x1 - 0.010]:       # Kappen an den Enden
		box(k, x - 0.004, x + 0.004, y1 - 0.031, y1 - 0.009, z - 0.0275, z, 0.0015)
	if y1 - y0 > 0.09:
		card(k, Vector3((x0 + x1) * 0.5, (y0 + y1 - 0.030) * 0.5, z - 0.0035), 0.080, 0.026)
	if key:
		k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
		var at := Vector3(x1 - 0.045, (y0 + y1 - 0.030) * 0.5, z - 0.0035)
		ToolParts.turned(k, at, Vector3.FORWARD, [Vector2(0.0100, 0), Vector2(0.0100, 0.0030), Vector2(0.0085, 0.0042), Vector2(0, 0.0042)], 20)
		black(k)
		k.box(at + Vector3(0, 0, -0.0043), Vector3(0.0022, 0.0090, 0.0008), Basis(), 0.0002)


## Lenkrolle: at ist oben an der Platte, r der Radius des Rads
static func caster(k: MeshKit, at: Vector3, r: float, turn := 0.0) -> void:
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3.UP, turn), at)
	iron(k)
	k.box(Vector3(0, -0.003, 0), Vector3(r * 2.0, 0.006, r * 2.0), Basis(), 0.0015)
	k.lathe(Vector3(0, -0.018, 0), [Vector2(0, 0), Vector2(r * 0.62, 0), Vector2(r * 0.70, 0.005), Vector2(r * 0.52, 0.013)], 24)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			bolt(k, Vector3(x * r * 0.76, -0.006, z * r * 0.76), Vector3.DOWN, 0.0040)
	var hub := Vector3(0, -(0.022 + r), r * 0.45)
	for s: float in [-1.0, 1.0]:
		iron(k)
		var p := PackedVector2Array([Vector2(-r * 0.55, -0.014), Vector2(r * 0.55, -0.014), Vector2(r * 0.72, hub.y - r * 0.05), Vector2(r * 0.55, hub.y - r * 0.24), Vector2(r * 0.30, hub.y - r * 0.18)])
		ToolParts.plate(k, p, Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(s * r * 0.46, 0, 0)), 0.0020, 0.0006)
		bolt(k, hub + Vector3(s * (r * 0.46 + 0.002), 0, 0), Vector3(s, 0, 0), r * 0.17)
	rubber(k)
	ToolParts.turned(k, hub, Vector3.RIGHT, [Vector2(r * 0.70, -r * 0.33), Vector2(r * 0.94, -r * 0.33), Vector2(r, -r * 0.20), Vector2(r, r * 0.20), Vector2(r * 0.94, r * 0.33), Vector2(r * 0.70, r * 0.33)], 32)
	k.tone = Craft.tone(Craft.SHELL, 9)
	for s: float in [-1.0, 1.0]:
		ToolParts.turned(k, hub, Vector3(s, 0, 0), [Vector2(r * 0.72, r * 0.30), Vector2(r * 0.62, r * 0.22), Vector2(r * 0.34, r * 0.22), Vector2(r * 0.28, r * 0.36), Vector2(0, r * 0.36)], 24)
	k.tone = Craft.tone(Craft.SHELL, 19)              # Feststeller
	k.box(Vector3(0, -0.026, -r * 0.72), Vector3(r * 0.62, 0.005, r * 0.62), Basis(Vector3.RIGHT, -0.45), 0.0015)
	k.xf = was


# --- Stein ---

## Stahlpalette mit Holzbelag, seitliche Bügel, zwei Zurrgurte mit Ratschen
static func stones(k: MeshKit) -> void:
	for z: float in [-0.52, -0.12, 0.279]:             # Kufen als U-Profil
		iron(k)
		box(k, -0.72, 0.88, 0.036, 0.044, z - 0.045, z + 0.045, 0.002)
		box(k, -0.72, 0.88, 0.044, 0.118, z - 0.006, z + 0.006, 0.002)
		box(k, -0.72, 0.88, 0.112, 0.120, z - 0.045, z + 0.045, 0.002)
		for x: float in [-0.70, -0.30, 0.08, 0.46, 0.86]:
			box(k, x - 0.004, x + 0.004, 0.044, 0.112, z - 0.042, z + 0.042, 0.001)
	dark(k)
	for x: float in [-0.728, 0.888]:                  # Kopfträger mit Taschen für den Stapler
		box(k, x - 0.006, x + 0.006, 0.100, 0.158, -0.600, 0.362, 0.002)
		for z: float in [-0.32, 0.08]:
			box(k, x - 0.010, x + 0.010, 0.044, 0.108, z - 0.105, z - 0.092, 0.002)
			box(k, x - 0.010, x + 0.010, 0.044, 0.108, z + 0.092, z + 0.105, 0.002)
	for i in 10:                                      # Bohlen
		var x := -0.641 + i * 0.1603
		k.tone = Craft.tone(Craft.WOOD, 8 if i in [2, 6] else 21)
		k.box(Vector3(x, 0.138, -0.119), Vector3(0.143, 0.036, 0.955 + 0.006 * (i * 7 % 3)), Basis(Vector3.UP, 0.006 * ((i * 5 % 3) - 1)), 0.004, Vector2(i * 0.37, i * 0.71))
		for z: float in [-0.52, -0.12, 0.279]:
			for s: float in [-0.035, 0.035]:
				if z > 0.2 or z < -0.5:
					iron(k)
					ToolParts.turned(k, Vector3(x + s, 0.156, z), Vector3.UP, [Vector2(0.0055, 0), Vector2(0.0045, 0.0012), Vector2(0, 0.0016)], 10)
	for x: float in [-0.700, 0.859]:                  # Bügel mit Sprossen, unten in Hülsen gesteckt
		orange(k)
		var p := PackedVector3Array([Vector3(x, 0.10, 0.379)])
		for i in 7:
			var a := PI * 0.5 * i / 6
			p.append(Vector3(x, 1.03 + sin(a) * 0.08, 0.299 + cos(a) * 0.08))
		for i in 7:
			var a := PI * 0.5 * (1.0 + i / 6.0)
			p.append(Vector3(x, 1.03 + sin(a) * 0.08, -0.545 + cos(a) * 0.08))
		p.append(Vector3(x, 0.10, -0.625))
		k.tube(p, 0.0205, 18)
		for y: float in [0.42, 0.76]:
			k.tube(PackedVector3Array([Vector3(x, y, -0.625), Vector3(x, y, 0.379)]), 0.0135, 14)
			for z: float in [-0.625, 0.379]:          # Schweißnaht
				k.lathe(Vector3(x, y - 0.024, z), [Vector2(0.0205, 0), Vector2(0.0235, 0.008), Vector2(0.0240, 0.024), Vector2(0.0235, 0.040), Vector2(0.0205, 0.048)], 18)
		for z: float in [-0.625, 0.379]:
			iron(k)
			k.lathe(Vector3(x, 0.052, z), [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.028, 0.130), Vector2(0.0215, 0.134)], 20)
			k.box(Vector3(x, 0.112, z + (0.030 if z < 0.0 else -0.030)), Vector3(0.060, 0.070, 0.012), Basis(), 0.002)
			bolt(k, Vector3(x, 0.150, z) + Vector3(-0.028 if x < 0.0 else 0.028, 0, 0), Vector3(signf(x), 0, 0), 0.0070)
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.4)      # Griffschlauch oben
		k.tube(PackedVector3Array([Vector3(x, 1.11, -0.26), Vector3(x, 1.11, 0.02)]), 0.0245, 18)
	# Zurrgurte über den hohen Teil des Stapels, vorn schräg über die Stufe
	for x: float in [-0.42, 0.08]:
		var path := PackedVector2Array([Vector2(-0.560, 0.125), Vector2(-0.5365, 0.180), Vector2(-0.5365, 0.925), Vector2(-0.525, 0.9385), Vector2(-0.155, 0.9385), Vector2(-0.140, 0.930), Vector2(0.243, 0.682), Vector2(0.2565, 0.664), Vector2(0.2565, 0.180), Vector2(0.300, 0.125)])
		k.tone = Craft.tone(Craft.CLOTH, 5)
		_strap(k, path, x, 0.025, 0.0016)
		k.tone = Craft.tone(Craft.SHELL, 7)            # Kantenschoner
		for q: Array in [[-0.532, 0.934, -1.0], [0.252, 0.671, 1.0]]:
			box(k, x - 0.045, x + 0.045, q[1] - 0.060, q[1] + 0.003, q[0] + (0.0 if q[2] > 0 else -0.003), q[0] + (0.003 if q[2] > 0 else 0.0), 0.001)
			box(k, x - 0.045, x + 0.045, q[1], q[1] + 0.003, q[0] - (0.060 if q[2] > 0 else 0.003), q[0] + (0.003 if q[2] > 0 else 0.060), 0.001)
		# Ratsche
		var c := Vector3(x, 0.47, 0.262)
		bright(k)
		for s: float in [-1.0, 1.0]:
			box(k, x + s * 0.030 - 0.0015, x + s * 0.030 + 0.0015, c.y - 0.075, c.y + 0.050, c.z, c.z + 0.026, 0.0008)
			strut(k, c + Vector3(s * 0.036, 0.0, 0.016), c + Vector3(s * 0.036, 0.115, 0.034), 0.018, 0.003, Vector3(s, 0, 0), 0.001)
			ToolParts.turned(k, c + Vector3(s * 0.038, 0, 0.016), Vector3(s, 0, 0), [Vector2(0.016, -0.004), Vector2(0.016, 0.0), Vector2(0.006, 0.002), Vector2(0, 0.002)], 12)
		ToolParts.turned(k, c + Vector3(0, 0, 0.016), Vector3.RIGHT, [Vector2(0, -0.036), Vector2(0.008, -0.036), Vector2(0.008, 0.036), Vector2(0, 0.036)], 14)
		k.tone = Craft.tone(Craft.CLOTH, 5)
		ToolParts.turned(k, c + Vector3(0, 0, 0.016), Vector3.RIGHT, [Vector2(0, -0.025), Vector2(0.015, -0.025), Vector2(0.015, 0.025), Vector2(0, 0.025)], 16)
		rubber(k)
		k.tube(PackedVector3Array([c + Vector3(-0.038, 0.115, 0.034), c + Vector3(0.038, 0.115, 0.034)]), 0.0095, 12)
		iron(k)                                       # Haken an der Kufe
		k.tube(PackedVector3Array([Vector3(x, 0.17, 0.262), Vector3(x, 0.125, 0.300), Vector3(x, 0.100, 0.318), Vector3(x, 0.088, 0.306), Vector3(x, 0.096, 0.290)]), 0.0050, 8)


## Gurt entlang path (z, y) bei x
static func _strap(k: MeshKit, path: PackedVector2Array, x: float, half: float, thick: float) -> void:
	for i in path.size() - 1:
		var a := Vector3(x, path[i].y, path[i].x)
		var b := Vector3(x, path[i + 1].y, path[i + 1].x)
		var out := Vector3.RIGHT.cross(b - a).normalized()
		strut(k, a, b, half * 2.0, thick * 2.0, out, 0.0006)


# --- Holz ---

## Kragarmregal: gelochte Ständer, konische Arme, Auskreuzung. Balken und Dielen gebündelt mit Stahlband
static func wood(k: MeshKit) -> void:
	for z: float in [-0.62, 0.62]:
		dark(k)                                       # Ständer als Doppel-T
		box(k, 0.356, 0.366, 0.045, 1.290, z - 0.045, z + 0.045, 0.002)
		box(k, 0.434, 0.444, 0.045, 1.290, z - 0.045, z + 0.045, 0.002)
		box(k, 0.366, 0.434, 0.045, 1.290, z - 0.006, z + 0.006, 0.001)
		slots(k, Vector3(0.3555, 0.18, z - 0.026), Vector3(0.3555, 1.26, z - 0.026), 18, 0.030, 0.011, Vector3.LEFT)
		slots(k, Vector3(0.3555, 0.18, z + 0.026), Vector3(0.3555, 1.26, z + 0.026), 18, 0.030, 0.011, Vector3.LEFT)
		slots(k, Vector3(0.4445, 0.18, z - 0.026), Vector3(0.4445, 1.26, z - 0.026), 18, 0.030, 0.011, Vector3.RIGHT)
		slots(k, Vector3(0.4445, 0.18, z + 0.026), Vector3(0.4445, 1.26, z + 0.026), 18, 0.030, 0.011, Vector3.RIGHT)
		k.tone = Craft.tone(Craft.SHELL, 5)
		box(k, 0.350, 0.450, 1.286, 1.302, z - 0.051, z + 0.051, 0.005)
		dark(k)                                       # Fußträger
		box(k, -0.44, 0.48, 0.044, 0.052, z - 0.050, z + 0.050, 0.002)
		box(k, -0.44, 0.48, 0.112, 0.120, z - 0.050, z + 0.050, 0.002)
		box(k, -0.44, 0.48, 0.052, 0.112, z - 0.006, z + 0.006, 0.001)
		for x: float in [-0.436, -0.18, 0.08, 0.476]:
			box(k, x - 0.004, x + 0.004, 0.052, 0.112, z - 0.047, z + 0.047, 0.001)
		foot(k, Vector3(-0.36, 0.034, z), 0.13, 0.19)
		foot(k, Vector3(0.40, 0.034, z), 0.15, 0.19)
		dark(k)
		gusset(k, Vector3(0.356, 0.120, z), Vector3(-0.030, 0, 0), Vector3(0, 0.030, 0), 0.004)
		gusset(k, Vector3(0.444, 0.120, z), Vector3(0.034, 0, 0), Vector3(0, 0.12, 0), 0.004)
		# Arm, nach vorn schmaler, auf einer Kopfplatte verschraubt
		orange(k)
		for s: float in [-1.0, 1.0]:
			ToolParts.plate(k, PackedVector2Array([Vector2(0.352, 0.560), Vector2(0.352, 0.684), Vector2(-0.420, 0.684), Vector2(-0.420, 0.645)]), Transform3D(Basis(), Vector3(0, 0, z + s * 0.026)), 0.003, 0.001)
		box(k, -0.425, 0.352, 0.678, 0.686, z - 0.030, z + 0.030, 0.002)
		box(k, 0.342, 0.354, 0.535, 0.715, z - 0.044, z + 0.044, 0.002)
		for y: float in [0.553, 0.700]:
			for s: float in [-1.0, 1.0]:
				bolt(k, Vector3(0.342, y, z + s * 0.034), Vector3.LEFT, 0.0065)
		orange(k)                                     # Endanschläge
		box(k, -0.432, -0.418, 0.640, 0.765, z - 0.030, z + 0.030, 0.003)
		gusset(k, Vector3(-0.432, 0.660, z), Vector3(0.0, 0.080, 0), Vector3(-0.022, 0, 0), 0.004)
		box(k, -0.424, -0.394, 0.110, 0.215, z - 0.030, z + 0.030, 0.004)
		k.tone = Craft.tone(Craft.SHELL, 7)
		box(k, -0.436, -0.414, 0.762, 0.774, z - 0.034, z + 0.034, 0.003)
	# Riegel und Auskreuzung mit Spannschloss
	dark(k)
	box(k, 0.400, 0.440, 1.165, 1.235, -0.575, 0.575, 0.004)
	box(k, 0.400, 0.440, 0.165, 0.205, -0.575, 0.575, 0.004)
	for s: float in [-1.0, 1.0]:
		iron(k)
		strut(k, Vector3(0.424 + s * 0.004, 0.225, -0.560 * s), Vector3(0.424 + s * 0.004, 1.150, 0.560 * s), 0.028, 0.004, Vector3.RIGHT, 0.001)
		for y: float in [0.235, 1.140]:
			var z := (-0.550 if y < 0.5 else 0.550) * s
			bolt(k, Vector3(0.430 + s * 0.004, y, z), Vector3.RIGHT, 0.0070)
	iron(k)
	ToolParts.turned(k, Vector3(0.418, 0.688, 0), Vector3.RIGHT, [Vector2(0, 0), Vector2(0.050, 0), Vector2(0.050, 0.020), Vector2(0.044, 0.024), Vector2(0, 0.024)], 28)
	bolt(k, Vector3(0.442, 0.688, 0), Vector3.RIGHT, 0.0095)
	# Traglastschild am Riegel
	k.tone = Craft.tone(Craft.LACQUER, 17)
	# Balken, Stirnseiten farbig versiegelt
	for i in 12:
		var y := 0.1945 + (i / 4) * 0.1440
		var x := -0.2895 + (i % 4) * 0.1778
		var o := 0.034 * sin(i * 2.7)
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(x, y, o), Vector3(0.168, 0.136, 1.95), Basis(Vector3.UP, 0.0022 * sin(i * 4.1)), 0.005, Vector2(i * 0.31, i * 0.77))
		k.tone = Craft.tone(Craft.LACQUER, 19 if i % 5 != 2 else 18)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(x, y, o + s * 0.9752), Vector3(0.158, 0.126, 0.0012), Basis(), 0.0004)
	# Dielen auf Stapelleisten
	for i in 14:
		var y := 0.7110 + (i / 3) * 0.0530
		var x := -0.2600 + (i % 3) * 0.2350
		var o := 0.030 * sin(i * 1.9 + 1.0)
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(x, y, o), Vector3(0.226, 0.040, 1.95), Basis(Vector3.UP, 0.0025 * sin(i * 3.3)), 0.003, Vector2(i * 0.43 + 0.2, i * 0.59))
	for l in 4:
		for z: float in [-0.82, -0.28, 0.28, 0.82]:
			k.tone = Craft.tone(Craft.WOOD, 8)
			k.box(Vector3(-0.025, 0.7375 + l * 0.0530, z), Vector3(0.690, 0.0132, 0.030), Basis(), 0.001, Vector2(l * 0.3, z))
	for z: float in [-0.44, 0.44]:
		band(k, [-0.3745, 0.3290, 0.1255, 0.5515], z)
		band(k, [-0.3745, 0.3240, 0.6895, 0.8910], z)


# --- Schrauben ---

const FACE := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))      ## -z der Helfer zeigt nach -x

static func screws(k: MeshKit) -> void:
	# Korpus
	dark(k)
	box(k, -0.140, 0.374, 0.075, 0.572, -0.386, 0.386, 0.004)
	box(k, -0.168, 0.376, 0.566, 0.584, -0.396, 0.396, 0.005)
	black(k)
	box(k, -0.120, 0.360, 0.036, 0.080, -0.365, 0.365, 0.003)
	for s: float in [-1.0, 1.0]:
		dark(k)                                       # Seitenwand mit Rahmen und Kiemen
		box(k, -0.140, 0.374, 0.076, 0.100, s * 0.390 - 0.006, s * 0.390 + 0.006, 0.002)
		box(k, -0.140, 0.374, 0.546, 0.570, s * 0.390 - 0.006, s * 0.390 + 0.006, 0.002)
		box(k, -0.140, -0.112, 0.090, 0.560, s * 0.390 - 0.006, s * 0.390 + 0.006, 0.002)
		box(k, 0.346, 0.374, 0.090, 0.560, s * 0.390 - 0.006, s * 0.390 + 0.006, 0.002)
		for i in 7:
			k.box(Vector3(0.117, 0.390 + i * 0.020, s * 0.387), Vector3(0.24, 0.012, 0.012), Basis(Vector3.RIGHT, s * 0.5), 0.002)
		for q: Vector2 in [Vector2(-0.126, 0.088), Vector2(-0.126, 0.558), Vector2(0.360, 0.088), Vector2(0.360, 0.558)]:
			ToolParts.screw(k, Vector3(q.x, q.y, s * 0.396), Vector3(0, 0, s), 0.0050)
		k.tone = Craft.tone(Craft.RUBBER, 7)           # Griff zum Schieben
		k.tube(PackedVector3Array([Vector3(0.02, 0.250, s * 0.392), Vector3(0.02, 0.250, s * 0.425), Vector3(0.21, 0.250, s * 0.425), Vector3(0.21, 0.250, s * 0.392)]), 0.0085, 12)
	var was := k.xf
	k.xf = was * Transform3D(FACE, Vector3.ZERO)
	drawer(k, -0.369, 0.369, 0.084, 0.316, -0.166, 9)
	drawer(k, -0.369, 0.369, 0.328, 0.560, -0.166, 9, true)
	# Rückwand: Rahmen und Reihen von Laschen, an denen die Kästen hängen
	dark(k)
	box(k, -0.375, 0.375, 0.584, 1.400, 0.390, 0.412, 0.002)
	for s: float in [-1.0, 1.0]:
		box(k, s * 0.388 - 0.013, s * 0.388 + 0.013, 0.060, 1.420, 0.374, 0.424, 0.004)
		for y: float in [0.65, 0.98, 1.38]:
			ToolParts.screw(k, Vector3(s * 0.388, y, 0.374), Vector3.FORWARD, 0.0055)
		dark(k)
	box(k, -0.400, 0.400, 1.396, 1.424, 0.372, 0.426, 0.005)
	for r in 11:
		var y := 0.640 + r * 0.072
		for i in 9:
			var x := -0.328 + i * 0.082
			dark(k)
			k.box(Vector3(x, y, 0.386), Vector3(0.058, 0.014, 0.006), Basis(Vector3.RIGHT, 0.35), 0.0015)
			black(k)
			k.box(Vector3(x, y + 0.009, 0.3893), Vector3(0.058, 0.005, 0.0016), Basis(), 0.0004)
	for s: float in [-1.0, 1.0]:                      # hinten: Versteifungen
		dark(k)
		box(k, s * 0.18 - 0.015, s * 0.18 + 0.015, 0.09, 1.390, 0.410, 0.424, 0.003)
	# Kästen
	for z: float in [-0.189, 0.189]:
		tray(k, Vector3(z, 0.590, 0.040), 0.360, 0.348, 0.156, 0.098, 6)
	for row: Array in [[0.870, 0.239], [1.130, 0.269]]:
		for x: float in [-0.253, 0.0, 0.253]:
			tray(k, Vector3(x, row[0], row[1]), 0.238, 0.252, 0.158, 0.098, 6)
		bright(k)                                     # Schiene unter der Reihe
		box(k, -0.370, 0.370, row[0] - 0.012, row[0] - 0.002, row[1] - 0.09, 0.390, 0.002)
		for s: float in [-1.0, 1.0]:
			iron(k)
			gusset(k, Vector3(s * 0.300, row[0] - 0.012, 0.390), Vector3(0, 0, row[1] - 0.09 - 0.390), Vector3(0, -0.11, 0), 0.002)
	# Schäufelchen am Haken
	iron(k)
	k.tube(PackedVector3Array([Vector3(-0.30, 1.352, 0.390), Vector3(-0.30, 1.348, 0.345), Vector3(-0.30, 1.362, 0.340)]), 0.0025, 8)
	k.xf = was


# --- Glas ---

static func glass(k: MeshKit) -> void:
	for z: float in [-0.42, 0.42]:
		dark(k)
		box(k, -0.314, -0.246, 0.060, 1.845, z - 0.034, z + 0.034, 0.006)
		box(k, -0.375, 0.375, 0.046, 0.104, z - 0.040, z + 0.040, 0.005)
		slots(k, Vector3(-0.2455, 0.20, z), Vector3(-0.2455, 1.70, z), 22, 0.030, 0.012, Vector3.RIGHT)
		slots(k, Vector3(-0.3145, 0.20, z), Vector3(-0.3145, 1.70, z), 22, 0.030, 0.012, Vector3.LEFT)
		foot(k, Vector3(-0.335, 0.034, z), 0.14, 0.15)
		foot(k, Vector3(0.300, 0.034, z), 0.13, 0.15)
		k.tone = Craft.tone(Craft.SHELL, 7)
		for s: float in [-1.0, 1.0]:
			box(k, s * 0.378 - 0.006, s * 0.378 + 0.006, 0.044, 0.106, z - 0.043, z + 0.043, 0.003)
		dark(k)
		for s: float in [-1.0, 1.0]:                   # Knotenbleche beiderseits, verschraubt
			var n := z + s * 0.037
			ToolParts.plate(k, PackedVector2Array([Vector2(-0.330, 0.060), Vector2(-0.110, 0.060), Vector2(-0.110, 0.085), Vector2(-0.225, 0.260), Vector2(-0.330, 0.260)]), Transform3D(Basis(), Vector3(0, 0, n)), 0.003, 0.001)
			for q: Vector2 in [Vector2(-0.296, 0.235), Vector2(-0.262, 0.235), Vector2(-0.296, 0.085), Vector2(-0.150, 0.078)]:
				bolt(k, Vector3(q.x, q.y, n + s * 0.003), Vector3(0, 0, s), 0.0065)
			dark(k)
		# Auflage mit Gummirippen, vorn der Anschlag
		orange(k)
		box(k, -0.240, 0.366, 0.100, 0.110, z - 0.036, z + 0.036, 0.002)
		box(k, 0.334, 0.350, 0.100, 0.222, z - 0.036, z + 0.036, 0.004)
		gusset(k, Vector3(0.350, 0.108, z), Vector3(0, 0.095, 0), Vector3(0.024, 0, 0), 0.004)
		rubber(k)
		for i in 14:
			box(k, -0.225 + i * 0.039, -0.200 + i * 0.039, 0.109, 0.1175, z - 0.032, z + 0.032, 0.003)
		box(k, 0.327, 0.335, 0.118, 0.218, z - 0.033, z + 0.033, 0.003)
		for y: float in [0.42, 0.90, 1.40, 1.68]:       # Puffer am Ständer
			ToolParts.turned(k, Vector3(-0.246, y, z), Vector3.RIGHT, [Vector2(0.022, 0), Vector2(0.022, 0.004), Vector2(0.018, 0.010), Vector2(0.010, 0.012), Vector2(0, 0.012)], 18)
	for q: Array in [[1.765, 1.838, 0.034], [0.866, 0.934, 0.022]]:
		dark(k)
		box(k, -0.280 - q[2], -0.280 + q[2], q[0], q[1], -0.460 if q[0] > 1.0 else -0.386, 0.460 if q[0] > 1.0 else 0.386, 0.005)
		for z: float in [-0.360, 0.360]:
			gusset(k, Vector3(-0.280, q[0], signf(z) * 0.386), Vector3(0, 0, -signf(z) * 0.075), Vector3(0, -0.075, 0), 0.004)
	k.tone = Craft.tone(Craft.SHELL, 5)
	for z: float in [-0.463, 0.463]:
		box(k, -0.318, -0.242, 1.761, 1.842, z - 0.004, z + 0.004, 0.003)
	for s: float in [-1.0, 1.0]:                      # Spannseile hinten über Kreuz
		k.tone = Craft.tone(Craft.STEEL, 1)
		for q: Array in [[0.30, 0.86], [0.94, 1.76]]:
			var a := Vector3(-0.292 - s * 0.004, q[0], -0.380 * s)
			var b := Vector3(-0.292 - s * 0.004, q[1], 0.380 * s)
			k.tube(PackedVector3Array([a, b]), 0.0035, 8)
			var m := a.lerp(b, 0.30)
			ToolParts.turned(k, m, b - a, [Vector2(0.0035, -0.045), Vector2(0.0085, -0.040), Vector2(0.0085, 0.040), Vector2(0.0035, 0.045)], 6)
	# Saugheber hängt außen am Ständer
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.tube(PackedVector3Array([Vector3(-0.280, 1.34, 0.450), Vector3(-0.280, 1.335, 0.520), Vector3(-0.280, 1.360, 0.530)]), 0.0045, 8)
	k.tone = Craft.tone(Craft.SHELL, 5)
	k.tube(PackedVector3Array([Vector3(-0.280, 1.36, 0.505), Vector3(-0.280, 1.08, 0.505)]), 0.0165, 16)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
	k.tube(PackedVector3Array([Vector3(-0.280, 1.275, 0.505), Vector3(-0.280, 1.165, 0.505)]), 0.0190, 16)
	for y: float in [1.37, 1.07]:
		k.tone = Craft.tone(Craft.SHELL, 5)
		ToolParts.turned(k, Vector3(-0.280, y, 0.468), Vector3.BACK, [Vector2(0.050, 0), Vector2(0.046, 0.010), Vector2(0.030, 0.026), Vector2(0.026, 0.050), Vector2(0.018, 0.056), Vector2(0, 0.056)], 32)
		rubber(k)
		ToolParts.turned(k, Vector3(-0.280, y, 0.468), Vector3.FORWARD, [Vector2(0.050, 0), Vector2(0.060, 0.002), Vector2(0.063, 0.008), Vector2(0.060, 0.010), Vector2(0.045, 0.004), Vector2(0, 0.002)], 32)
		k.tone = Craft.tone(Craft.SHELL, 7)
		k.box(Vector3(-0.280, y + 0.012, 0.530), Vector3(0.014, 0.060, 0.010), Basis(Vector3.RIGHT, 0.15), 0.003)


# --- Schilder ---

## Pfosten mit Fuß und Kabel, Kasten mit Rahmen, Dach und Kühlrippen. w: halbe Breite
static func board(k: MeshKit, w: float) -> void:
	dark(k)
	box(k, -0.027, 0.027, 0.030, 1.553, -0.022, 0.022, 0.006)
	black(k)                                          # Nuten im Aluprofil
	for s: float in [-1.0, 1.0]:
		box(k, -0.004, 0.004, 0.13, 1.545, s * 0.022 - 0.0008, s * 0.022 + 0.0008, 0.0002)
		box(k, s * 0.027 - 0.0008, s * 0.027 + 0.0008, 0.13, 1.545, -0.004, 0.004, 0.0002)
	foot(k, Vector3(0, 0.029, 0), 0.250, 0.250)
	dark(k)
	for s: float in [-1.0, 1.0]:
		gusset(k, Vector3(s * 0.027, 0.039, 0), Vector3(s * 0.062, 0, 0), Vector3(0, 0.105, 0), 0.003)
		gusset(k, Vector3(0, 0.039, s * 0.022), Vector3(0, 0, s * 0.062), Vector3(0, 0.105, 0), 0.003)
		gusset(k, Vector3(s * 0.027, 1.552, 0), Vector3(s * 0.090, 0, 0), Vector3(0, -0.090, 0), 0.003)
	# Kasten: Kern, davor beidseitig ein Rahmen, der die Leuchtfläche fasst
	black(k)
	box(k, -w + 0.004, w - 0.004, 1.553, 1.885, -0.0255, 0.0255, 0.003)
	dark(k)
	for s: float in [-1.0, 1.0]:
		var z0 := minf(s * 0.020, s * 0.037)
		var z1 := maxf(s * 0.020, s * 0.037)
		box(k, -w, w, 1.876, 1.892, z0, z1, 0.004)
		box(k, -w, w, 1.546, 1.563, z0, z1, 0.004)
		box(k, -w, -w + 0.017, 1.560, 1.880, z0, z1, 0.004)
		box(k, w - 0.017, w, 1.560, 1.880, z0, z1, 0.004)
		for x: float in [-w + 0.0085, w - 0.0085]:
			for y: float in [1.5545, 1.8840]:
				ToolParts.screw(k, Vector3(x, y, s * 0.037), Vector3(0, 0, s), 0.0036)
		k.tone = Craft.tone(Craft.SHELL, 7)            # Endkappen mit Kühlschlitzen
		box(k, s * w - 0.008, s * w + 0.008, 1.540, 1.898, -0.040, 0.040, 0.006)
		slots(k, Vector3(s * (w + 0.008), 1.62, 0), Vector3(s * (w + 0.008), 1.82, 0), 9, 0.007, 0.048, Vector3(s, 0, 0))
		dark(k)
	k.tone = Craft.tone(Craft.LACQUER, 17)            # Wetterdach, leicht überstehend
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, 1.9035, s * 0.030), Vector3(w * 2.0 + 0.036, 0.006, 0.066), Basis(Vector3.RIGHT, s * 0.16), 0.002)
	iron(k)
	k.tube(PackedVector3Array([Vector3(-w - 0.018, 1.9095, 0), Vector3(w + 0.018, 1.9095, 0)]), 0.0045, 8)
	for x: float in [-w * 0.6, w * 0.6]:              # Ösen zum Heben
		var ring := PackedVector3Array()
		for i in 14:
			var a := TAU * i / 14
			ring.append(Vector3(x + cos(a) * 0.012, 1.925 + sin(a) * 0.012, 0))
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.tube(ring, 0.0032, 8, true)
	# Anschlussdose und Kabel
	k.tone = Craft.tone(Craft.SHELL, 7)
	box(k, 0.026, 0.056, 0.98, 1.09, -0.030, 0.030, 0.004)
	ToolParts.screw(k, Vector3(0.056, 1.076, 0), Vector3.RIGHT, 0.0034)
	ToolParts.screw(k, Vector3(0.056, 0.994, 0), Vector3.RIGHT, 0.0034)
	rubber(k)
	var cord := PackedVector3Array()
	for i in 17:
		var t := i / 16.0
		cord.append(Vector3(0.044 + 0.035 * sin(t * PI), lerpf(1.088, 1.548, t), 0.010 * sin(t * TAU)))
	k.tube(cord, 0.0055, 10)
	k.tube(PackedVector3Array([Vector3(0.040, 0.985, 0), Vector3(0.036, 0.90, 0.002), Vector3(0.034, 0.30, 0), Vector3(0.040, 0.10, 0.010), Vector3(0.075, 0.045, 0.030), Vector3(0.120, 0.042, 0.050)]), 0.0055, 10)
	iron(k)
	for y: float in [0.30, 0.60, 0.88]:
		box(k, 0.026, 0.043, y - 0.006, y + 0.006, -0.010, 0.010, 0.002)
