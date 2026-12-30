class_name RigParts
extends RefCounted
## Turmkran und Gerüst in einzelnen Stücken aus Geometrie. Mast und Ausleger sind je nach Baustelle verschieden lang,
## deshalb gibt es ein Feld davon, das beim Aufstellen (gear.gd, yard.gd) aneinandergereiht wird. Gebacken mit tools/bake_craft.gd.

const BAY := 1.2                 ## Höhe eines Mastfelds
const SPAN := 1.5                ## Länge eines Auslegerfelds
const SIDES := [-1.0, 1.0]


static func paint(k: MeshKit) -> void: k.tone = Craft.tone(Craft.LACQUER, 17)


static func box(k: MeshKit, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.004) -> void:
	YardParts.box(k, minf(x0, x1), maxf(x0, x1), y0, y1, minf(z0, z1), maxf(z0, z1), bevel)


static func pipe(k: MeshKit, p: Array, r: float, sides := 12) -> void:
	k.tube(PackedVector3Array(p), r, sides)


# --- Kran ---

## Fundament: Betonplatte in Stahlrahmen, Mastfuß mit Ankerbolzen und Schrägstreben
static func crane_base(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.CAST, 22)
	box(k, -1.16, 1.16, 0.0, 0.36, -1.16, 1.16, 0.03)
	for s: float in SIDES:
		YardParts.dark(k)
		for y: float in [0.03, 0.33]:                 # U-Profil rundum
			box(k, -1.20, 1.20, y - 0.012, y + 0.012, s * 1.10, s * 1.20)
			box(k, s * 1.10, s * 1.20, y - 0.012, y + 0.012, -1.20, 1.20)
		box(k, -1.18, 1.18, 0.03, 0.33, s * 1.165, s * 1.180)
		box(k, s * 1.165, s * 1.180, 0.03, 0.33, -1.18, 1.18)
		for i in 7:
			var a := -1.05 + i * 0.35
			box(k, a - 0.008, a + 0.008, 0.04, 0.32, s * 1.17, s * 1.198, 0.002)
			box(k, s * 1.17, s * 1.198, 0.04, 0.32, a - 0.008, a + 0.008, 0.002)
		for q: float in SIDES:                        # Kranösen auf den Ecken
			YardParts.iron(k)
			k.box(Vector3(s * 1.03, 0.366, q * 1.03), Vector3(0.14, 0.014, 0.14), Basis(), 0.003)
			KitParts.hoop(k, Vector3(s * 1.03, 0.415, q * 1.03), Vector3(s, 0, -q), 0.040, 0.011, 20, 8)
			# Mastfuß
			var c := Vector3(s * 0.45, 0.0, q * 0.45)
			box(k, c.x - 0.17, c.x + 0.17, 0.358, 0.392, c.z - 0.17, c.z + 0.17, 0.005)
			for u: Vector2 in [Vector2(-0.12, -0.12), Vector2(0.12, -0.12), Vector2(-0.12, 0.12), Vector2(0.12, 0.12)]:
				ToolParts.turned(k, c + Vector3(u.x, 0.39, u.y), Vector3.UP, [Vector2(0.013, 0), Vector2(0.013, 0.062), Vector2(0, 0.064)], 10)
				YardParts.bolt(k, c + Vector3(u.x, 0.392, u.y), Vector3.UP, 0.024)
				YardParts.iron(k)
			for d: Vector3 in [Vector3(s, 0, 0), Vector3(0, 0, q), Vector3(-s, 0, 0), Vector3(0, 0, -q)]:
				YardParts.gusset(k, c + d * 0.050 + Vector3(0, 0.392, 0), d * 0.105, Vector3(0, 0.20, 0), 0.006)
		# Warnstreifen vorn und hinten
	for s: float in SIDES:
		for i in 8:
			k.tone = Craft.tone(Craft.LACQUER, 17 if i % 2 else 7)
			box(k, -0.40 + i * 0.10, -0.302 + i * 0.10, 0.12, 0.24, s * 1.178, s * 1.186, 0.001)
	# Schaltschrank am Fuß
	k.tone = Craft.tone(Craft.LACQUER, 9)
	box(k, 0.66, 1.02, 0.42, 1.18, 0.20, 0.42, 0.012)
	YardParts.dark(k)
	box(k, 0.64, 1.04, 1.18, 1.205, 0.17, 0.45, 0.006)
	for x: float in [0.70, 0.98]:
		box(k, x - 0.02, x + 0.02, 0.36, 0.43, 0.22, 0.40, 0.004)
	YardParts.black(k)
	GearParts.frame(k, Vector3(0.84, 0.80, 0.421), 0.165, 0.365, 0.006, -0.002, 0.002, 0.0006)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.8)
	box(k, 0.955, 0.975, 0.76, 0.86, 0.42, 0.444, 0.004)
	k.tone = Craft.tone(Craft.LACQUER, 19)
	ToolParts.turned(k, Vector3(0.75, 0.98, 0.42), Vector3.BACK, [Vector2(0.030, 0), Vector2(0.030, 0.012), Vector2(0.022, 0.016), Vector2(0.026, 0.030), Vector2(0.018, 0.038), Vector2(0, 0.040)], 24)
	YardParts.rubber(k)
	pipe(k, GearParts.bend([Vector3(0.66, 0.52, 0.30), Vector3(0.60, 0.50, 0.30), Vector3(0.56, 0.60, 0.24), Vector3(0.52, 0.90, 0.20), Vector3(0.52, 1.60, 0.20)], 5), 0.018, 10)


## Ein Mastfeld von y 0 bis BAY: Eckwinkel, Ringriegel, Diagonalen mit Knotenblechen, Stoß mit Schrauben, Leiter mit Rückenschutz
static func crane_bay(k: MeshKit) -> void:
	for x: float in SIDES:
		for z: float in SIDES:
			paint(k)
			box(k, x * 0.40, x * 0.50, 0.0, BAY, z * 0.488, z * 0.50, 0.003)
			box(k, x * 0.488, x * 0.50, 0.0, BAY, z * 0.40, z * 0.50, 0.003)
			box(k, x * 0.392, x * 0.508, -0.10, 0.10, z * 0.498, z * 0.510, 0.003)      # Laschen am Stoß
			box(k, x * 0.498, x * 0.510, -0.10, 0.10, z * 0.392, z * 0.508, 0.003)
			for y: float in [-0.062, 0.062]:
				YardParts.bolt(k, Vector3(x * 0.450, y, z * 0.510), Vector3(0, 0, z), 0.013)
				YardParts.bolt(k, Vector3(x * 0.510, y, z * 0.450), Vector3(x, 0, 0), 0.013)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		var was := k.xf
		k.xf = was * Transform3D(turn, Vector3.ZERO)
		paint(k)
		box(k, -0.45, 0.45, BAY - 0.030, BAY + 0.030, 0.462, 0.470, 0.002)
		box(k, -0.45, 0.45, BAY + 0.022, BAY + 0.030, 0.420, 0.470, 0.002)
		pipe(k, [Vector3(-0.44, 0.06, 0.476), Vector3(0.44, BAY - 0.06, 0.476)], 0.021, 12)
		for q: Array in [[Vector3(-0.402, 0.030, 0.476), 1.0], [Vector3(0.402, BAY - 0.030, 0.476), -1.0]]:
			YardParts.gusset(k, q[0], Vector3(q[1] * 0.13, 0, 0), Vector3(0, q[1] * 0.17, 0), 0.005)
		k.xf = was
	# Leiter innen, Sprossen alle 30 cm
	k.tone = Craft.tone(Craft.STEEL, 1, 0.7)
	for x: float in SIDES:
		box(k, x * 0.185, x * 0.200, 0.0, BAY, -0.400, -0.350, 0.003)
	for i in 4:
		pipe(k, [Vector3(-0.19, 0.15 + i * 0.30, -0.375), Vector3(0.19, 0.15 + i * 0.30, -0.375)], 0.011, 8)
	YardParts.iron(k)
	for x: float in SIDES:
		box(k, x * 0.185, x * 0.200, BAY - 0.030, BAY + 0.005, -0.470, -0.395, 0.002)
	var hoop := []
	for i in 13:
		var a := PI * i / 12.0
		hoop.append(Vector3(-cos(a) * 0.255, 0.75, -0.350 + sin(a) * 0.62))
	KitParts.strap(k, hoop, 0.034, 0.005, Vector3.UP)
	for i: int in [3, 6, 9]:
		var p: Vector3 = hoop[i]
		box(k, p.x - 0.014, p.x + 0.014, 0.0, BAY, p.z - 0.0035, p.z + 0.0035, 0.001)
	YardParts.rubber(k)                               # Stromkabel in Schellen
	pipe(k, [Vector3(0.40, 0.0, 0.18), Vector3(0.40, BAY, 0.18)], 0.018, 10)
	YardParts.iron(k)
	box(k, 0.376, 0.470, BAY - 0.028, BAY - 0.006, 0.150, 0.210, 0.003)


## Drehkranz, Turmspitze, Gegenausleger mit Bühne, Hubwinde, Ballast und Kabine. Der Ausleger zeigt nach -z
static func crane_head(k: MeshKit) -> void:
	# Drehkranz mit Schraubenkranz und Zahnring
	YardParts.dark(k)
	k.lathe(Vector3.ZERO, [Vector2(0.50, -0.080), Vector2(0.62, -0.078), Vector2(0.62, -0.040), Vector2(0.50, -0.038)], 56)
	k.lathe(Vector3.ZERO, [Vector2(0.50, 0.020), Vector2(0.62, 0.022), Vector2(0.62, 0.052), Vector2(0, 0.054)], 56)
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0.50, -0.040), Vector2(0.575, -0.038), Vector2(0.575, 0.022), Vector2(0.50, 0.024)], 56)
	for i in 56:
		var a := TAU * i / 56.0
		k.box(Vector3(cos(a) * 0.578, -0.008, sin(a) * 0.578), Vector3(0.026, 0.046, 0.030), Basis(Vector3.UP, -a), 0.004)
	for i in 24:
		var a := TAU * i / 24.0
		YardParts.bolt(k, Vector3(cos(a) * 0.600, 0.052, sin(a) * 0.600), Vector3.UP, 0.011)
	# Turmspitze: vier Rohre laufen zusammen, dazwischen Riegel, oben der Bolzen für die Abspannung
	paint(k)
	for x: float in SIDES:
		pipe(k, [Vector3(x * 0.40, 0.10, -0.42), Vector3(x * 0.07, 3.36, -0.02)], 0.045, 14)
		pipe(k, [Vector3(x * 0.40, 0.10, 0.42), Vector3(x * 0.07, 3.36, 0.02)], 0.045, 14)
		for i in 4:
			var t := 0.10 + i * 0.215
			var u := t + 0.215
			pipe(k, [Vector3(x * lerpf(0.40, 0.07, t), lerpf(0.1, 3.36, t), lerpf(-0.42, -0.02, t)), Vector3(x * lerpf(0.40, 0.07, u), lerpf(0.1, 3.36, u), lerpf(0.42, 0.02, u))], 0.020, 10)
			for z: float in SIDES:
				pipe(k, [Vector3(-lerpf(0.40, 0.07, t), lerpf(0.1, 3.36, t), z * lerpf(0.42, 0.02, t)), Vector3(lerpf(0.40, 0.07, t), lerpf(0.1, 3.36, t), z * lerpf(0.42, 0.02, t))], 0.018, 10)
		box(k, x * 0.070, x * 0.085, 3.27, 3.50, -0.13, 0.13, 0.005)
	YardParts.bolt(k, Vector3(0.085, 3.40, 0), Vector3.RIGHT, 0.032)
	YardParts.bolt(k, Vector3(-0.085, 3.40, 0), Vector3.LEFT, 0.032)
	YardParts.iron(k)
	pipe(k, [Vector3(-0.08, 3.40, 0), Vector3(0.08, 3.40, 0)], 0.030, 16)
	pipe(k, [Vector3(0, 3.50, 0.0), Vector3(0, 4.05, 0.0)], 0.010, 8)
	k.tone = Craft.tone(Craft.GLOW, 13)
	k.lathe(Vector3(0, 3.50, 0.10), [Vector2(0.034, 0), Vector2(0.036, 0.030), Vector2(0.024, 0.058), Vector2(0, 0.066)], 18)
	# Gegenausleger: zwei Träger als Doppel-T, Querträger, Gitterrost, Geländer
	for x: float in SIDES:
		paint(k)
		box(k, x * 0.400 - 0.007, x * 0.400 + 0.007, 0.055, 0.215, 0.0, 8.0, 0.002)
		for y: float in [0.055, 0.215]:
			box(k, x * 0.400 - 0.050, x * 0.400 + 0.050, y - 0.008, y + 0.008, 0.0, 8.0, 0.002)
		for i in 9:
			paint(k)
			box(k, x * 0.735, x * 0.765, 0.18, 1.18, 0.88 + i * 0.86, 0.91 + i * 0.86, 0.003)
			box(k, x * 0.40, x * 0.765, 0.16, 0.20, 0.87 + i * 0.86, 0.92 + i * 0.86, 0.003)
		for y: float in [0.70, 1.18]:
			pipe(k, [Vector3(x * 0.75, y, 0.88), Vector3(x * 0.75, y, 7.80)], 0.018, 10)
		box(k, x * 0.752, x * 0.760, 0.20, 0.32, 0.88, 7.80, 0.002)
		YardParts.iron(k)                             # Rost neben den Trägern
		for i in 9:
			box(k, x * (0.455 + i * 0.034), x * (0.459 + i * 0.034), 0.196, 0.222, 0.88, 7.80, 0.0008)
		for i in 36:
			box(k, x * 0.452, x * 0.735, 0.214, 0.223, 0.95 + i * 0.19, 0.957 + i * 0.19, 0.0008)
	paint(k)
	for y: float in [0.70, 1.18]:
		pipe(k, [Vector3(-0.75, y, 7.80), Vector3(0.75, y, 7.80)], 0.018, 10)
	for i in 7:
		box(k, -0.40, 0.40, 0.075, 0.195, 0.60 + i * 1.20, 0.68 + i * 1.20, 0.004)
	# Ballast: drei Betonplatten in Haken
	for i in 3:
		k.tone = Craft.tone(Craft.CAST, 22)
		var z := 6.40 + i * 0.50
		box(k, -0.55, 0.55, -0.90, 0.05, z - 0.225, z + 0.225, 0.025)
		YardParts.black(k)
		box(k, -0.42, 0.42, -0.60, -0.58, z - 0.2275, z + 0.2275, 0.001)
		YardParts.iron(k)
		for x: float in SIDES:
			box(k, x * 0.33 - 0.035, x * 0.33 + 0.035, 0.03, 0.24, z - 0.10, z + 0.10, 0.004)
			YardParts.bolt(k, Vector3(x * 0.33, 0.24, z), Vector3.UP, 0.020)
			YardParts.iron(k)
	for i in 6:                                       # Warnschraffur an der Stirn
		k.tone = Craft.tone(Craft.LACQUER, 17 if i % 2 else 7)
		k.box(Vector3(-0.40 + i * 0.16, -0.30, 7.627), Vector3(0.10, 0.36, 0.006), Basis(Vector3.BACK, 0.5), 0.001)
	# Hubwinde: Trommel mit Seillagen, Motor mit Rippen, Bremse
	YardParts.dark(k)
	box(k, -0.36, 0.36, 0.222, 0.250, 3.55, 4.65, 0.004)
	for x: float in SIDES:
		ToolParts.plate(k, PackedVector2Array([Vector2(3.72, 0.25), Vector2(4.48, 0.25), Vector2(4.26, 0.70), Vector2(3.94, 0.70)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.31, 0, 0)), 0.012, 0.003)
		ToolParts.turned(k, Vector3(x * 0.270, 0.56, 4.10), Vector3.RIGHT, [Vector2(0.18, -0.012), Vector2(0.235, -0.012), Vector2(0.240, 0.0), Vector2(0.235, 0.012), Vector2(0.18, 0.012)], 40)
		YardParts.bolt(k, Vector3(x * 0.322, 0.56, 4.10), Vector3(x, 0, 0), 0.034)
		YardParts.dark(k)
	YardParts.iron(k)
	ToolParts.turned(k, Vector3(0, 0.56, 4.10), Vector3.RIGHT, [Vector2(0.150, -0.26), Vector2(0.150, 0.26)], 32)
	k.tone = Craft.tone(Craft.STEEL, 1)
	for i in 13:
		KitParts.hoop(k, Vector3(-0.246 + i * 0.041, 0.56, 4.10), Vector3.RIGHT, 0.160, 0.020, 28, 8)
	k.tone = Craft.tone(Craft.LACQUER, 4)
	ToolParts.turned(k, Vector3(-0.12, 0.40, 4.98), Vector3.RIGHT, [Vector2(0, -0.24), Vector2(0.10, -0.24), Vector2(0.13, -0.22), Vector2(0.13, 0.20), Vector2(0.10, 0.24), Vector2(0, 0.24)], 32)
	for i in 16:
		var a := TAU * i / 16.0
		k.box(Vector3(-0.13, 0.40 + cos(a) * 0.135, 4.98 + sin(a) * 0.135), Vector3(0.36, 0.030, 0.007), Basis(Vector3.RIGHT, a), 0.002)
	box(k, -0.20, -0.04, 0.52, 0.60, 4.90, 5.06, 0.008)
	YardParts.dark(k)
	box(k, 0.10, 0.34, 0.25, 0.56, 4.80, 5.16, 0.014)
	k.tone = Craft.tone(Craft.LACQUER, 9)              # Schaltschränke
	for z: float in [2.10, 2.64]:
		box(k, -0.34, 0.34, 0.24, 1.10, z - 0.23, z + 0.23, 0.012)
		YardParts.dark(k)
		box(k, -0.36, 0.36, 1.10, 1.13, z - 0.25, z + 0.25, 0.006)
		YardParts.black(k)
		for i in 6:
			box(k, 0.339, 0.345, 0.38 + i * 0.030, 0.395 + i * 0.030, z - 0.14, z + 0.14, 0.001)
		k.tone = Craft.tone(Craft.LACQUER, 9)
	# Abspannung nach hinten
	YardParts.iron(k)
	for x: float in SIDES:
		pipe(k, [Vector3(x * 0.05, 3.40, 0.02), Vector3(x * 0.38, 0.28, 7.55)], 0.020, 10)
		box(k, x * 0.38 - 0.012, x * 0.38 + 0.012, 0.21, 0.36, 7.46, 7.64, 0.004)
	_cabin(k)


## Kabine rechts neben dem Drehkranz: Blech bis Brusthöhe, Scheiben mit Gummi, Sitz, Wischer, Scheinwerfer, Klimagerät
static func _cabin(k: MeshKit) -> void:
	const X0 := 0.475
	const X1 := 1.425
	const Y0 := -0.975
	const Y1 := 0.275
	const Z0 := -1.20
	const Z1 := 0.0
	k.tone = Craft.tone(Craft.LACQUER, 9)
	box(k, X0, X1, Y0, Y0 + 0.06, Z0, Z1, 0.012)
	box(k, X0, X1, Y1 - 0.07, Y1, Z0, Z1, 0.020)
	box(k, X0, X1, Y0, Y0 + 0.34, Z1 - 0.03, Z1, 0.008)
	for x: float in [X0, X1]:                         # Seiten unten, Eckpfosten
		var s := 1.0 if x == X0 else -1.0
		box(k, x, x + s * 0.03, Y0, Y0 + 0.40, Z0 + 0.05, Z1, 0.008)
		for z: float in [Z0, Z1 - 0.06, -0.52]:
			box(k, x, x + s * 0.05, Y0 + 0.03, Y1 - 0.03, z, z + 0.06, 0.010)
	box(k, X0, X1, Y0, Y0 + 0.14, Z0, Z0 + 0.03, 0.008)
	k.tone = Craft.tone(Craft.LACQUER, 5)               # Zierstreifen
	for x: float in [X0 - 0.003, X1 + 0.003]:
		box(k, x - 0.003, x + 0.003, Y0 + 0.17, Y0 + 0.26, Z0 + 0.07, Z1 - 0.07, 0.001)
	# Scheiben, davor Dichtungen
	k.tone = Craft.tone(Craft.GLASS, 4)
	box(k, X0 + 0.05, X1 - 0.05, Y0 + 0.16, Y1 - 0.08, Z0 + 0.012, Z0 + 0.020, 0.001)
	box(k, X0 + 0.05, X1 - 0.05, Y0 + 0.36, Y1 - 0.08, Z1 - 0.022, Z1 - 0.014, 0.001)
	for x: float in [X0 + 0.018, X1 - 0.018]:
		for q: Array in [[Z0 + 0.06, -0.52], [-0.46, Z1 - 0.06]]:
			box(k, x - 0.004, x + 0.004, Y0 + 0.41, Y1 - 0.08, q[0], q[1], 0.001)
	YardParts.black(k)
	GearParts.frame(k, Vector3((X0 + X1) * 0.5, (Y0 + Y1) * 0.5 + 0.04, Z0 + 0.010), 0.420, 0.505, 0.018, -0.006, 0.006, 0.003)
	for x: float in SIDES:                            # Wischer
		pipe(k, GearParts.bend([Vector3(0.95 + x * 0.10, Y0 + 0.15, Z0 - 0.012), Vector3(0.95 + x * 0.14, Y0 + 0.40, Z0 - 0.020), Vector3(0.95 + x * 0.16, Y0 + 0.66, Z0 - 0.012)], 4), 0.006, 8)
		k.box(Vector3(0.95 + x * 0.165, Y0 + 0.60, Z0 - 0.004), Vector3(0.012, 0.42, 0.012), Basis(Vector3.BACK, -x * 0.06), 0.002)
	YardParts.dark(k)                                 # Tür mit Griff, Scharniere
	box(k, X1 - 0.001, X1 + 0.006, Y0 + 0.05, Y1 - 0.09, -0.475, -0.467, 0.001)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.9)
	pipe(k, GearParts.bend([Vector3(X1, Y0 + 0.44, -0.42), Vector3(X1 + 0.035, Y0 + 0.45, -0.42), Vector3(X1 + 0.040, Y0 + 0.52, -0.42), Vector3(X1 + 0.035, Y0 + 0.59, -0.42), Vector3(X1, Y0 + 0.60, -0.42)], 4), 0.008, 10)
	for y: float in [Y0 + 0.20, Y1 - 0.20]:
		pipe(k, [Vector3(X1 + 0.006, y - 0.05, -0.030), Vector3(X1 + 0.006, y + 0.05, -0.030)], 0.012, 10)
	# Halterung am Drehkranz, Dach mit Rinne und Klimagerät, Scheinwerfer
	YardParts.dark(k)
	for z: float in [-0.95, -0.25]:
		box(k, 0.30, 1.36, Y1, Y1 + 0.060, z - 0.035, z + 0.035, 0.004)
		YardParts.gusset(k, Vector3(X0, Y1 - 0.02, z), Vector3(-0.16, 0, 0), Vector3(0, -0.22, 0), 0.006)
	k.tone = Craft.tone(Craft.LACQUER, 9)
	box(k, 0.72, 1.20, Y1 + 0.060, Y1 + 0.25, -0.86, -0.34, 0.020)
	YardParts.black(k)
	for i in 7:
		box(k, 0.77, 1.15, Y1 + 0.090 + i * 0.019, Y1 + 0.100 + i * 0.019, -0.866, -0.858, 0.001)
	ToolParts.turned(k, Vector3(0.96, Y1 + 0.249, -0.60), Vector3.UP, [Vector2(0.17, 0), Vector2(0, 0.001)], 32)
	YardParts.iron(k)
	for r: float in [0.06, 0.11, 0.16]:
		KitParts.hoop(k, Vector3(0.96, Y1 + 0.256, -0.60), Vector3.UP, r, 0.004, 28, 6)
	for x: float in SIDES:
		var c := Vector3(0.95 + x * 0.34, Y0 - 0.02, Z0 + 0.06)
		YardParts.dark(k)
		ToolParts.turned(k, c, Vector3(0, -0.6, -1), [Vector2(0, -0.07), Vector2(0.04, -0.07), Vector2(0.065, -0.03), Vector2(0.075, 0.03), Vector2(0.070, 0.035), Vector2(0.062, 0.026)], 24)
		k.tone = Craft.tone(Craft.GLOW, 11)
		ToolParts.turned(k, c, Vector3(0, -0.6, -1), [Vector2(0.063, 0.024), Vector2(0, 0.030)], 24)


## Ein Auslegerfeld von z 0 bis -SPAN: Laufschienen unten, Obergurt, Streben mit Knotenblechen, Kreuz zwischen den Schienen
static func crane_jib(k: MeshKit) -> void:
	for x: float in SIDES:
		paint(k)
		box(k, x * 0.355, x * 0.445, 0.055, 0.067, -SPAN, 0.0, 0.002)
		box(k, x * 0.355, x * 0.445, 0.133, 0.145, -SPAN, 0.0, 0.002)
		box(k, x * 0.392, x * 0.408, 0.060, 0.140, -SPAN, 0.0, 0.002)
		for q: Array in [[0.0, -SPAN * 0.5], [-SPAN, -SPAN * 0.5]]:
			pipe(k, [Vector3(x * 0.392, 0.14, q[0]), Vector3(x * 0.030, 0.93, q[1])], 0.021, 12)
		YardParts.gusset(k, Vector3(x * 0.40, 0.140, 0.0), Vector3(0, 0, -0.12), Vector3(-x * 0.045, 0.10, 0), 0.004)
		YardParts.gusset(k, Vector3(x * 0.40, 0.140, -SPAN), Vector3(0, 0, 0.12), Vector3(-x * 0.045, 0.10, 0), 0.004)
		box(k, x * 0.410, x * 0.422, 0.062, 0.138, -0.11, 0.11, 0.002)      # Stoßlasche
		for z: float in [-0.07, 0.07]:
			YardParts.bolt(k, Vector3(x * 0.422, 0.100, z), Vector3(x, 0, 0), 0.012)
	paint(k)
	pipe(k, [Vector3(0, 0.95, 0), Vector3(0, 0.95, -SPAN)], 0.040, 16)
	box(k, -0.36, 0.36, 0.108, 0.142, -0.025, 0.025, 0.003)
	pipe(k, [Vector3(-0.35, 0.115, -0.03), Vector3(0.35, 0.115, -SPAN + 0.03)], 0.014, 10)
	ToolParts.turned(k, Vector3(0, 0.95, 0), Vector3.BACK, [Vector2(0.040, -0.016), Vector2(0.066, -0.015), Vector2(0.066, 0.015), Vector2(0.040, 0.016)], 20)
	for i in 6:
		var a := TAU * i / 6.0
		YardParts.bolt(k, Vector3(cos(a) * 0.053, 0.95 + sin(a) * 0.053, 0.015), Vector3.BACK, 0.007)


## Spitze des Auslegers: Umlenkrolle, Anschlag, Warnlicht. Ursprung am Ende der Schienen
static func crane_tip(k: MeshKit) -> void:
	paint(k)
	box(k, -0.45, 0.45, 0.045, 0.155, -0.04, 0.0, 0.004)
	for x: float in SIDES:
		pipe(k, [Vector3(x * 0.38, 0.14, -0.02), Vector3(x * 0.03, 0.93, 0.0)], 0.024, 12)
		box(k, x * 0.060, x * 0.075, 0.03, 0.24, -0.30, -0.02, 0.004)
		YardParts.rubber(k)
		ToolParts.turned(k, Vector3(x * 0.30, 0.04, 0.0), Vector3.BACK, [Vector2(0.040, 0), Vector2(0.040, 0.05), Vector2(0.028, 0.07), Vector2(0, 0.075)], 18)
		paint(k)
	YardParts.iron(k)
	_sheave(k, Vector3(0, 0.14, -0.20), 0.11)
	YardParts.bolt(k, Vector3(0.075, 0.14, -0.20), Vector3.RIGHT, 0.020)
	k.tone = Craft.tone(Craft.GLOW, 13)
	k.lathe(Vector3(0, 0.985, -0.02), [Vector2(0.032, 0), Vector2(0.034, 0.030), Vector2(0.022, 0.056), Vector2(0, 0.062)], 18)


static func _sheave(k: MeshKit, at: Vector3, r: float) -> void:
	k.tone = Craft.tone(Craft.STEEL, 1, 0.7)
	ToolParts.turned(k, at, Vector3.RIGHT, [Vector2(r * 0.18, -r * 0.24), Vector2(r * 0.40, -r * 0.24), Vector2(r * 0.46, -r * 0.12), Vector2(r * 0.80, -r * 0.12), Vector2(r * 0.88, -r * 0.24), Vector2(r, -r * 0.24), Vector2(r * 0.84, 0), Vector2(r, r * 0.24), Vector2(r * 0.88, r * 0.24), Vector2(r * 0.80, r * 0.12), Vector2(r * 0.46, r * 0.12), Vector2(r * 0.40, r * 0.24), Vector2(r * 0.18, r * 0.24)], 32)


## Laufkatze: Rahmen, vier Laufrollen auf den Schienen, zwei Seilrollen, Wartungskorb
static func crane_trolley(k: MeshKit) -> void:
	YardParts.dark(k)
	for z: float in SIDES:
		box(k, -0.47, 0.47, -0.080, -0.010, z * 0.30, z * 0.35, 0.004)
	for x: float in SIDES:
		box(k, x * 0.20, x * 0.24, -0.080, -0.010, -0.32, 0.32, 0.004)
		box(k, x * 0.455, x * 0.475, -0.080, 0.120, -0.35, 0.35, 0.004)
		for z: float in SIDES:
			k.tone = Craft.tone(Craft.STEEL, 1, 0.8)
			ToolParts.turned(k, Vector3(x * 0.435, 0.078, z * 0.24), Vector3(x, 0, 0), [Vector2(0, -0.022), Vector2(0.034, -0.022), Vector2(0.040, -0.016), Vector2(0.040, 0.014), Vector2(0.034, 0.020)], 24)
			YardParts.bolt(k, Vector3(x * 0.475, 0.078, z * 0.24), Vector3(x, 0, 0), 0.018)
			YardParts.dark(k)
	for z: float in [-0.10, 0.10]:
		_sheave(k, Vector3(0, -0.045, z), 0.095)
		YardParts.iron(k)
		pipe(k, [Vector3(-0.22, -0.045, z), Vector3(0.22, -0.045, z)], 0.014, 10)
	paint(k)                                          # Korb
	for y: float in [-0.55, -0.12]:
		pipe(k, [Vector3(0.49, y, -0.32), Vector3(0.90, y, -0.32), Vector3(0.90, y, 0.32), Vector3(0.49, y, 0.32)], 0.013, 8)
	for q: Vector2 in [Vector2(0.49, -0.32), Vector2(0.90, -0.32), Vector2(0.90, 0.32), Vector2(0.49, 0.32), Vector2(0.90, 0.0)]:
		pipe(k, [Vector3(q.x, -0.90, q.y), Vector3(q.x, -0.06, q.y)], 0.013, 8)
	YardParts.iron(k)
	for i in 11:
		box(k, 0.49 + i * 0.041, 0.495 + i * 0.041, -0.91, -0.885, -0.32, 0.32, 0.001)
	for i in 4:
		box(k, 0.49, 0.90, -0.895, -0.886, -0.30 + i * 0.20, -0.292 + i * 0.20, 0.001)


## Unterflasche mit Haken, darunter die Traverse mit Schäkeln und Ketten. Die Last hängt bei y 0
static func crane_hook(k: MeshKit) -> void:
	for x: float in SIDES:
		paint(k)
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.075, 0.52), Vector2(-0.035, 0.46), Vector2(0.035, 0.46), Vector2(0.075, 0.52), Vector2(0.105, 0.62), Vector2(0.075, 0.73), Vector2(0.030, 0.765), Vector2(-0.030, 0.765), Vector2(-0.075, 0.73), Vector2(-0.105, 0.62)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.062, 0, 0)), 0.011, 0.004)
		YardParts.bolt(k, Vector3(x * 0.073, 0.62, 0), Vector3(x, 0, 0), 0.022)
		for i in 5:
			k.tone = Craft.tone(Craft.LACQUER, 7)
			k.box(Vector3(x * 0.0738, 0.505 + i * 0.052, 0.040 if i % 2 else -0.040), Vector3(0.002, 0.020, 0.075), Basis(Vector3.RIGHT, 0.6), 0.0005)
	_sheave(k, Vector3(0, 0.63, 0), 0.115)
	k.tone = Craft.tone(Craft.STEEL, 1)                 # Seilende mit Kausche
	pipe(k, [Vector3(0, 0.70, 0), Vector3(0, 0.80, 0)], 0.026, 12)
	YardParts.iron(k)
	k.lathe(Vector3(0, 0, 0), [Vector2(0, 0.425), Vector2(0.034, 0.427), Vector2(0.038, 0.440), Vector2(0.038, 0.462), Vector2(0.024, 0.474)], 24)
	var c := Vector3(0, 0.365, 0)                     # Haken, dick in der Kehle
	var rows := [[Vector3(0, 0.440, 0), Vector3.ZERO, Vector3.ZERO]]
	for i in 23:
		var t := i / 22.0
		var a := lerpf(PI * 0.5, -PI * 1.02, t)
		var p := c + Vector3(cos(a), sin(a), 0) * 0.052 * (1.0 + 0.12 * sin(t * PI))
		var r := lerpf(0.016, 0.022, sin(t * PI)) * (1.0 - smoothstep(0.80, 1.0, t) * 0.75)
		rows.append([p, Vector3(cos(a), sin(a), 0) * r, Vector3(0, 0, r * 0.80)])
	rows.append([rows[-1][0], Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, rows, 2.4, 18)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.8)
	pipe(k, [Vector3(-0.050, 0.372, 0), Vector3(-0.012, 0.418, 0)], 0.006, 8)
	# Traverse: Kastenträger mit Ösen
	paint(k)
	box(k, -0.46, 0.46, 0.262, 0.302, -0.028, 0.028, 0.005)
	ToolParts.plate(k, PackedVector2Array([Vector2(-0.10, 0.298), Vector2(0.10, 0.298), Vector2(0.036, 0.345), Vector2(-0.036, 0.345)]), Transform3D(Basis(), Vector3.ZERO), 0.009, 0.003)
	for x: float in SIDES:
		YardParts.black(k)
		for i in 3:
			box(k, x * (0.20 + i * 0.07), x * (0.235 + i * 0.07), 0.264, 0.300, -0.0290, 0.0290, 0.0006)
		YardParts.iron(k)
		KitParts.hoop(k, Vector3(x * 0.42, 0.244, 0), Vector3.RIGHT, 0.020, 0.007, 16, 8)
		k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
		for i in 6:                                   # Kettenglieder
			var y := 0.212 - i * 0.034
			var side := Vector3.RIGHT if i % 2 else Vector3.BACK
			var link := PackedVector3Array()
			for j in 12:
				var a := TAU * j / 12.0
				link.append(Vector3(x * 0.42, y + sin(a) * 0.012 + signf(sin(a)) * 0.010, 0) + side * cos(a) * 0.012)
			k.tube(link, 0.0048, 6, true)
		YardParts.iron(k)
		box(k, x * 0.42 - 0.030, x * 0.42 + 0.030, 0.0, 0.014, -0.045, 0.045, 0.004)


# --- Gerüst ---

## Knoten am Stiel: Lochscheibe und zwei Keilköpfe, das Querrohr läuft entlang x. Sparsam, denn am Bahnhof hängen Hunderte
static func scaffold_lock(k: MeshKit) -> void:
	YardParts.bright(k)
	k.lathe(Vector3.ZERO, [Vector2(0.028, -0.030), Vector2(0.034, -0.028), Vector2(0.034, -0.005), Vector2(0.062, -0.005), Vector2(0.062, 0.005), Vector2(0.034, 0.005), Vector2(0.034, 0.028), Vector2(0.028, 0.030)], 16)
	for x: float in SIDES:
		k.box(Vector3(x * 0.066, 0, 0), Vector3(0.058, 0.062, 0.052), Basis(), 0.006)
		k.box(Vector3(x * 0.058, 0.012, 0), Vector3(0.016, 0.100, 0.007), Basis(Vector3.BACK, x * 0.06), 0.0)
	YardParts.black(k)
	for z: float in SIDES:
		k.box(Vector3(0, 0, z * 0.049), Vector3(0.022, 0.0112, 0.012), Basis(), 0.0)


## Kupplung am Geländer: Schelle um den Stiel (y) und um das Rohr (x), das innen anliegt
static func scaffold_clamp(k: MeshKit) -> void:
	YardParts.bright(k)
	k.lathe(Vector3.ZERO, [Vector2(0.027, -0.022), Vector2(0.034, -0.021), Vector2(0.034, 0.021), Vector2(0.027, 0.022)], 14)
	ToolParts.turned(k, Vector3.ZERO, Vector3.RIGHT, [Vector2(0.021, -0.050), Vector2(0.029, -0.049), Vector2(0.029, 0.049), Vector2(0.021, 0.050)], 14)
	k.box(Vector3(0, 0, 0.040), Vector3(0.034, 0.030, 0.016), Basis(), 0.0)
	YardParts.iron(k)
	ToolParts.turned(k, Vector3(0, 0, 0.044), Vector3.BACK, [Vector2(0.011, 0), Vector2(0.011, 0.012), Vector2(0, 0.012)], 6)


## Fußspindel: Platte mit Löchern, Gewinde, Flügelmutter. Der Stiel beginnt bei y FOOT
const FOOT := 0.20

static func scaffold_foot(k: MeshKit) -> void:
	YardParts.bright(k)
	k.box(Vector3(0, 0.005, 0), Vector3(0.150, 0.010, 0.150), Basis(), 0.002)
	k.lathe(Vector3.ZERO, [Vector2(0.034, 0.010), Vector2(0.024, 0.018), Vector2(0.019, 0.020)], 20)
	var pr := [Vector2(0.0170, 0.018)]
	for i in 9:
		pr.append_array([Vector2(0.0198, 0.024 + i * 0.0145), Vector2(0.0170, 0.031 + i * 0.0145)])
	pr.append(Vector2(0.0170, FOOT))
	k.lathe(Vector3.ZERO, pr, 10)
	for a: Vector2 in [Vector2(-0.052, -0.052), Vector2(0.052, -0.052), Vector2(-0.052, 0.052), Vector2(0.052, 0.052)]:
		k.lathe(Vector3(a.x, 0.010, a.y), [Vector2(0.011, 0), Vector2(0.011, 0.007), Vector2(0, 0.008)], 6)
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0.018, 0.150), Vector2(0.033, 0.152), Vector2(0.033, 0.180), Vector2(0.030, FOOT), Vector2(0.018, FOOT + 0.002)], 20)
	for x: float in SIDES:
		ToolParts.loft(k, [[Vector3(x * 0.028, 0.166, 0), Vector3(0, 0, 0.010), Vector3(0, 0.013, 0)], [Vector3(x * 0.060, 0.172, 0), Vector3(0, 0, 0.007), Vector3(0, 0.011, 0)], [Vector3(x * 0.082, 0.180, 0), Vector3(0, 0, 0.006), Vector3(0, 0.014, 0)], [Vector3(x * 0.088, 0.180, 0), Vector3.ZERO, Vector3.ZERO]], 2.4, 8)
