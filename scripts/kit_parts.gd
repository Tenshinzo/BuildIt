class_name KitParts
extends RefCounted
## Ausrüstung der Figur aus Geometrie: Jetpack und Anbauten, Rucksack, Funkgerät, Haken, Seilrolle, Schweiß-Set, Schwebekiste und Schubsgewehr.
## Dazu der Stahlwagen. Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Lage und Größe sind die der Teile in Ausruestung.blend,
## damit Hände, Flammen und Schläuche an derselben Stelle sitzen. Vorn ist -z.

const SIDES := [-1.0, 1.0]


static func add(k: MeshKit, name: String) -> void:
	match name:
		"Jetpack": jetpack(k)
		"Zusatztanks": tanks(k)
		"Schwebeduesen": hover(k)
		"Leitflossen": fins(k)
		"Energiezelle": cell(k)
		"Frachtrucksack": pack(k)
		"Funkgeraet": radio(k)
		"Fussduese": foot_jet(k)
		"Haken": hook(k)
		"Kaffeebecher": cup(k)
		"Kartenrolle": map_tube(k)
		"Kletterfuss": climb_shoe(k)
		"Klettermanschette_links": cuff(k, Transform3D(Basis(), Vector3(0, -0.1745, 0)), -1.0)
		"Klettermanschette_rechts": cuff(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.080)), 1.0)
		"Schubsgewehr": rifle(k)
		"Schweissset": welder(k)
		"Schweissbrenner": torch(k)
		"Schwebekiste": float_box(k)
		"Schwebemodul": float_unit(k)
		"Seilrolle": trolley(k)
		"Visier": visor(k)


# --- Helfer ---

static func plastic(k: MeshKit, color: int, touched := 0.0) -> void: k.tone = Craft.tone(Craft.SHELL, color, touched)
static func steel(k: MeshKit, touched := 0.6) -> void: k.tone = Craft.tone(Craft.STEEL, 1, touched)
static func brass(k: MeshKit) -> void: k.tone = Craft.tone(Craft.BRASS, 3, 0.7)
static func rubber(k: MeshKit) -> void: k.tone = Craft.tone(Craft.RUBBER, 7)
static func cloth(k: MeshKit, color: int) -> void: k.tone = Craft.tone(Craft.CLOTH, color)
static func glow(k: MeshKit, color: int) -> void: k.tone = Craft.tone(Craft.GLOW, color)


static func box(k: MeshKit, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.002) -> void:
	YardParts.box(k, x0, x1, y0, y1, z0, z1, bevel)


static func pipe(k: MeshKit, p: Array, r: float, sides := 12) -> void:
	k.tube(PackedVector3Array(p), r, sides)


## Körper entlang z, Reihen: [z, Mitte y, halbe Breite, halbe Höhe]. Vorn und hinten geschlossen
static func along(k: MeshKit, rows: Array, soft := 4.0, sides := 28, x := 0.0) -> void:
	var out := []
	for i in rows.size():
		var q: Array = rows[i]
		var at := Vector3(x, q[1], q[0])
		if i == 0:
			out.append([at, Vector3.ZERO, Vector3.ZERO])
		out.append([at, Vector3(q[2], 0, 0), Vector3(0, q[3], 0)])
		if i == rows.size() - 1:
			out.append([at, Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, out, soft, sides)


## Dasselbe entlang y, Reihen: [y, Mitte z, halbe Breite, halbe Tiefe]
static func stack(k: MeshKit, rows: Array, soft := 4.0, sides := 28, x := 0.0) -> void:
	var out := []
	for i in rows.size():
		var q: Array = rows[i]
		var at := Vector3(x, q[0], q[1])
		if i == 0:
			out.append([at, Vector3.ZERO, Vector3.ZERO])
		out.append([at, Vector3(q[2], 0, 0), Vector3(0, 0, q[3])])
		if i == rows.size() - 1:
			out.append([at, Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, out, soft, sides)


## Gurt durch die Punkte, side: Richtung der Breite
static func strap(k: MeshKit, p: Array, wide: float, thick: float, side: Vector3) -> void:
	var rows := []
	for i in p.size():
		var dir: Vector3 = ((p[mini(i + 1, p.size() - 1)] as Vector3) - (p[maxi(i - 1, 0)] as Vector3)).normalized()
		var s := (side - dir * side.dot(dir)).normalized()
		if i == 0:
			rows.append([p[i], Vector3.ZERO, Vector3.ZERO])
		rows.append([p[i], s * wide * 0.5, s.cross(dir) * thick * 0.5])
		if i == p.size() - 1:
			rows.append([p[i], Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, rows, 7.0, 16)


## Steckschnalle, liegt in der Ebene quer zu out, up ist die Richtung des Gurts
static func buckle(k: MeshKit, at: Vector3, out: Vector3, up: Vector3, w: float) -> void:
	var b := Basis(up.cross(out), up, out)
	plastic(k, 7)
	k.box(at, Vector3(w, w * 0.80, w * 0.22), b, w * 0.06)
	k.box(at + b * Vector3(0, w * 0.56, 0), Vector3(w * 0.80, w * 0.40, w * 0.17), b, w * 0.05)
	YardParts.black(k)
	for s: float in SIDES:
		k.box(at + b * Vector3(s * w * 0.27, w * 0.05, w * 0.105), Vector3(w * 0.10, w * 0.46, w * 0.03), b, w * 0.01)


static func screw(k: MeshKit, at: Vector3, out: Vector3, r: float) -> void:
	ToolParts.screw(k, at, out, r)


## Ring aus Punkten um at, Achse out
static func hoop(k: MeshKit, at: Vector3, out: Vector3, r: float, thick: float, n := 28, sides := 10) -> void:
	var x := ToolParts.facing(at, out)
	var p := PackedVector3Array()
	for i in n:
		p.append(x * Vector3(cos(TAU * i / n) * r, 0, sin(TAU * i / n) * r))
	k.tube(p, thick, sides, true)


# --- Jetpack und Anbauten ---

## Druckflasche mit Schulter, Schelle, Ventil und Raketendüse. foot: Unterkante der Flasche
static func _bottle(k: MeshKit, c: Vector3, r: float, y0: float, y1: float, color: int, band: int) -> void:
	k.tone = Craft.tone(Craft.LACQUER, color)
	var pr := [Vector2(r * 0.30, y0)]
	for i in 6:
		var a := PI * 0.5 * i / 5.0
		pr.append(Vector2(r * (0.42 + 0.58 * sin(a)), y0 + r * 0.55 * (1.0 - cos(a))))
	var m := (y0 + y1) * 0.5
	pr.append_array([Vector2(r, m - r * 0.40), Vector2(r * 0.985, m - r * 0.38), Vector2(r * 0.985, m + r * 0.38), Vector2(r, m + r * 0.40)])
	for i in 8:
		var a := PI * 0.5 * i / 7.0
		pr.append(Vector2(r * (0.24 + 0.76 * cos(a)), y1 - r * 0.95 + r * 0.95 * sin(a)))
	k.lathe(c, pr, 40)
	k.tone = Craft.tone(Craft.LACQUER, band)
	k.lathe(c, [Vector2(r * 0.98, m - r * 0.30), Vector2(r * 1.012, m - r * 0.29), Vector2(r * 1.012, m + r * 0.29), Vector2(r * 0.98, m + r * 0.30)], 40)
	YardParts.iron(k)                                 # Schweißnähte
	for y: float in [y0 + r * 0.56, y1 - r * 0.96]:
		k.ring(Vector3(c.x, y, c.z), r * 0.998, r * 0.022, 40)


static func jetpack(k: MeshKit) -> void:
	YardParts.dark(k)                                 # Rahmen: zwei Profile mit Löchern, zwei Holme, Rückenpolster
	for y: float in [0.179, 0.399]:
		box(k, -0.150, 0.150, y - 0.017, y + 0.017, 0.117, 0.123, 0.0015)
		for s: float in SIDES:
			box(k, -0.150, 0.150, y + s * 0.0155 - 0.0018, y + s * 0.0155 + 0.0018, 0.119, 0.137, 0.0008)
		YardParts.black(k)
		for i in 9:
			ToolParts.turned(k, Vector3(-0.112 + i * 0.028, y, 0.1230), Vector3.BACK, [Vector2(0.0072, 0), Vector2(0, 0.0003)], 16)
			ToolParts.turned(k, Vector3(-0.112 + i * 0.028, y, 0.1170), Vector3.FORWARD, [Vector2(0.0072, 0), Vector2(0, 0.0003)], 16)
		YardParts.dark(k)
	for s: float in SIDES:
		pipe(k, [Vector3(s * 0.090, 0.150, 0.128), Vector3(s * 0.090, 0.428, 0.128)], 0.0065, 14)
		var c := Vector3(s * 0.190, 0, 0.1595)
		_bottle(k, c, 0.0545, 0.112, 0.488, 19, 9)
		for y: float in [0.179, 0.399]:               # Schellen mit Spannschraube
			YardParts.iron(k)
			k.lathe(c + Vector3(0, y - 0.0125, 0), [Vector2(0.0540, 0), Vector2(0.0572, 0.0008), Vector2(0.0572, 0.0242), Vector2(0.0540, 0.0250)], 40)
			for z: float in SIDES:
				box(k, c.x - 0.0075 + z * 0.0055, c.x + 0.0025 + z * 0.0055, y - 0.011, y + 0.011, c.z + 0.055, c.z + 0.071, 0.001)
			YardParts.bolt(k, Vector3(c.x + 0.0082, y, c.z + 0.064), Vector3.RIGHT, 0.0045)
			YardParts.iron(k)
			box(k, minf(s * 0.128, s * 0.150), maxf(s * 0.128, s * 0.150), y - 0.013, y + 0.013, 0.120, 0.150, 0.002)
		# Ventil mit Handrad und Manometer
		brass(k)
		k.lathe(c + Vector3(0, 0.482, 0), [Vector2(0.0150, 0), Vector2(0.0150, 0.006), Vector2(0.0095, 0.008), Vector2(0.0095, 0.020), Vector2(0.0050, 0.022), Vector2(0.0050, 0.030)], 24)
		ToolParts.turned(k, c + Vector3(s * 0.006, 0.496, 0), Vector3(s, 0, 0), [Vector2(0.0055, 0), Vector2(0.0055, 0.014), Vector2(0.0075, 0.015), Vector2(0.0075, 0.021), Vector2(0, 0.022)], 6)
		k.tone = Craft.tone(Craft.LACQUER, 7)
		hoop(k, c + Vector3(0, 0.513, 0), Vector3.UP, 0.0155, 0.0030, 24)
		for i in 3:
			var a := TAU * i / 3.0
			pipe(k, [c + Vector3(0, 0.513, 0), c + Vector3(cos(a) * 0.0150, 0.513, sin(a) * 0.0150)], 0.0021, 8)
		YardParts.bolt(k, c + Vector3(0, 0.511, 0), Vector3.UP, 0.0036)
		brass(k)
		ToolParts.turned(k, c + Vector3(0, 0.496, 0.008), Vector3.BACK, [Vector2(0.0040, 0), Vector2(0.0040, 0.006), Vector2(0.0135, 0.006), Vector2(0.0135, 0.014), Vector2(0.0118, 0.0155), Vector2(0.0112, 0.0135)], 24)
		k.tone = Craft.tone(Craft.BONE, 9)
		ToolParts.turned(k, c + Vector3(0, 0.496, 0.008), Vector3.BACK, [Vector2(0.0114, 0.0138), Vector2(0, 0.0138)], 24)
		k.tone = Craft.tone(Craft.LACQUER, 19)
		k.box(c + Vector3(0.0025 * s, 0.4985, 0.0222), Vector3(0.0012, 0.0100, 0.0006), Basis(Vector3.BACK, -0.75 * s), 0.0002)
		_nozzle(k, c)
		# Stahlflexleitung vom Ventil außen herum zur Düse
		k.tone = Craft.tone(Craft.STEEL, 1, 0.9)
		var p := GearParts.bend([c + Vector3(s * 0.026, 0.496, 0), c + Vector3(s * 0.050, 0.488, 0.010), c + Vector3(s * 0.0600, 0.440, 0.018), c + Vector3(s * 0.0605, 0.290, 0.020), c + Vector3(s * 0.0600, 0.150, 0.018), c + Vector3(s * 0.046, 0.108, 0.012), c + Vector3(s * 0.024, 0.098, 0.004)], 6)
		k.tube(PackedVector3Array(p), 0.0036, 10)
		k.tone = Craft.tone(Craft.BRASS, 25)
		for q: Array in [[p[1], (p[2] as Vector3) - (p[0] as Vector3)], [p[-2], (p[-1] as Vector3) - (p[-3] as Vector3)]]:
			ToolParts.turned(k, q[0], q[1], [Vector2(0.0036, -0.007), Vector2(0.0058, -0.006), Vector2(0.0058, 0.006), Vector2(0.0036, 0.007)], 6)
		rubber(k)                                     # Zündkabel zum Rahmen
		pipe(k, GearParts.bend([Vector3(s * 0.078, 0.200, 0.126), Vector3(s * 0.088, 0.150, 0.124), Vector3(s * 0.130, 0.112, 0.128), Vector3(s * 0.168, 0.100, 0.146)], 5), 0.0040, 10)
	# Steuergerät zwischen den Holmen, flach, damit der Rucksack darüber passt
	plastic(k, 7)
	box(k, -0.052, 0.052, 0.238, 0.340, 0.118, 0.1345, 0.004)
	for i in 5:
		box(k, -0.044, 0.044, 0.250 + i * 0.0095, 0.2545 + i * 0.0095, 0.133, 0.1365, 0.001)
	glow(k, 12)
	for i in 3:
		k.box(Vector3(-0.026 + i * 0.026, 0.322, 0.1348), Vector3(0.013, 0.004, 0.0016), Basis(), 0.0005)
	for x: float in SIDES:
		for y: float in [0.244, 0.334]:
			screw(k, Vector3(x * 0.046, y, 0.1345), Vector3.BACK, 0.0028)


## Düse unter der Flasche: Messinghals, Kardanring, Glocke mit Rippen, innen hohl
static func _nozzle(k: MeshKit, c: Vector3) -> void:
	brass(k)
	k.lathe(c + Vector3(0, 0.084, 0), [Vector2(0.018, 0), Vector2(0.024, 0.002), Vector2(0.024, 0.012), Vector2(0.020, 0.015), Vector2(0.024, 0.018), Vector2(0.024, 0.030), Vector2(0.018, 0.034)], 28)
	YardParts.iron(k)
	hoop(k, c + Vector3(0, 0.097, 0), Vector3.UP, 0.031, 0.0036, 32)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		YardParts.bolt(k, c + Vector3(cos(a) * 0.0335, 0.097, sin(a) * 0.0335), Vector3(cos(a), 0, sin(a)), 0.0032)
	YardParts.iron(k)
	k.lathe(c, [Vector2(0.0385, 0.034), Vector2(0.0425, 0.029), Vector2(0.0455, 0.030), Vector2(0.0455, 0.035), Vector2(0.0390, 0.050), Vector2(0.0315, 0.066), Vector2(0.0250, 0.078), Vector2(0.0205, 0.088)], 40)
	YardParts.black(k)
	k.lathe(c, [Vector2(0.0, 0.076), Vector2(0.0160, 0.074), Vector2(0.0260, 0.060), Vector2(0.0390, 0.034)], 32)
	steel(k)
	for y: float in [0.044, 0.056, 0.068]:            # Kühlringe
		k.ring(Vector3(c.x, y, c.z), lerpf(0.0415, 0.0300, (y - 0.044) / 0.024), 0.0018, 36)
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(cos(a), 0, sin(a))
		pipe(k, [c + o * 0.0450 + Vector3(0, 0.036, 0), c + o * 0.0395 + Vector3(0, 0.050, 0), c + o * 0.0318 + Vector3(0, 0.066, 0), c + o * 0.0255 + Vector3(0, 0.078, 0)], 0.0013, 6)


static func tanks(k: MeshKit) -> void:
	for s: float in SIDES:
		var c := Vector3(s * 0.262, 0, 0.177)
		_bottle(k, c, 0.0265, 0.187, 0.396, 9, 5)
		brass(k)
		k.lathe(c + Vector3(0, 0.392, 0), [Vector2(0.0075, 0), Vector2(0.0075, 0.006), Vector2(0.0045, 0.008), Vector2(0.0045, 0.014), Vector2(0.0085, 0.015), Vector2(0.0085, 0.019), Vector2(0, 0.020)], 16)
		for y: float in [0.234, 0.359]:
			YardParts.iron(k)
			k.lathe(c + Vector3(0, y - 0.008, 0), [Vector2(0.0260, 0), Vector2(0.0282, 0.0006), Vector2(0.0282, 0.0154), Vector2(0.0260, 0.0160)], 28)
			YardParts.strut(k, Vector3(s * 0.206, y, 0.166), Vector3(s * 0.238, y, 0.174), 0.014, 0.005, Vector3.UP.cross(Vector3(s, 0, 0)), 0.001)
			YardParts.bolt(k, c + Vector3(0, y, 0.0282), Vector3.BACK, 0.0036)
		rubber(k)
		pipe(k, GearParts.bend([c + Vector3(0, 0.405, 0.006), c + Vector3(-s * 0.010, 0.424, 0.004), c + Vector3(-s * 0.034, 0.428, -0.004), c + Vector3(-s * 0.052, 0.410, -0.008)], 5), 0.0030, 8)


## Ringdüsen um die Hauptdüsen: Kranz mit Schaufeln, unten leuchtet der Spalt
static func hover(k: MeshKit) -> void:
	for s: float in SIDES:
		var c := Vector3(s * 0.1895, 0, 0.1595)
		plastic(k, 9)
		k.lathe(c, [Vector2(0.0560, 0.0590), Vector2(0.0540, 0.0540), Vector2(0.0545, 0.0400), Vector2(0.0575, 0.0370), Vector2(0.0665, 0.0370), Vector2(0.0700, 0.0400), Vector2(0.0700, 0.0530), Vector2(0.0660, 0.0590), Vector2(0.0560, 0.0590)], 48)
		plastic(k, 5)
		k.lathe(c, [Vector2(0.0698, 0.0435), Vector2(0.0710, 0.0440), Vector2(0.0710, 0.0490), Vector2(0.0698, 0.0495)], 48)
		glow(k, 12)
		k.lathe(c, [Vector2(0.0580, 0.0372), Vector2(0.0590, 0.0350), Vector2(0.0650, 0.0350), Vector2(0.0660, 0.0372)], 48)
		YardParts.iron(k)
		for i in 16:                                  # Leitschaufeln im Spalt
			var a := TAU * i / 16.0
			k.box(c + Vector3(cos(a) * 0.0620, 0.0352, sin(a) * 0.0620), Vector3(0.0090, 0.0050, 0.0014), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.5), 0.0004)
		for i in 3:                                   # Halter zum Hals der Hauptdüse
			var a := TAU * (i + 0.25) / 3.0
			var o := Vector3(cos(a), 0, sin(a))
			YardParts.strut(k, c + o * 0.0560 + Vector3(0, 0.0560, 0), c + o * 0.0340 + Vector3(0, 0.0820, 0), 0.0080, 0.0030, o.cross(Vector3.UP), 0.0008)
		for i in 6:
			var a := TAU * i / 6.0
			screw(k, c + Vector3(cos(a) * 0.0612, 0.0588, sin(a) * 0.0612), Vector3.UP, 0.0024)


## Leitwerk: gepfeilte Flossen mit Holm, Ruder und dunkler Kante
static func fins(k: MeshKit) -> void:
	for s: float in SIDES:
		# Außenflosse in der xy-Ebene, Heckflosse in der yz-Ebene
		for q: Array in [[Transform3D(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, s)), Vector3(s * 0.238, 0, 0.179)), 0.061], [Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3(-1, 0, 0)), Vector3(s * 0.1895, 0, 0.212)), 0.060]]:
			var at: Transform3D = q[0]
			var w: float = q[1]
			var was := k.xf
			k.xf = was * at
			k.tone = Craft.tone(Craft.LACQUER, 5)
			ToolParts.plate(k, PackedVector2Array([Vector2(0.0, 0.134), Vector2(w * 0.86, 0.118), Vector2(w, 0.124), Vector2(w * 0.92, 0.188), Vector2(w * 0.55, 0.232), Vector2(0.0, 0.256)]), Transform3D(), 0.0030, 0.0014)
			plastic(k, 7)                             # Kante vorn, Ruder mit Fuge
			pipe(k, [Vector3(0.0, 0.256, 0), Vector3(w * 0.55, 0.232, 0), Vector3(w * 0.92, 0.188, 0), Vector3(w, 0.124, 0)], 0.0036, 10)
			YardParts.black(k)
			k.box(Vector3(w * 0.45, 0.1545, 0), Vector3(w * 0.88, 0.0014, 0.0066), Basis(Vector3.BACK, -0.10), 0.0003)
			YardParts.iron(k)
			for y: float in [0.150, 0.236]:
				k.box(Vector3(0.004, y, 0), Vector3(0.018, 0.016, 0.0105), Basis(), 0.0015)
				for z: float in SIDES:
					screw(k, Vector3(0.006, y, z * 0.0052), Vector3(0, 0, z), 0.0030)
				YardParts.iron(k)
			steel(k)                                  # Stellstange
			pipe(k, [Vector3(0.004, 0.182, 0.0065), Vector3(w * 0.42, 0.146, 0.0065)], 0.0016, 8)
			ToolParts.turned(k, Vector3(w * 0.42, 0.146, 0.003), Vector3.BACK, [Vector2(0.0036, 0), Vector2(0.0036, 0.0050), Vector2(0, 0.0056)], 14)
			k.tone = Craft.tone(Craft.BONE, 9)         # weißer Streifen
			for z: float in SIDES:
				k.box(Vector3(w * 0.40, 0.206, z * 0.0030), Vector3(w * 0.72, 0.0080, 0.0006), Basis(Vector3.BACK, -0.22), 0.0002)
			k.xf = was


## Energiezelle: leuchtende Röhre im Käfig, Kupferspulen, Polköpfe
static func cell(k: MeshKit) -> void:
	var c := Vector3(0, 0.0595, 0.169)
	glow(k, 12)
	ToolParts.turned(k, c, Vector3.RIGHT, [Vector2(0.0205, -0.095), Vector2(0.0205, 0.095)], 32)
	k.tone = Craft.tone(Craft.BRASS, 26)
	for x: float in [-0.056, 0.0, 0.056]:             # Wicklungen
		for i in 5:
			hoop(k, c + Vector3(x + (i - 2) * 0.0046, 0, 0), Vector3.RIGHT, 0.0220, 0.0023, 28, 8)
	for x: float in [-0.034, 0.033]:
		YardParts.iron(k)
		ToolParts.turned(k, c + Vector3(x, 0, 0), Vector3.RIGHT, [Vector2(0.021, -0.005), Vector2(0.0285, -0.0045), Vector2(0.0295, -0.003), Vector2(0.0295, 0.003), Vector2(0.0285, 0.0045), Vector2(0.021, 0.005)], 36)
	for i in 6:                                       # Käfigstäbe
		var a := TAU * i / 6.0
		var o := Vector3(0, cos(a), sin(a)) * 0.0275
		steel(k)
		pipe(k, [c + o + Vector3(-0.082, 0, 0), c + o + Vector3(0.082, 0, 0)], 0.0020, 8)
	for s: float in SIDES:
		YardParts.dark(k)
		ToolParts.turned(k, c + Vector3(s * 0.078, 0, 0), Vector3(s, 0, 0), [Vector2(0.021, 0), Vector2(0.0315, 0.001), Vector2(0.0325, 0.004), Vector2(0.0325, 0.036), Vector2(0.0300, 0.042), Vector2(0.0180, 0.044)], 36)
		for i in 14:
			var a := TAU * i / 14.0
			k.box(c + Vector3(s * 0.098, cos(a) * 0.0325, sin(a) * 0.0325), Vector3(0.026, 0.0020, 0.0040), Basis(Vector3.RIGHT, a), 0.0006)
		brass(k)
		ToolParts.turned(k, c + Vector3(s * 0.120, 0, 0), Vector3(s, 0, 0), [Vector2(0.0190, 0), Vector2(0.0190, 0.008), Vector2(0.0120, 0.010), Vector2(0.0120, 0.018), Vector2(0.0145, 0.020), Vector2(0.0145, 0.034), Vector2(0.0125, 0.0365), Vector2(0, 0.0365)], 24)
		plastic(k, 7)                                 # Anschlusskabel nach oben
		pipe(k, GearParts.bend([c + Vector3(s * 0.150, 0.010, 0), c + Vector3(s * 0.156, 0.030, -0.004), c + Vector3(s * 0.146, 0.056, -0.016), c + Vector3(s * 0.140, 0.080, -0.030)], 5), 0.0042, 10)


# --- Rucksack ---

static func pack(k: MeshKit) -> void:
	const B := 5
	const D := 7
	cloth(k, B)
	stack(k, [[0.094, 0.215, 0.110, 0.066], [0.098, 0.215, 0.124, 0.078], [0.112, 0.216, 0.133, 0.087], [0.200, 0.219, 0.137, 0.0895], [0.330, 0.218, 0.135, 0.088], [0.430, 0.214, 0.131, 0.084], [0.452, 0.213, 0.122, 0.078]], 5.0, 48)
	cloth(k, D)                                       # Bodenverstärkung, Rückenpolster
	stack(k, [[0.093, 0.215, 0.112, 0.068], [0.096, 0.215, 0.1262, 0.0800], [0.112, 0.216, 0.1352, 0.0890], [0.140, 0.217, 0.1366, 0.0905], [0.143, 0.217, 0.1340, 0.0880]], 5.0, 48)
	for x: float in [-0.072, 0.0, 0.072]:
		stack(k, [[0.150, 0.130, 0.018, 0.004], [0.156, 0.130, 0.026, 0.008], [0.400, 0.130, 0.026, 0.008], [0.406, 0.130, 0.018, 0.004]], 3.0, 20, x)
	# Kragen mit Zugband, Deckel mit Falten und Reißverschluss
	stack(k, [[0.440, 0.213, 0.122, 0.078], [0.452, 0.213, 0.119, 0.075], [0.462, 0.213, 0.124, 0.079], [0.472, 0.213, 0.118, 0.074]], 4.0, 48)
	cloth(k, B)
	stack(k, [[0.452, 0.214, 0.120, 0.076], [0.456, 0.214, 0.1375, 0.0905], [0.468, 0.214, 0.1405, 0.0935], [0.490, 0.213, 0.1360, 0.0885], [0.503, 0.212, 0.1180, 0.0720], [0.507, 0.212, 0.0900, 0.0500]], 5.0, 48)
	YardParts.black(k)
	stack(k, [[0.4595, 0.214, 0.1390, 0.0918], [0.4605, 0.214, 0.1412, 0.0942], [0.4635, 0.214, 0.1412, 0.0942], [0.4645, 0.214, 0.1390, 0.0918]], 5.0, 48)
	steel(k)
	k.box(Vector3(0.060, 0.452, 0.3085), Vector3(0.0060, 0.0190, 0.0026), Basis(), 0.0008)
	# Schlafmatte obenauf: gerollt, mit Spirale an den Enden, zwei Riemen
	cloth(k, 16)
	var m := Vector3(0, 0.5515, 0.204)
	ToolParts.turned(k, m, Vector3.RIGHT, [Vector2(0.0, -0.160), Vector2(0.036, -0.160), Vector2(0.0415, -0.156), Vector2(0.0430, -0.150), Vector2(0.0430, 0.150), Vector2(0.0415, 0.156), Vector2(0.036, 0.160), Vector2(0.0, 0.160)], 40)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	for s: float in SIDES:
		var spiral := PackedVector3Array()
		for i in 60:
			var a := TAU * i / 18.0
			var r := 0.006 + i * 0.00052
			spiral.append(m + Vector3(s * 0.1600, cos(a) * r, sin(a) * r))
		k.tube(spiral, 0.0011, 5)
		cloth(k, B)
		ToolParts.turned(k, m + Vector3(s * 0.085, 0, 0), Vector3.RIGHT, [Vector2(0.0425, -0.0105), Vector2(0.0452, -0.0100), Vector2(0.0452, 0.0100), Vector2(0.0425, 0.0105)], 40)
		buckle(k, m + Vector3(s * 0.085, 0.004, 0.0480), Vector3.BACK, Vector3.UP, 0.022)
		k.tone = Craft.tone(Craft.RUBBER, 23)
	# Vortasche mit Klappe, Reflektorstreifen und Schlaufenband
	cloth(k, B)
	stack(k, [[0.146, 0.312, 0.060, 0.010], [0.150, 0.314, 0.067, 0.018], [0.200, 0.316, 0.070, 0.0205], [0.262, 0.314, 0.068, 0.017], [0.276, 0.312, 0.060, 0.010]], 5.0, 36)
	stack(k, [[0.238, 0.316, 0.068, 0.0205], [0.241, 0.316, 0.0715, 0.0235], [0.272, 0.314, 0.0715, 0.0205], [0.285, 0.310, 0.064, 0.011]], 5.0, 36)
	buckle(k, Vector3(0, 0.232, 0.3405), Vector3.BACK, Vector3.UP, 0.024)
	k.tone = Craft.tone(Craft.BONE, 9)
	box(k, -0.060, 0.060, 0.336, 0.352, 0.3045, 0.3090, 0.0012)
	cloth(k, D)
	for y: float in [0.306, 0.376, 0.400]:            # Schlaufen: Band mit Stichen
		box(k, -0.062, 0.062, y - 0.0075, y + 0.0075, 0.3030, 0.3082, 0.0012)
		YardParts.black(k)
		for i in 5:
			box(k, -0.0508 + i * 0.0250, -0.0492 + i * 0.0250, y - 0.0068, y + 0.0068, 0.3078, 0.3088, 0.0002)
		cloth(k, D)
	for s: float in SIDES:
		# Seitentaschen aus dunklem Stoff mit Gummizug, Flasche darin
		cloth(k, D)
		stack(k, [[0.124, 0.215, 0.012, 0.040], [0.130, 0.215, 0.025, 0.052], [0.180, 0.215, 0.030, 0.056], [0.238, 0.215, 0.028, 0.054], [0.246, 0.215, 0.030, 0.056], [0.258, 0.215, 0.028, 0.054], [0.260, 0.215, 0.022, 0.046]], 3.5, 32, s * 0.148)
		cloth(k, B)
		stack(k, [[0.2420, 0.215, 0.0285, 0.0545], [0.2430, 0.215, 0.0312, 0.0575], [0.2500, 0.215, 0.0312, 0.0575], [0.2510, 0.215, 0.0285, 0.0545]], 3.5, 32, s * 0.148)
		if s > 0.0:
			k.tone = Craft.tone(Craft.LACQUER, 4)
			k.lathe(Vector3(0.150, 0.150, 0.215), [Vector2(0.024, 0), Vector2(0.024, 0.146), Vector2(0.021, 0.156), Vector2(0.0125, 0.163), Vector2(0.0125, 0.168)], 28)
			plastic(k, 7)
			k.lathe(Vector3(0.150, 0.317, 0.215), [Vector2(0.0145, 0), Vector2(0.0150, 0.002), Vector2(0.0150, 0.016), Vector2(0.0125, 0.019), Vector2(0, 0.019)], 24)
		else:                                         # links ein aufgerolltes Seil am Karabiner
			k.tone = Craft.tone(Craft.CLOTH, 27)
			for i in 6:
				var ring := PackedVector3Array()
				for j in 24:
					var a := TAU * j / 24.0
					ring.append(Vector3(-0.1440 - (i % 3) * 0.0062, 0.352 + cos(a) * (0.040 + (i / 3) * 0.006), 0.215 + sin(a) * (0.026 + (i / 3) * 0.006)))
				k.tube(ring, 0.0036, 7, true)
			steel(k)
			hoop(k, Vector3(-0.150, 0.400, 0.215), Vector3.BACK, 0.0120, 0.0024, 18, 8)
		# Kompressionsriemen vorn über den Körper, mit Schnallen
		cloth(k, D)
		strap(k, GearParts.bend([Vector3(s * 0.0745, 0.118, 0.3020), Vector3(s * 0.0745, 0.200, 0.3095), Vector3(s * 0.0745, 0.330, 0.3080), Vector3(s * 0.0745, 0.440, 0.3015), Vector3(s * 0.0745, 0.470, 0.3100), Vector3(s * 0.0745, 0.500, 0.2900)], 4), 0.019, 0.0032, Vector3.RIGHT)
		buckle(k, Vector3(s * 0.0745, 0.394, 0.3120), Vector3.BACK, Vector3.UP, 0.026)
		cloth(k, D)
		strap(k, [Vector3(s * 0.079, 0.360, 0.3112), Vector3(s * 0.080, 0.330, 0.3135), Vector3(s * 0.081, 0.300, 0.3110)], 0.010, 0.0022, Vector3.RIGHT)
		# Schultergurte: gepolstert, um die Schulter und unter dem Arm zurück
		var p := GearParts.bend([Vector3(s * 0.078, 0.470, 0.128), Vector3(s * 0.082, 0.524, 0.070), Vector3(s * 0.088, 0.536, 0.000), Vector3(s * 0.096, 0.506, -0.076), Vector3(s * 0.108, 0.425, -0.118), Vector3(s * 0.126, 0.325, -0.112), Vector3(s * 0.148, 0.240, -0.060)], 5)
		var side := Vector3(1.0, 0.0, 0.30 * s)
		cloth(k, D)
		strap(k, p, 0.040, 0.0125, side)
		cloth(k, B)
		strap(k, p, 0.0225, 0.0150, side)
		cloth(k, D)
		strap(k, GearParts.bend([Vector3(s * 0.146, 0.246, -0.062), Vector3(s * 0.160, 0.188, -0.006), Vector3(s * 0.160, 0.150, 0.066), Vector3(s * 0.138, 0.138, 0.146)], 5), 0.018, 0.0036, Vector3.UP)
		plastic(k, 7)
		k.box(Vector3(s * 0.1495, 0.236, -0.055), Vector3(0.012, 0.014, 0.028), Basis(Vector3.UP, 0.3 * s), 0.002)
	# Tragegriff
	cloth(k, D)
	strap(k, GearParts.bend([Vector3(-0.030, 0.470, 0.126), Vector3(-0.026, 0.492, 0.118), Vector3(0.0, 0.498, 0.114), Vector3(0.026, 0.492, 0.118), Vector3(0.030, 0.470, 0.126)], 4), 0.015, 0.005, Vector3.BACK)


# --- Funkgerät ---

static func radio(k: MeshKit) -> void:
	var x := -0.0775
	plastic(k, 7)
	stack(k, [[0.291, -0.152, 0.0215, 0.0120], [0.293, -0.152, 0.0245, 0.0142], [0.330, -0.152, 0.0245, 0.0142], [0.334, -0.152, 0.0255, 0.0152], [0.380, -0.152, 0.0255, 0.0152], [0.386, -0.152, 0.0240, 0.0138], [0.388, -0.152, 0.0215, 0.0118]], 6.0, 32, x)
	plastic(k, 5)                                     # Rahmen der Front
	for q: Array in [[0.3695, 0.3725, 0.0205], [0.3065, 0.3095, 0.0205]]:
		box(k, x - 0.0210, x + 0.0210, q[0], q[1], -0.1688, -0.1640, 0.001)
	for s: float in SIDES:
		box(k, x + s * 0.0198 - 0.0014, x + s * 0.0198 + 0.0014, 0.3075, 0.3715, -0.1688, -0.1640, 0.001)
	YardParts.black(k)
	box(k, x - 0.0185, x + 0.0185, 0.3095, 0.3695, -0.1676, -0.1650, 0.0006)
	glow(k, 12)
	box(k, x - 0.0155, x + 0.0155, 0.3545, 0.3665, -0.1690, -0.1670, 0.0006)
	YardParts.black(k)                                # Anzeige: Kanal und Balken
	for i in 4:
		box(k, x + 0.0030 + i * 0.0028, x + 0.0046 + i * 0.0028, 0.3565, 0.3585 + i * 0.0018, -0.1694, -0.1689, 0.0001)
	box(k, x - 0.0130, x - 0.0030, 0.3625, 0.3640, -0.1694, -0.1689, 0.0001)
	box(k, x - 0.0130, x - 0.0060, 0.3575, 0.3590, -0.1694, -0.1689, 0.0001)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.9)            # Lautsprecher: Kranz und Lochgitter
	hoop(k, Vector3(x, 0.3310, -0.1676), Vector3.FORWARD, 0.0125, 0.0011, 32, 8)
	YardParts.iron(k)
	for i in 7:
		var w := sqrt(maxf(0.0, 0.0118 * 0.0118 - pow((i - 3) * 0.0035, 2.0)))
		box(k, x - w, x + w, 0.3302 + (i - 3) * 0.0035, 0.3318 + (i - 3) * 0.0035, -0.1688, -0.1670, 0.0004)
	for i in 3:                                       # Tasten
		plastic(k, [10, 9, 19][i] if i else 5)
		box(k, x - 0.0125 + i * 0.0092, x - 0.0060 + i * 0.0092, 0.3110, 0.3145, -0.1692, -0.1670, 0.0006)
	k.tone = Craft.tone(Craft.RUBBER, 5)                # Sprechtaste
	box(k, x - 0.0290, x - 0.0245, 0.3300, 0.3590, -0.1590, -0.1450, 0.0012)
	for i in 4:
		box(k, x - 0.0298, x - 0.0285, 0.3350 + i * 0.0056, 0.3370 + i * 0.0056, -0.1575, -0.1465, 0.0003)
	# Antenne mit Knickschutz, Drehknopf mit Rillen, Gürtelclip, Schrauben
	k.tone = Craft.tone(Craft.RUBBER, 7)
	var pr := [Vector2(0.0068, 0.385), Vector2(0.0068, 0.397)]
	for i in 5:
		pr.append_array([Vector2(0.0058, 0.3985 + i * 0.0040), Vector2(0.0050, 0.4000 + i * 0.0040), Vector2(0.0058, 0.4015 + i * 0.0040)])
	pr.append_array([Vector2(0.0042, 0.422), Vector2(0.0036, 0.470), Vector2(0.0046, 0.472), Vector2(0.0046, 0.4795), Vector2(0.0030, 0.4815), Vector2(0, 0.4815)])
	k.lathe(Vector3(-0.0945, 0, -0.1525), pr, 20)
	steel(k)
	k.lathe(Vector3(-0.0782, 0, -0.1520), [Vector2(0.0050, 0.387), Vector2(0.0050, 0.390), Vector2(0.0078, 0.391), Vector2(0.0078, 0.3995), Vector2(0.0066, 0.4010), Vector2(0, 0.4010)], 24)
	plastic(k, 7)
	for i in 12:
		var a := TAU * i / 12.0
		k.box(Vector3(-0.0782 + cos(a) * 0.0078, 0.3950, -0.1520 + sin(a) * 0.0078), Vector3(0.0014, 0.0070, 0.0014), Basis(Vector3.UP, -a), 0.0003)
	box(k, -0.0665, -0.0560, 0.386, 0.3895, -0.1580, -0.1470, 0.0012)      # Sockel der Lampe
	YardParts.iron(k)
	box(k, x - 0.0110, x + 0.0110, 0.327, 0.376, -0.1330, -0.1300, 0.0010)
	box(k, x - 0.0110, x + 0.0110, 0.366, 0.376, -0.1390, -0.1310, 0.0010)
	for y: float in [0.2975, 0.3800]:
		for s: float in SIDES:
			screw(k, Vector3(x + s * 0.0205, y, -0.1668 if y > 0.35 else -0.1658), Vector3.FORWARD, 0.0018)


# --- Kleinteile ---

static func foot_jet(k: MeshKit) -> void:
	for s: float in SIDES:
		var c := Vector3(s * 0.052, 0, 0.030)
		plastic(k, 5)
		k.lathe(c, [Vector2(0.0180, -0.0080), Vector2(0.0195, -0.0060), Vector2(0.0195, 0.0110), Vector2(0.0170, 0.0170), Vector2(0.0100, 0.0190)], 32)
		YardParts.iron(k)
		k.lathe(c, [Vector2(0.0165, -0.0420), Vector2(0.0205, -0.0455), Vector2(0.0222, -0.0440), Vector2(0.0205, -0.0300), Vector2(0.0160, -0.0160), Vector2(0.0140, -0.0060)], 32)
		glow(k, 12)
		k.lathe(c, [Vector2(0, -0.0380), Vector2(0.0140, -0.0380), Vector2(0.0170, -0.0420)], 28)
		steel(k)
		for y: float in [-0.0120, -0.0220, -0.0320]:
			k.ring(c + Vector3(0, y, 0), lerpf(0.0152, 0.0208, (-0.0120 - y) / 0.020), 0.0010, 28)
		for i in 8:                                   # Lufteinlass oben
			var a := TAU * i / 8.0
			YardParts.black(k)
			k.box(c + Vector3(cos(a) * 0.0193, 0.0030, sin(a) * 0.0193), Vector3(0.0012, 0.0110, 0.0040), Basis(Vector3.UP, -a), 0.0003)
		brass(k)
		k.lathe(c, [Vector2(0.0060, 0.0180), Vector2(0.0060, 0.0215), Vector2(0, 0.0220)], 6)
	plastic(k, 7)                                     # Spange um die Ferse
	strap(k, GearParts.bend([Vector3(-0.0560, 0.002, 0.036), Vector3(-0.036, 0.002, 0.0495), Vector3(0, 0.002, 0.0530), Vector3(0.036, 0.002, 0.0495), Vector3(0.0560, 0.002, 0.036)], 5), 0.0130, 0.0040, Vector3.UP)
	for s: float in SIDES:
		screw(k, Vector3(s * 0.022, 0.002, 0.0545), Vector3.BACK, 0.0028)
	glow(k, 12)
	k.box(Vector3(0, 0.002, 0.0552), Vector3(0.014, 0.0030, 0.0014), Basis(), 0.0004)


## Wurfanker: vier geschmiedete Zinken mit Schneide, Leuchtring, Öse
static func hook(k: MeshKit) -> void:
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0, -0.0790), Vector2(0.0090, -0.0780), Vector2(0.0145, -0.0720), Vector2(0.0165, -0.0620), Vector2(0.0165, -0.0440), Vector2(0.0130, -0.0400), Vector2(0.0115, -0.0360), Vector2(0.0115, -0.0060), Vector2(0.0150, -0.0030), Vector2(0.0150, 0.0002), Vector2(0.0120, 0.0010)], 28)
	k.lathe(Vector3.ZERO, [Vector2(0.0120, 0.0125), Vector2(0.0150, 0.0130), Vector2(0.0150, 0.0165), Vector2(0.0105, 0.0200), Vector2(0.0090, 0.0240)], 28)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	for i in 6:                                       # Umwicklung am Schaft
		k.ring(Vector3(0, -0.0335 + i * 0.0050, 0), 0.0112, 0.0026, 24)
	glow(k, 13)
	k.lathe(Vector3.ZERO, [Vector2(0.0125, 0.0005), Vector2(0.0158, 0.0020), Vector2(0.0158, 0.0110), Vector2(0.0125, 0.0130)], 28)
	steel(k, 1.0)
	hoop(k, Vector3(0, 0.0290, 0), Vector3.BACK, 0.0080, 0.0026, 20)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var p := GearParts.bend([o * 0.012 + Vector3(0, -0.0560, 0), o * 0.030 + Vector3(0, -0.0740, 0), o * 0.056 + Vector3(0, -0.0800, 0), o * 0.082 + Vector3(0, -0.0680, 0), o * 0.097 + Vector3(0, -0.0430, 0), o * 0.102 + Vector3(0, -0.0170, 0)], 5)
		var rows := []
		steel(k, 0.7)
		for j in p.size():
			var t := float(j) / (p.size() - 1)
			var dir: Vector3 = ((p[mini(j + 1, p.size() - 1)] as Vector3) - (p[maxi(j - 1, 0)] as Vector3)).normalized()
			var flat := smoothstep(0.62, 0.86, t)       # vorn flach geschmiedet und spitz
			var r := lerpf(0.0078, 0.0050, t)
			if j == 0:
				rows.append([p[j], Vector3.ZERO, Vector3.ZERO])
			rows.append([p[j], side * maxf(lerpf(r, 0.0098 * (1.0 - smoothstep(0.84, 1.0, t)), flat), 0.0006), side.cross(dir) * maxf(lerpf(r, 0.0022, flat), 0.0006)])
		rows.append([p[-1], Vector3.ZERO, Vector3.ZERO])
		ToolParts.loft(k, rows, 2.4, 18)
		YardParts.iron(k)                              # Schweißraupe am Schaft
		ToolParts.turned(k, o * 0.0135 + Vector3(0, -0.0575, 0), (p[2] as Vector3) - (p[0] as Vector3), [Vector2(0.0075, -0.003), Vector2(0.0100, 0.000), Vector2(0.0098, 0.0035), Vector2(0.0075, 0.0055)], 16)


static func cup(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.BONE, 9)
	k.lathe(Vector3.ZERO, [Vector2(0, -0.0565), Vector2(0.0255, -0.0565), Vector2(0.0258, -0.0600), Vector2(0.0270, -0.0600), Vector2(0.0280, -0.0580), Vector2(0.0375, 0.0480)], 44)
	k.tone = Craft.tone(Craft.CLOTH, 20)               # Manschette aus Wellpappe
	k.lathe(Vector3.ZERO, [Vector2(0.0302, -0.0290), Vector2(0.0318, -0.0285), Vector2(0.0366, 0.0240), Vector2(0.0350, 0.0245)], 44)
	for i in 40:
		var a := TAU * i / 40.0
		if absf(wrapf(a - PI * 1.5, -PI, PI)) < 0.42:    # vorn bleibt Platz für das Zeichen
			continue
		var o := Vector3(cos(a), 0, sin(a))
		pipe(k, [o * 0.0318 + Vector3(0, -0.0265, 0), o * 0.0362 + Vector3(0, 0.0215, 0)], 0.0011, 5)
	k.tone = Craft.tone(Craft.BONE, 9)
	ToolParts.turned(k, Vector3(0, -0.002, -0.0336), Vector3(0, -0.09, -1), [Vector2(0.0105, 0), Vector2(0.0105, 0.0012), Vector2(0, 0.0014)], 28)
	k.tone = Craft.tone(Craft.LACQUER, 20)
	var t := Basis(Vector3.BACK, -0.6)
	ToolParts.loft(k, [[Vector3(0, -0.002, -0.0342), Vector3.ZERO, Vector3.ZERO], [Vector3(0, -0.002, -0.0342), t.x * 0.0046, t.y * 0.0066], [Vector3(0, -0.002, -0.0356), t.x * 0.0036, t.y * 0.0056], [Vector3(0, -0.002, -0.0359), Vector3.ZERO, Vector3.ZERO]], 2.0, 20)
	plastic(k, 7)                                     # Deckel mit Trinköffnung
	k.lathe(Vector3.ZERO, [Vector2(0.0375, 0.0460), Vector2(0.0412, 0.0465), Vector2(0.0416, 0.0490), Vector2(0.0400, 0.0515), Vector2(0.0385, 0.0525), Vector2(0.0385, 0.0590), Vector2(0.0372, 0.0655), Vector2(0.0362, 0.0685), Vector2(0.0338, 0.0685), Vector2(0.0325, 0.0640), Vector2(0.0140, 0.0632), Vector2(0.0120, 0.0645), Vector2(0, 0.0645)], 44)
	YardParts.black(k)
	k.box(Vector3(0, 0.0640, -0.0265), Vector3(0.0110, 0.0012, 0.0042), Basis(), 0.0005)
	k.lathe(Vector3(0, 0.0636, 0.0230), [Vector2(0.0012, 0), Vector2(0, 0.0004)], 8)


static func map_tube(k: MeshKit) -> void:
	var c := Vector3(0, -0.0495, 0.150)
	k.tone = Craft.tone(Craft.BONE, 9)
	ToolParts.turned(k, c, Vector3.RIGHT, [Vector2(0.0150, -0.1500), Vector2(0.0205, -0.1500), Vector2(0.0212, -0.1490), Vector2(0.0212, 0.1490), Vector2(0.0205, 0.1500), Vector2(0.0150, 0.1500)], 36)
	k.tone = Craft.tone(Craft.LACQUER, 4)               # blau bedruckte Außenseite mit Rasterlinien
	ToolParts.turned(k, c, Vector3.RIGHT, [Vector2(0.0210, -0.0595), Vector2(0.0223, -0.0590), Vector2(0.0223, 0.0590), Vector2(0.0210, 0.0595)], 36)
	k.tone = Craft.tone(Craft.BONE, 9)
	for i in 9:
		hoop(k, c + Vector3(-0.048 + i * 0.012, 0, 0), Vector3.RIGHT, 0.0221, 0.0004, 32, 4)
	for i in 10:
		var a := TAU * i / 10.0
		pipe(k, [c + Vector3(-0.056, cos(a) * 0.0221, sin(a) * 0.0221), c + Vector3(0.056, cos(a) * 0.0221, sin(a) * 0.0221)], 0.0004, 4)
	for s: float in SIDES:
		k.tone = Craft.tone(Craft.BONE, 15)            # Papierlagen am Ende
		var spiral := PackedVector3Array()
		for i in 64:
			var a := TAU * i / 16.0
			spiral.append(c + Vector3(s * 0.1500, cos(a) * (0.0040 + i * 0.00024), sin(a) * (0.0040 + i * 0.00024)))
		k.tube(spiral, 0.0009, 5)
		YardParts.black(k)
		ToolParts.turned(k, c + Vector3(s * 0.1470, 0, 0), Vector3(s, 0, 0), [Vector2(0.0155, 0), Vector2(0, 0.0004)], 24)
		cloth(k, 20)                                  # Lederriemen zum Gürtel
		ToolParts.turned(k, c + Vector3(s * 0.0950, 0, 0), Vector3.RIGHT, [Vector2(0.0212, -0.0088), Vector2(0.0245, -0.0082), Vector2(0.0245, 0.0082), Vector2(0.0212, 0.0088)], 36)
		strap(k, [Vector3(s * 0.0950, -0.052, 0.1262), Vector3(s * 0.0950, -0.030, 0.1262), Vector3(s * 0.0950, -0.008, 0.1282), Vector3(s * 0.0950, -0.004, 0.1310)], 0.0165, 0.0034, Vector3.RIGHT)
		brass(k)
		for q: Array in [[0.0085, 0.0, 0.0026, 0.0150], [-0.0085, 0.0, 0.0026, 0.0150], [0.0, 0.0065, 0.0190, 0.0024], [0.0, -0.0065, 0.0190, 0.0024], [0.0, 0.0, 0.0022, 0.0130]]:
			k.box(c + Vector3(s * 0.0950 + float(q[0]), float(q[1]), 0.0255), Vector3(q[2], q[3], 0.0026), Basis(), 0.0006)


## Kletterschuh: Sohle mit Haftlamellen, Zehenkappe, Riemen mit Schnalle
static func climb_shoe(k: MeshKit) -> void:
	var row := func(y: float, g: float) -> Array:
		return [Vector3(0, y, -0.0300), Vector3(0.0560 + g, 0, 0), Vector3(0, 0, 0.0570 + g)]
	rubber(k)
	ToolParts.loft(k, [[Vector3(0, -0.0415, -0.030), Vector3.ZERO, Vector3.ZERO], row.call(-0.0415, 0.0040), row.call(-0.0395, 0.0080), row.call(-0.0240, 0.0085), row.call(-0.0190, 0.0050), row.call(-0.0130, 0.0040), row.call(-0.0120, 0.0010), [Vector3(0, -0.0120, -0.030), Vector3.ZERO, Vector3.ZERO]], 3.4, 48)
	k.tone = Craft.tone(Craft.LACQUER, 5)               # Rand
	ToolParts.loft(k, [row.call(-0.0290, 0.0075), row.call(-0.0285, 0.0098), row.call(-0.0235, 0.0098), row.call(-0.0230, 0.0075)], 3.4, 48)
	plastic(k, 5)
	ToolParts.loft(k, [row.call(-0.0130, -0.0080), row.call(-0.0060, -0.0090), row.call(-0.0040, -0.0130), [Vector3(0, -0.0040, -0.030), Vector3.ZERO, Vector3.ZERO]], 3.4, 48)
	YardParts.black(k)
	for i in 36:                                      # Lamellen rundum, sie folgen dem Rand der Sohle
		var a := TAU * i / 36.0
		var o := Vector3(signf(cos(a)) * pow(absf(cos(a)), 2.0 / 3.4) * 0.0645, -0.0345, -0.030 + signf(sin(a)) * pow(absf(sin(a)), 2.0 / 3.4) * 0.0655)
		var out := Vector3(signf(cos(a)) * pow(absf(cos(a)), 1.41), 0, signf(sin(a)) * pow(absf(sin(a)), 1.41)).normalized()
		k.box(o, Vector3(0.0040, 0.0080, 0.0030), Basis(Vector3.UP, atan2(-out.z, out.x)), 0.0006)
	cloth(k, 7)
	for z: float in [-0.055, 0.0]:
		strap(k, GearParts.bend([Vector3(-0.0630, -0.0200, z), Vector3(-0.0520, -0.0050, z), Vector3(0, 0.0000, z), Vector3(0.0520, -0.0050, z), Vector3(0.0630, -0.0200, z)], 5), 0.0150, 0.0030, Vector3.BACK)
	for s: float in SIDES:
		screw(k, Vector3(s * 0.0640, -0.0180, -0.055), Vector3(s, 0, 0), 0.0030)
		screw(k, Vector3(s * 0.0640, -0.0180, 0.0), Vector3(s, 0, 0), 0.0030)


## Manschette am Handgelenk, at legt ihre Achse (y) an den Arm. s: Seite der Schnalle
static func cuff(k: MeshKit, at: Transform3D, s: float) -> void:
	var was := k.xf
	k.xf = was * at
	cloth(k, 5)
	k.lathe(Vector3.ZERO, [Vector2(0.0300, -0.0290), Vector2(0.0345, -0.0295), Vector2(0.0360, -0.0270), Vector2(0.0352, -0.0245), Vector2(0.0372, -0.0220), Vector2(0.0372, 0.0200), Vector2(0.0352, 0.0230), Vector2(0.0362, 0.0255), Vector2(0.0348, 0.0280), Vector2(0.0300, 0.0275)], 40)
	k.tone = Craft.tone(Craft.CLOTH, 7)
	for y: float in [-0.0245, 0.0230]:                # Nähte
		k.ring(Vector3(0, y, 0), 0.0357, 0.0009, 40)
	rubber(k)                                         # Riemen mit Griffnoppen
	k.lathe(Vector3.ZERO, [Vector2(0.0368, -0.0090), Vector2(0.0392, -0.0085), Vector2(0.0392, 0.0055), Vector2(0.0368, 0.0060)], 40)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		if absf(wrapf(a - (0.0 if s > 0.0 else PI), -PI, PI)) > 0.45:
			k.box(Vector3(cos(a) * 0.0392, -0.0015, sin(a) * 0.0392), Vector3(0.0022, 0.0080, 0.0050), Basis(Vector3.UP, -a), 0.0007)
	brass(k)
	for q: Array in [[0.0085, 0.0, 0.0190, 0.0024], [-0.0085, 0.0, 0.0190, 0.0024], [0.0, 0.0086, 0.0024, 0.0190], [0.0, -0.0086, 0.0024, 0.0190], [0.0, 0.0, 0.0020, 0.0190]]:
		k.box(Vector3(s * 0.0405, -0.0015 + float(q[0]), float(q[1])), Vector3(0.0028, q[3], q[2]), Basis(), 0.0007)
	k.xf = was


# --- Schubsgewehr ---

static func rifle(k: MeshKit) -> void:
	# Gehäuse blau mit Fuge, weißer Zierstreifen, Schrauben
	k.tone = Craft.tone(Craft.SHELL, 4)
	along(k, [[-0.272, 0.052, 0.0165, 0.0220], [-0.268, 0.053, 0.0205, 0.0290], [-0.250, 0.055, 0.0235, 0.0335], [-0.060, 0.056, 0.0245, 0.0345], [0.030, 0.056, 0.0245, 0.0345], [0.066, 0.052, 0.0225, 0.0290], [0.080, 0.048, 0.0180, 0.0230]], 5.0, 40)
	YardParts.black(k)
	along(k, [[-0.0620, 0.056, 0.0240, 0.0340], [-0.0618, 0.056, 0.0249, 0.0349], [-0.0602, 0.056, 0.0249, 0.0349], [-0.0600, 0.056, 0.0240, 0.0340]], 5.0, 40)
	for s: float in SIDES:
		plastic(k, 9)
		box(k, s * 0.0240 - 0.0016, s * 0.0240 + 0.0016, 0.0500, 0.0600, -0.236, -0.072, 0.0008)
		box(k, s * 0.0244 - 0.0016, s * 0.0244 + 0.0016, 0.0500, 0.0600, -0.050, 0.018, 0.0008)
		glow(k, 12)                                   # Druckanzeige
		for i in 5:
			box(k, s * 0.0246 - 0.0008, s * 0.0246 + 0.0008, 0.0660, 0.0700, -0.046 + i * 0.0100, -0.039 + i * 0.0100, 0.0004)
		YardParts.black(k)                            # Lüftung
		for i in 6:
			k.box(Vector3(s * 0.0240, 0.0385, -0.215 + i * 0.0100), Vector3(0.0022, 0.0130, 0.0040), Basis(Vector3.RIGHT, 0.45), 0.0008)
		for q: Vector2 in [Vector2(-0.246, 0.071), Vector2(-0.246, 0.040), Vector2(-0.076, 0.074), Vector2(0.044, 0.070), Vector2(0.046, 0.036)]:
			screw(k, Vector3(s * 0.0236, q.y, q.x), Vector3(s, 0, 0), 0.0034)
	# Verschluss mit Kammergriff rechts
	steel(k, 1.0)
	box(k, 0.0225, 0.0262, 0.0720, 0.0800, -0.150, -0.060, 0.0010)
	pipe(k, GearParts.bend([Vector3(0.022, 0.076, -0.072), Vector3(0.036, 0.072, -0.070), Vector3(0.044, 0.060, -0.064)], 4), 0.0034, 10)
	plastic(k, 7)
	k.lathe(Vector3(0.0445, 0.0510, -0.0630), [Vector2(0, 0), Vector2(0.0062, 0.0020), Vector2(0.0078, 0.0070), Vector2(0.0062, 0.0120), Vector2(0, 0.0140)], 18)
	# Lauf mit Kühlmantel, Messingring, weiche Kugelmündung mit Trichter
	YardParts.iron(k)
	ToolParts.turned(k, Vector3(0, 0.0680, -0.250), Vector3.FORWARD, [Vector2(0.0160, 0), Vector2(0.0160, 0.445), Vector2(0.0130, 0.450)], 32)
	for i in 14:
		ToolParts.turned(k, Vector3(0, 0.0680, -0.532 - i * 0.0090), Vector3.FORWARD, [Vector2(0.0158, 0), Vector2(0.0178, 0.0008), Vector2(0.0178, 0.0040), Vector2(0.0158, 0.0048)], 28)
	brass(k)
	ToolParts.turned(k, Vector3(0, 0.0680, -0.500), Vector3.FORWARD, [Vector2(0.0160, 0), Vector2(0.0212, 0.001), Vector2(0.0216, 0.004), Vector2(0.0190, 0.0075), Vector2(0.0190, 0.0115), Vector2(0.0216, 0.015), Vector2(0.0212, 0.018), Vector2(0.0160, 0.019)], 36)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.turned(k, Vector3(0, 0.0680, -0.690), Vector3.FORWARD, [Vector2(0.0160, -0.004), Vector2(0.0215, 0.000), Vector2(0.0225, 0.010), Vector2(0.0215, 0.030), Vector2(0.0245, 0.060), Vector2(0.0330, 0.092), Vector2(0.0400, 0.104), Vector2(0.0404, 0.109), Vector2(0.0380, 0.1100), Vector2(0.0350, 0.105), Vector2(0.0240, 0.075), Vector2(0.0160, 0.040)], 40)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	ToolParts.turned(k, Vector3(0, 0.0680, -0.690), Vector3.FORWARD, [Vector2(0.0210, 0.012), Vector2(0.0240, 0.013), Vector2(0.0240, 0.022), Vector2(0.0210, 0.023)], 36)
	plastic(k, 9)                                     # der Schaumball steckt schon drin
	ToolParts.turned(k, Vector3(0, 0.0680, -0.690), Vector3.FORWARD, [Vector2(0.0180, 0.030), Vector2(0.0176, 0.038), Vector2(0.0120, 0.047), Vector2(0, 0.051)], 24)
	# Vorderschaft mit Griffrillen
	plastic(k, 7)
	along(k, [[-0.428, 0.040, 0.0150, 0.0180], [-0.424, 0.039, 0.0195, 0.0220], [-0.400, 0.039, 0.0215, 0.0235], [-0.280, 0.039, 0.0215, 0.0235], [-0.256, 0.040, 0.0200, 0.0220]], 4.0, 36)
	rubber(k)
	for i in 8:
		along(k, [[-0.3965 + i * 0.0140, 0.036, 0.0205, 0.0215], [-0.3960 + i * 0.0140, 0.036, 0.0232, 0.0238], [-0.3895 + i * 0.0140, 0.036, 0.0232, 0.0238], [-0.3890 + i * 0.0140, 0.036, 0.0205, 0.0215]], 4.0, 32)
	# Magazin: Druckluftflasche unter dem Gehäuse
	k.tone = Craft.tone(Craft.LACQUER, 19)
	ToolParts.turned(k, Vector3(0, 0.0015, -0.118), Vector3.FORWARD, [Vector2(0.0100, 0), Vector2(0.0185, 0.004), Vector2(0.0218, 0.014), Vector2(0.0218, 0.104), Vector2(0.0205, 0.118), Vector2(0.0160, 0.128), Vector2(0.0090, 0.134), Vector2(0, 0.136)], 36)
	k.tone = Craft.tone(Craft.BONE, 9)
	ToolParts.turned(k, Vector3(0, 0.0015, -0.118), Vector3.FORWARD, [Vector2(0.0215, 0.040), Vector2(0.0222, 0.041), Vector2(0.0222, 0.062), Vector2(0.0215, 0.063)], 36)
	YardParts.iron(k)
	for z: float in [-0.146, -0.226]:
		ToolParts.turned(k, Vector3(0, 0.0015, z), Vector3.FORWARD, [Vector2(0.0215, 0), Vector2(0.0236, 0.0006), Vector2(0.0236, 0.0084), Vector2(0.0215, 0.0090)], 32)
		box(k, -0.0060, 0.0060, 0.018, 0.030, z - 0.009, z, 0.001)
	brass(k)
	ToolParts.turned(k, Vector3(0, 0.0015, -0.118), Vector3.BACK, [Vector2(0.0095, 0), Vector2(0.0095, 0.006), Vector2(0.0060, 0.008), Vector2(0.0060, 0.016), Vector2(0, 0.016)], 6)
	# Griff, Abzug mit Bügel
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.6)
	var row := func(t: float, w: float, d: float) -> Array: return [Vector3(0, lerpf(0.030, -0.086, t), lerpf(-0.002, 0.032, t)), Vector3(w, 0, 0), Vector3(0, d * 0.28, d)]
	ToolParts.loft(k, [row.call(0.0, 0.0140, 0.0200), row.call(0.20, 0.0148, 0.0185), row.call(0.42, 0.0158, 0.0200), row.call(0.70, 0.0150, 0.0185), row.call(0.92, 0.0162, 0.0205), row.call(1.0, 0.0145, 0.0185), [Vector3(0, -0.086, 0.032), Vector3.ZERO, Vector3.ZERO]], 3.0, 28)
	for i in 5:
		var t := 0.30 + i * 0.13
		for s: float in SIDES:
			k.box(Vector3(s * 0.0150, lerpf(0.030, -0.086, t), lerpf(-0.002, 0.032, t)), Vector3(0.0030, 0.0040, 0.0240), Basis(Vector3.RIGHT, 0.28), 0.0010)
	YardParts.iron(k)
	pipe(k, GearParts.bend([Vector3(0, 0.022, -0.094), Vector3(0, -0.006, -0.092), Vector3(0, -0.018, -0.074), Vector3(0, -0.018, -0.040), Vector3(0, -0.008, -0.020), Vector3(0, 0.004, -0.014)], 5), 0.0036, 10)
	brass(k)
	strap(k, GearParts.bend([Vector3(0, 0.024, -0.052), Vector3(0, 0.010, -0.058), Vector3(0, -0.006, -0.050)], 5), 0.0080, 0.0044, Vector3.RIGHT)
	# Schaft mit Aussparung, Wangenauflage, Gummikappe
	k.tone = Craft.tone(Craft.SHELL, 5)
	along(k, [[0.070, 0.050, 0.0150, 0.0215], [0.074, 0.050, 0.0185, 0.0245], [0.110, 0.049, 0.0180, 0.0230], [0.160, 0.046, 0.0190, 0.0270], [0.230, 0.040, 0.0200, 0.0350], [0.292, 0.0375, 0.0205, 0.0405]], 4.4, 36)
	YardParts.black(k)
	for s: float in SIDES:
		ToolParts.plate(k, PackedVector2Array([Vector2(0.150, 0.036), Vector2(0.158, 0.030), Vector2(0.246, 0.017), Vector2(0.256, 0.024), Vector2(0.256, 0.040), Vector2(0.246, 0.046), Vector2(0.158, 0.046)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(s * 0.0198, 0, 0)), 0.0008, 0.0003)
		screw(k, Vector3(s * 0.0178, 0.050, 0.094), Vector3(s, 0, 0), 0.0036)
		YardParts.black(k)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
	along(k, [[0.112, 0.080, 0.0110, 0.0050], [0.118, 0.083, 0.0155, 0.0110], [0.180, 0.086, 0.0165, 0.0120], [0.238, 0.083, 0.0155, 0.0110], [0.246, 0.080, 0.0110, 0.0050]], 3.0, 28)
	along(k, [[0.288, 0.0345, 0.0185, 0.0500], [0.291, 0.0340, 0.0218, 0.0545], [0.306, 0.0335, 0.0218, 0.0545], [0.3145, 0.0335, 0.0180, 0.0490]], 4.4, 36)
	YardParts.black(k)
	for i in 6:
		box(k, -0.0150, 0.0150, -0.006 + i * 0.0155, -0.0025 + i * 0.0155, 0.3135, 0.3150, 0.0006)
	# Zielfernrohr auf Montageringen: Türme, Drehring, vergütete Linsen
	YardParts.iron(k)
	box(k, -0.0085, 0.0085, 0.0880, 0.0960, -0.130, 0.040, 0.0015)
	for i in 11:
		box(k, -0.0100, 0.0100, 0.0935, 0.0985, -0.126 + i * 0.0150, -0.1185 + i * 0.0150, 0.0010)
	for z: float in [-0.100, 0.010]:
		box(k, -0.0095, 0.0095, 0.0960, 0.1200, z - 0.009, z + 0.009, 0.0020)
		ToolParts.turned(k, Vector3(0, 0.1390, z - 0.009), Vector3.BACK, [Vector2(0.0170, 0), Vector2(0.0212, 0.001), Vector2(0.0212, 0.017), Vector2(0.0170, 0.018)], 32)
		for s: float in SIDES:
			YardParts.bolt(k, Vector3(s * 0.0095, 0.105, z), Vector3(s, 0, 0), 0.0036)
			YardParts.iron(k)
	plastic(k, 7)
	ToolParts.turned(k, Vector3(0, 0.1390, -0.190), Vector3.BACK, [Vector2(0.0215, 0.006), Vector2(0.0232, 0.000), Vector2(0.0262, 0.001), Vector2(0.0268, 0.006), Vector2(0.0268, 0.044), Vector2(0.0240, 0.054), Vector2(0.0172, 0.066), Vector2(0.0172, 0.196), Vector2(0.0225, 0.208), Vector2(0.0245, 0.216), Vector2(0.0245, 0.268), Vector2(0.0232, 0.273), Vector2(0.0205, 0.273), Vector2(0.0195, 0.268)], 40)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	for i in 18:                                      # geriffelter Drehring
		var a := TAU * i / 18.0
		k.box(Vector3(cos(a) * 0.0246, 0.1390 + sin(a) * 0.0246, 0.050), Vector3(0.0022, 0.0040, 0.0140), Basis(Vector3.BACK, a), 0.0006)
	steel(k, 1.0)
	for q: Array in [[Vector3(0, 0.1550, -0.045), Vector3.UP], [Vector3(0.0160, 0.1390, -0.045), Vector3.RIGHT]]:
		var pr := [Vector2(0.0110, 0), Vector2(0.0110, 0.004), Vector2(0.0090, 0.005), Vector2(0.0105, 0.006), Vector2(0.0105, 0.0135), Vector2(0.0092, 0.0155), Vector2(0, 0.0155)]
		ToolParts.turned(k, q[0], q[1], pr, 24)
	k.tone = Craft.tone(Craft.GLASS, 4, 1.0)
	ToolParts.turned(k, Vector3(0, 0.1390, -0.190), Vector3.FORWARD, [Vector2(0.0230, -0.0060), Vector2(0.0120, -0.0030), Vector2(0, -0.0020)], 32)
	ToolParts.turned(k, Vector3(0, 0.1390, 0.078), Vector3.BACK, [Vector2(0.0205, 0.0), Vector2(0.0110, 0.0020), Vector2(0, 0.0026)], 32)


# --- Schweißen ---

static func welder(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.LACQUER, 17)
	along(k, [[-0.150, 0.149, 0.0830, 0.1080], [-0.148, 0.149, 0.0850, 0.1100], [0.148, 0.149, 0.0850, 0.1100], [0.150, 0.149, 0.0830, 0.1080]], 12.0, 52)
	for z: float in SIDES:                            # Stoßrahmen aus Kunststoff vorn und hinten
		plastic(k, 7)
		var a := z * 0.1425
		var b := z * 0.1720
		along(k, [[minf(a, b), 0.150, 0.0860, 0.1120], [minf(a, b) + 0.004, 0.150, 0.0920, 0.1180], [maxf(a, b) - 0.004, 0.150, 0.0920, 0.1180], [maxf(a, b), 0.150, 0.0860, 0.1120]], 8.0, 52)
		for x: float in SIDES:
			for y: float in [0.046, 0.254]:
				screw(k, Vector3(x * 0.0760, y, z * 0.1722), Vector3(0, 0, z), 0.0046)
			rubber(k)                                 # Füße
			stack(k, [[0.0, z * 0.134, 0.0150, 0.0220], [0.003, z * 0.134, 0.0175, 0.0250], [0.020, z * 0.134, 0.0165, 0.0240], [0.034, z * 0.134, 0.0130, 0.0200]], 5.0, 24, x * 0.0655)
			plastic(k, 7)
	for s: float in SIDES:                            # Seiten: Kiemen, heller Streifen, Schrauben
		plastic(k, 7)
		box(k, s * 0.0850 - 0.0012, s * 0.0850 + 0.0012, 0.094, 0.200, -0.030, 0.110, 0.0008)
		for i in 7:
			k.tone = Craft.tone(Craft.LACQUER, 17)
			k.box(Vector3(s * 0.0866, 0.1050 + i * 0.0142, 0.040), Vector3(0.0070, 0.0100, 0.1300), Basis(Vector3.BACK, s * 0.55), 0.0012)
		plastic(k, 9)
		box(k, s * 0.0850 - 0.0012, s * 0.0850 + 0.0012, 0.2180, 0.2310, -0.140, 0.120, 0.0008)
		for q: Vector2 in [Vector2(-0.130, 0.060), Vector2(0.130, 0.060), Vector2(-0.130, 0.206), Vector2(0.130, 0.206)]:
			screw(k, Vector3(s * 0.0850, q.y, q.x), Vector3(s, 0, 0), 0.0040)
	# Schaltfeld: Anzeige, Drehknöpfe, Kippschalter, LED
	YardParts.dark(k)
	box(k, -0.0720, 0.0720, 0.112, 0.246, -0.1765, -0.1700, 0.0020)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
	GearParts.frame(k, Vector3(-0.0265, 0.2115, -0.1765), 0.0360, 0.0205, 0.0035, -0.0030, 0.0010, 0.0008)
	glow(k, 12)
	box(k, -0.0595, 0.0065, 0.1940, 0.2290, -0.1782, -0.1760, 0.0008)
	YardParts.black(k)                                # Ziffern 120 als Segmente
	for q: Array in [[-0.0110, "1"], [-0.0260, "2"], [-0.0410, "0"]]:
		_digit(k, Vector3(q[0], 0.2115, -0.1784), q[1], 0.0100, 0.0220)
	for i in 3:
		glow(k, [10, 13, 12][i])
		ToolParts.turned(k, Vector3(0.0350, 0.2260 - i * 0.0140, -0.1765), Vector3.FORWARD, [Vector2(0.0040, 0), Vector2(0.0040, 0.0020), Vector2(0.0024, 0.0036), Vector2(0, 0.0040)], 16)
		k.tone = Craft.tone(Craft.BONE, 9)
		box(k, 0.0450, 0.0600 - (i % 2) * 0.004, 0.2252 - i * 0.0140, 0.2268 - i * 0.0140, -0.1770, -0.1762, 0.0002)
	for q: Array in [[Vector3(0.0390, 0.1650, -0.1765), 0.0190], [Vector3(-0.0300, 0.1610, -0.1765), 0.0150]]:
		var c: Vector3 = q[0]
		var r: float = q[1]
		k.tone = Craft.tone(Craft.BONE, 9)
		for i in 11:                                  # Skala
			var a := lerpf(-2.3, 2.3, i / 10.0)
			k.box(c + Vector3(-sin(a) * r * 1.24, cos(a) * r * 1.24, -0.0003), Vector3(0.0010, r * 0.20, 0.0008), Basis(Vector3.BACK, a), 0.0002)
		plastic(k, 7)
		ToolParts.turned(k, c, Vector3.FORWARD, [Vector2(r, 0), Vector2(r, 0.004), Vector2(r * 0.84, 0.0055), Vector2(r * 0.78, 0.0170), Vector2(r * 0.68, 0.0190), Vector2(0, 0.0190)], 32)
		for i in 14:
			var a := TAU * i / 14.0
			k.box(c + Vector3(cos(a) * r * 0.80, sin(a) * r * 0.80, -0.0110), Vector3(0.0018, 0.0026, 0.0110), Basis(Vector3.BACK, a), 0.0005)
		k.tone = Craft.tone(Craft.BONE, 9)
		k.box(c + Vector3(-r * 0.24, r * 0.38, -0.0192), Vector3(0.0018, r * 0.50, 0.0008), Basis(Vector3.BACK, 0.56), 0.0002)
	plastic(k, 19)
	k.box(Vector3(0.0040, 0.1250, -0.1780), Vector3(0.0180, 0.0110, 0.0060), Basis(Vector3.RIGHT, 0.25), 0.0014)
	# Buchsen mit Messinghals, rechts sitzt der Schlauch
	for x: float in [-0.044, 0.043]:
		var c := Vector3(x, 0.078, -0.1690)
		plastic(k, 7)
		ToolParts.turned(k, c, Vector3.FORWARD, [Vector2(0.0215, 0), Vector2(0.0215, 0.0060), Vector2(0.0190, 0.0080)], 28)
		brass(k)
		ToolParts.turned(k, c, Vector3.FORWARD, [Vector2(0.0170, 0.006), Vector2(0.0170, 0.0120), Vector2(0.0150, 0.0140), Vector2(0.0150, 0.0185), Vector2(0.0135, 0.0200), Vector2(0.0085, 0.0200), Vector2(0.0080, 0.0160), Vector2(0, 0.0160)], 28)
		for i in 10:
			var a := TAU * i / 10.0
			k.box(c + Vector3(cos(a) * 0.0170, sin(a) * 0.0170, -0.0095), Vector3(0.0018, 0.0030, 0.0050), Basis(Vector3.BACK, a), 0.0005)
	# Rückseite: Lüfter mit Gitter, Kabelanschluss
	var f := Vector3(0, 0.160, 0.1722)
	YardParts.black(k)
	ToolParts.turned(k, f, Vector3.BACK, [Vector2(0.0560, 0), Vector2(0, 0.0004)], 40)
	plastic(k, 7)
	ToolParts.turned(k, f, Vector3.BACK, [Vector2(0.0140, 0), Vector2(0.0140, 0.0024), Vector2(0, 0.0030)], 24)
	for i in 7:
		var a := TAU * i / 7.0
		k.box(f + Vector3(cos(a) * 0.0310, sin(a) * 0.0310, 0.0012), Vector3(0.0380, 0.0160, 0.0014), Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.12), 0.0004)
	steel(k)
	for r: float in [0.020, 0.032, 0.044, 0.056]:
		hoop(k, f + Vector3(0, 0, 0.0052), Vector3.BACK, r, 0.0013, 32, 6)
	for i in 4:
		var a := PI * i / 4.0
		pipe(k, [f + Vector3(cos(a) * 0.057, sin(a) * 0.057, 0.0060), f - Vector3(cos(a) * 0.057, sin(a) * 0.057, -0.0060)], 0.0013, 6)
	# Tragebügel: Rohr in zwei Haltern, Gummi in der Mitte
	YardParts.iron(k)
	for z: float in SIDES:
		stack(k, [[0.252, z * 0.110, 0.0250, 0.0200], [0.262, z * 0.110, 0.0240, 0.0190], [0.268, z * 0.110, 0.0160, 0.0140]], 5.0, 24)
		for x: float in SIDES:
			YardParts.bolt(k, Vector3(x * 0.0190, 0.2640, z * 0.110), Vector3.UP, 0.0034)
			YardParts.iron(k)
	pipe(k, GearParts.bend([Vector3(0, 0.255, -0.110), Vector3(0, 0.292, -0.108), Vector3(0, 0.320, -0.088), Vector3(0, 0.3290, -0.050), Vector3(0, 0.3300, 0), Vector3(0, 0.3290, 0.050), Vector3(0, 0.320, 0.088), Vector3(0, 0.292, 0.108), Vector3(0, 0.255, 0.110)], 5), 0.0090, 16)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.6)
	var pr := [Vector2(0.0090, -0.062)]
	for i in 9:
		pr.append_array([Vector2(0.0135, -0.0600 + i * 0.0134), Vector2(0.0135, -0.0510 + i * 0.0134), Vector2(0.0122, -0.0496 + i * 0.0134), Vector2(0.0122, -0.0480 + i * 0.0134)])
	pr.append(Vector2(0.0090, 0.062))
	ToolParts.turned(k, Vector3(0, 0.3298, 0), Vector3.BACK, pr, 24)


## Siebensegmentziffer, schaut nach -z, von dort aus lesbar. w, h: Breite und Höhe
static func _digit(k: MeshKit, c: Vector3, what: String, w: float, h: float) -> void:
	var on: String = {"0": "abcdef", "1": "bc", "2": "abged"}[what]
	var t := w * 0.18
	var at := {"a": Vector2(0, 0.5), "g": Vector2(0, 0), "d": Vector2(0, -0.5), "b": Vector2(-0.5, 0.25), "c": Vector2(-0.5, -0.25), "f": Vector2(0.5, 0.25), "e": Vector2(0.5, -0.25)}
	for s: String in on:
		var q: Vector2 = at[s]
		var flat := s in ["a", "g", "d"]
		k.box(c + Vector3(q.x * (w - t), q.y * (h - t), 0), Vector3(w - t * 1.4 if flat else t, t if flat else h * 0.5 - t * 1.4, 0.0008), Basis(), 0.0002)


## Brenner: Drahtspitze im Ursprung, Schwanenhals nach hinten oben, Griff mit Taster, Knickschutz am Schlauch
static func torch(k: MeshKit) -> void:
	steel(k, 1.0)
	k.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.0008, 0.0004), Vector2(0.0008, 0.0140)], 8)
	k.tone = Craft.tone(Craft.BRASS, 26)
	k.lathe(Vector3.ZERO, [Vector2(0.0012, 0.0075), Vector2(0.0024, 0.0080), Vector2(0.0034, 0.0120), Vector2(0.0034, 0.0300)], 16)
	brass(k)                                          # Gasdüse, innen hohl
	k.lathe(Vector3.ZERO, [Vector2(0.0040, 0.0200), Vector2(0.0064, 0.0095), Vector2(0.0074, 0.0090), Vector2(0.0080, 0.0110), Vector2(0.0092, 0.0230), Vector2(0.0108, 0.0300), Vector2(0.0108, 0.0540), Vector2(0.0095, 0.0560)], 32)
	for i in 4:
		k.ring(Vector3(0, 0.0420 + i * 0.0032, 0), 0.0108, 0.0009, 28)
	rubber(k)
	k.lathe(Vector3.ZERO, [Vector2(0.0095, 0.0550), Vector2(0.0118, 0.0560), Vector2(0.0118, 0.0660), Vector2(0.0090, 0.0690)], 28)
	var ax := Weld.AXIS.normalized()
	var neck := GearParts.bend([Vector3(0, 0.0660, 0), Vector3(0, 0.0980, 0.0040), Vector3(0, 0.1280, 0.0200), Vector3(0, 0.1420, 0.0480), Vector3(0, 0.1480, 0.0720)], 6)
	steel(k, 0.9)
	k.tube(PackedVector3Array(neck), 0.0070, 18)
	brass(k)
	for i: int in [2, 12]:
		ToolParts.turned(k, neck[i], (neck[i + 1] as Vector3) - (neck[i - 1] as Vector3), [Vector2(0.0070, -0.0045), Vector2(0.0092, -0.0040), Vector2(0.0092, 0.0040), Vector2(0.0070, 0.0045)], 6)
	# Griff entlang der Achse durch Weld.GRIP
	var c := Weld.GRIP
	var up := Vector3.RIGHT.cross(ax) * -1.0
	var ring := func(z: float, w: float, h: float) -> Array: return [c + ax * z, Vector3(w, 0, 0), up * h]
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.loft(k, [[c - ax * 0.0800, Vector3.ZERO, Vector3.ZERO], ring.call(-0.0800, 0.0090, 0.0100), ring.call(-0.0770, 0.0122, 0.0135), ring.call(-0.0600, 0.0150, 0.0165), ring.call(-0.0420, 0.0152, 0.0168)], 3.4, 32)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.7)
	var rows := []
	for i in 9:
		var z := -0.0420 + i * 0.0096
		rows.append(ring.call(z, 0.0156 + 0.0006 * (i % 2), 0.0172 + 0.0006 * (i % 2)))
		rows.append(ring.call(z + 0.0070, 0.0156 + 0.0006 * (i % 2), 0.0172 + 0.0006 * (i % 2)))
	ToolParts.loft(k, rows, 3.4, 32)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.loft(k, [ring.call(0.0420, 0.0150, 0.0165), ring.call(0.0620, 0.0146, 0.0158), ring.call(0.0780, 0.0120, 0.0130), ring.call(0.0810, 0.0095, 0.0100)], 3.4, 32)
	YardParts.black(k)
	for z: float in [-0.0425, 0.0420]:
		ToolParts.loft(k, [ring.call(z, 0.0148, 0.0162), ring.call(z, 0.0163, 0.0180), ring.call(z + 0.0012, 0.0163, 0.0180), ring.call(z + 0.0012, 0.0148, 0.0162)], 3.4, 32)
	for s: float in SIDES:
		screw(k, c + ax * -0.0580 + Vector3(s * 0.0149, 0, 0), Vector3(s, 0, 0), 0.0030)
		screw(k, c + ax * 0.0560 + Vector3(s * 0.0146, 0, 0), Vector3(s, 0, 0), 0.0030)
	plastic(k, 19)                                    # Taster unten vorn
	k.box(c - ax * 0.0440 - up * 0.0185, Vector3(0.0110, 0.0075, 0.0330), Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), 0.0022)
	rubber(k)
	var pr := [Vector2(0.0098, 0)]
	for i in 7:
		var r := lerpf(0.0096, 0.0070, i / 6.0)
		pr.append_array([Vector2(r, 0.0020 + i * 0.0062), Vector2(r, 0.0058 + i * 0.0062), Vector2(r * 0.80, 0.0066 + i * 0.0062), Vector2(r * 0.80, 0.0078 + i * 0.0062)])
	pr.append(Vector2(0, 0.0460))
	ToolParts.turned(k, c + ax * 0.0790, ax, pr, 24)


## Schweißhelm: gewölbte Schale mit Rippen, Rahmen um das Glas (bleibt aus Blender), Drehknöpfe
static func visor(k: MeshKit) -> void:
	plastic(k, 7)
	var shell := func(a: float, t: float, grow: float) -> Vector3:
		# a: Winkel um den Kopf, 0 ist vorn. t: 0 unten, 1 oben
		var y := lerpf(-0.212, 0.014, t) + 0.020 * absf(a) * (1.0 - t)
		var r := 1.0 + 0.030 * sin(t * PI) - 0.10 * pow(1.0 - t, 2.0)
		return Vector3(sin(a) * (0.186 * r + grow), y, -0.030 - cos(a) * (0.206 * r + grow))
	var nu := 28
	var nv := 10
	for side: float in [0.0, -0.005]:                 # außen und innen
		for j in nv:
			for i in nu:
				var q := []
				for o: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var a := lerpf(-1.52, 1.52, o.x / nu)
					var t := o.y / nv
					var p: Vector3 = shell.call(a, t, side)
					var u: Vector3 = (shell.call(a + 0.01, t, side) - shell.call(a - 0.01, t, side)) as Vector3
					var v: Vector3 = (shell.call(a, t + 0.01, side) - shell.call(a, t - 0.01, side)) as Vector3
					var n := u.cross(v).normalized()
					if n.dot(Vector3(sin(a), 0, -cos(a))) < 0.0:
						n = -n
					q.append([p, n if side == 0.0 else -n])
				k.quads(q[0][0], q[1][0], q[2][0], q[3][0], q[0][1], q[1][1], q[2][1], q[3][1])
	var edge := []                                    # Wulst rundum
	for i in 29: edge.append(shell.call(lerpf(-1.52, 1.52, i / 28.0), 1.0, -0.0025))
	for j in range(1, 10): edge.append(shell.call(1.52, 1.0 - j / 10.0, -0.0025))
	for i in 29: edge.append(shell.call(lerpf(1.52, -1.52, i / 28.0), 0.0, -0.0025))
	for j in range(1, 10): edge.append(shell.call(-1.52, j / 10.0, -0.0025))
	k.tone = Craft.tone(Craft.RUBBER, 7)
	k.tube(PackedVector3Array(edge), 0.0042, 8, true)
	k.tone = Craft.tone(Craft.SHELL, 5)                 # farbige Rippen auf der Stirn und am Kinn
	for q: Array in [[-1.05, 1.05, 0.90, 0.0034], [-0.95, 0.95, 0.16, 0.0038]]:
		var p := []
		for i in 25:
			p.append(shell.call(lerpf(q[0], q[1], i / 24.0), q[2], 0.0005))
		k.tube(PackedVector3Array(p), q[3], 8)
	YardParts.black(k)                                # Atemschlitze
	for s: float in SIDES:
		for i in 5:
			var a := s * (0.50 + i * 0.085)
			k.box(shell.call(a, 0.29, 0.0004), Vector3(0.0050, 0.0240, 0.0024), Basis(Vector3.UP, -a), 0.0008)
	# Rahmen um die Scheibe mit Schrauben
	k.tone = Craft.tone(Craft.SHELL, 5)
	var arc := func(x: float, y: float, out: float) -> Vector3:
		return Vector3(x, y, -0.030 - (0.2140 + out) * sqrt(maxf(0.0, 1.0 - pow(x / 0.2050, 2.0))))
	var ring := []
	for i in 17: ring.append(arc.call(lerpf(-0.0960, 0.0960, i / 16.0), -0.0420, 0.0070))
	for i in range(1, 6): ring.append(arc.call(0.0990, lerpf(-0.0420, -0.1200, i / 6.0), 0.0070))
	for i in 17: ring.append(arc.call(lerpf(0.0960, -0.0960, i / 16.0), -0.1200, 0.0070))
	for i in range(1, 6): ring.append(arc.call(-0.0990, lerpf(-0.1200, -0.0420, i / 6.0), 0.0070))
	k.tube(PackedVector3Array(ring), 0.0088, 12, true)
	for x: float in SIDES:
		for y: float in [-0.0440, -0.1180]:
			var p: Vector3 = arc.call(x * 0.0940, y, 0.0150)
			screw(k, p, Vector3(x * 0.42, 0, -0.9).normalized(), 0.0034)
	for s: float in SIDES:                            # Gelenke
		YardParts.iron(k)
		box(k, s * 0.1865 - 0.0025, s * 0.1865 + 0.0025, -0.020, 0.018, -0.044, 0.014, 0.0012)
		GearParts.knob(k, Vector3(s * 0.186, 0, 0), Vector3(s, 0, 0), 0.0185, 0.0140)
		steel(k, 0.8)
		ToolParts.turned(k, Vector3(s * 0.1995, 0, 0), Vector3(s, 0, 0), [Vector2(0.0085, 0), Vector2(0.0070, 0.0012), Vector2(0, 0.0014)], 20)


# --- Schweben ---

static func float_box(k: MeshKit) -> void:
	plastic(k, 7)                                     # Wanne mit Sicken
	stack(k, [[-0.092, 0.0, 0.200, 0.140], [-0.088, 0.0, 0.222, 0.160], [-0.076, 0.0, 0.230, 0.167], [0.136, 0.0, 0.234, 0.170], [0.146, 0.0, 0.230, 0.166]], 12.0, 56)
	for s: float in SIDES:
		for i in 7:
			if absf(i - 3) > 1.5:
				box(k, -0.150 + i * 0.050 - 0.007, -0.150 + i * 0.050 + 0.007, -0.070, 0.128, s * 0.1665 - 0.006, s * 0.1665 + 0.006, 0.003)
		for i in 4:
			box(k, s * 0.2305 - 0.006, s * 0.2305 + 0.006, -0.070, 0.128, -0.081 + i * 0.054 - 0.007, -0.081 + i * 0.054 + 0.007, 0.003)
	# Ecken aus lackiertem Blech, oben und unten verschraubt
	for x: float in SIDES:
		for z: float in SIDES:
			k.tone = Craft.tone(Craft.LACQUER, 17)
			box(k, minf(x * 0.186, x * 0.2395), maxf(x * 0.186, x * 0.2395), -0.092, 0.142, z * 0.1730 - 0.0022, z * 0.1730 + 0.0022, 0.0016)
			box(k, x * 0.2375 - 0.0022, x * 0.2375 + 0.0022, -0.092, 0.142, minf(z * 0.122, z * 0.1750), maxf(z * 0.122, z * 0.1750), 0.0016)
			pipe(k, [Vector3(x * 0.2355, -0.092, z * 0.1715), Vector3(x * 0.2355, 0.142, z * 0.1715)], 0.0056, 14)
			for y: float in [-0.076, 0.026, 0.124]:
				YardParts.bolt(k, Vector3(x * 0.205, y, z * 0.1752), Vector3(0, 0, z), 0.0042)
				YardParts.bolt(k, Vector3(x * 0.2397, y, z * 0.142), Vector3(x, 0, 0), 0.0042)
	# Deckel mit Wulst, Prägung, Dichtung
	rubber(k)
	stack(k, [[0.142, 0.0, 0.234, 0.170], [0.143, 0.0, 0.2375, 0.1735], [0.147, 0.0, 0.2375, 0.1735], [0.148, 0.0, 0.234, 0.170]], 12.0, 56)
	k.tone = Craft.tone(Craft.LACQUER, 17)
	stack(k, [[0.146, 0.0, 0.236, 0.172], [0.148, 0.0, 0.2415, 0.1765], [0.160, 0.0, 0.2415, 0.1765], [0.167, 0.0, 0.234, 0.169], [0.1685, 0.0, 0.222, 0.157], [0.1685, 0.0, 0.150, 0.110]], 12.0, 56)
	for x: float in [-0.165, 0.165]:
		box(k, x - 0.026, x + 0.026, 0.166, 0.1725, -0.125, 0.125, 0.003)
	# Klappgriff in Haltern
	YardParts.iron(k)
	for x: float in SIDES:
		stack(k, [[0.166, 0.0, 0.0140, 0.0160], [0.174, 0.0, 0.0130, 0.0150], [0.179, 0.0, 0.0090, 0.0100]], 5.0, 24, x * 0.076)
		screw(k, Vector3(x * 0.076, 0.1790, 0.0), Vector3.UP, 0.0034)
		YardParts.iron(k)
	pipe(k, GearParts.bend([Vector3(-0.076, 0.172, 0), Vector3(-0.072, 0.194, 0), Vector3(-0.054, 0.201, 0), Vector3(0.054, 0.201, 0), Vector3(0.072, 0.194, 0), Vector3(0.076, 0.172, 0)], 5), 0.0050, 12)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.6)
	ToolParts.turned(k, Vector3(0, 0.2010, 0), Vector3.RIGHT, [Vector2(0.0050, -0.045), Vector2(0.0084, -0.043), Vector2(0.0084, -0.015), Vector2(0.0074, -0.013), Vector2(0.0074, 0.013), Vector2(0.0084, 0.015), Vector2(0.0084, 0.043), Vector2(0.0050, 0.045)], 20)
	for s: float in SIDES:                            # Leuchtband im Rahmen, Spannverschlüsse
		plastic(k, 7)
		box(k, -0.132, 0.132, 0.041, 0.067, s * 0.1690 - 0.0030, s * 0.1690 + 0.0030, 0.0020)
		glow(k, 12)
		box(k, -0.125, 0.125, 0.0485, 0.0595, s * 0.1715 - 0.0018, s * 0.1715 + 0.0018, 0.0010)
		YardParts.black(k)
		for i in 9:
			box(k, -0.101 + i * 0.025, -0.099 + i * 0.025, 0.0480, 0.0600, s * 0.1722 - 0.0016, s * 0.1722 + 0.0016, 0.0002)
		for x: float in SIDES:
			var c := Vector3(x * 0.110, 0.132, s * 0.1735)
			brass(k)
			k.box(c + Vector3(0, -0.004, 0), Vector3(0.034, 0.030, 0.0040), Basis(), 0.0010)
			ToolParts.turned(k, c + Vector3(0, -0.012, s * 0.0045), Vector3.RIGHT, [Vector2(0, -0.0165), Vector2(0.0042, -0.0165), Vector2(0.0042, 0.0165), Vector2(0, 0.0165)], 14)
			steel(k, 1.0)
			k.box(c + Vector3(0, -0.002, s * 0.0068), Vector3(0.022, 0.032, 0.0026), Basis(Vector3.RIGHT, -0.10 * s), 0.0009)
			for j: float in SIDES:
				pipe(k, [c + Vector3(j * 0.0130, -0.010, s * 0.0056), c + Vector3(j * 0.0130, 0.022, s * 0.0060)], 0.0014, 8)
			brass(k)
			k.box(c + Vector3(0, 0.022, s * 0.0045), Vector3(0.034, 0.0070, 0.0060), Basis(), 0.0014)
	# Schwebeaggregat: Schale, Spulenkranz, Leuchtring, Antenne unten
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0.150, -0.110), Vector2(0.155, -0.104), Vector2(0.154, -0.094), Vector2(0.140, -0.090)], 56)
	steel(k)
	k.lathe(Vector3.ZERO, [Vector2(0.104, -0.128), Vector2(0.118, -0.129), Vector2(0.146, -0.116), Vector2(0.154, -0.106), Vector2(0.150, -0.098)], 56)
	for i in 24:
		var a := TAU * i / 24.0
		k.tone = Craft.tone(Craft.BRASS, 26)
		k.box(Vector3(cos(a) * 0.1350, -0.1210, sin(a) * 0.1350), Vector3(0.0220, 0.0050, 0.0080), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.45), 0.0018)
	glow(k, 12)
	k.lathe(Vector3.ZERO, [Vector2(0.078, -0.124), Vector2(0.084, -0.1300), Vector2(0.104, -0.1300), Vector2(0.110, -0.124)], 48)
	YardParts.dark(k)
	k.lathe(Vector3.ZERO, [Vector2(0, -0.1490), Vector2(0.024, -0.1480), Vector2(0.040, -0.1430), Vector2(0.048, -0.1330), Vector2(0.080, -0.1270), Vector2(0.080, -0.1200)], 48)
	for i in 6:
		var a := TAU * i / 6.0
		YardParts.bolt(k, Vector3(cos(a) * 0.0640, -0.1300, sin(a) * 0.0640), Vector3.DOWN, 0.0036)


## Schwebemodule an der Hüfte: Mantelgebläse mit Schaufeln, Leuchtring, Halter
static func float_unit(k: MeshKit) -> void:
	for s: float in SIDES:
		var c := Vector3(s * 0.2047, 0, 0.0195)
		plastic(k, 9)
		k.lathe(c, [Vector2(0.0400, 0.0130), Vector2(0.0385, 0.0050), Vector2(0.0385, -0.0250), Vector2(0.0420, -0.0400), Vector2(0.0520, -0.0440), Vector2(0.0610, -0.0380), Vector2(0.0665, -0.0240), Vector2(0.0675, -0.0040), Vector2(0.0650, 0.0100), Vector2(0.0580, 0.0190), Vector2(0.0500, 0.0220), Vector2(0.0440, 0.0205), Vector2(0.0400, 0.0130)], 52)
		plastic(k, 5)
		k.lathe(c, [Vector2(0.0665, -0.0160), Vector2(0.0686, -0.0150), Vector2(0.0686, -0.0080), Vector2(0.0670, -0.0070)], 52)
		glow(k, 12)
		k.lathe(c, [Vector2(0.0430, -0.0400), Vector2(0.0460, -0.0436), Vector2(0.0515, -0.0450), Vector2(0.0560, -0.0425)], 48)
		YardParts.iron(k)                             # Nabe und Schaufeln
		k.lathe(c, [Vector2(0, -0.0260), Vector2(0.0085, -0.0240), Vector2(0.0110, -0.0160), Vector2(0.0110, 0.0020), Vector2(0.0085, 0.0070), Vector2(0, 0.0100)], 28)
		for i in 9:
			var a := TAU * i / 9.0
			var o := Vector3(cos(a), 0, sin(a))
			var q := Vector3(-o.z, 0, o.x)
			steel(k)
			var tilt := func(t: float, w: float) -> Vector3: return (q * cos(t) + Vector3.UP * sin(t)) * w
			ToolParts.loft(k, [[c + o * 0.0100, tilt.call(0.9, 0.0060), Vector3.UP * 0.0007], [c + o * 0.0230, tilt.call(0.65, 0.0088), Vector3.UP * 0.0006], [c + o * 0.0378, tilt.call(0.42, 0.0098), Vector3.UP * 0.0005]], 2.0, 12)
		YardParts.iron(k)
		for i in 3:                                   # Streben unter dem Gebläse
			var a := TAU * i / 3.0 + 0.4
			pipe(k, [c + Vector3(0, -0.0220, 0), c + Vector3(cos(a) * 0.0400, -0.0300, sin(a) * 0.0400)], 0.0024, 8)
		for i in 6:
			var a := TAU * (i + 0.5) / 6.0
			screw(k, c + Vector3(cos(a) * 0.0530, 0.0210, sin(a) * 0.0530), Vector3(cos(a) * 0.25, 1, sin(a) * 0.25).normalized(), 0.0030)
		YardParts.dark(k)                             # Halter zum Gürtel
		box(k, minf(s * 0.106, s * 0.142), maxf(s * 0.106, s * 0.142), -0.0170, 0.0060, 0.0060, 0.0340, 0.0030)
		box(k, minf(s * 0.104, s * 0.110), maxf(s * 0.104, s * 0.110), -0.0260, 0.0140, -0.0020, 0.0420, 0.0020)
		for z: float in [0.0040, 0.0360]:
			YardParts.bolt(k, Vector3(s * 0.110, -0.0060, z), Vector3(s, 0, 0), 0.0034)
		rubber(k)
		pipe(k, GearParts.bend([Vector3(s * 0.112, 0.0040, 0.0300), Vector3(s * 0.124, 0.0160, 0.0400), Vector3(s * 0.142, 0.0100, 0.0480), Vector3(s * 0.156, -0.0060, 0.0480)], 5), 0.0028, 8)


# --- Seilrolle ---

static func trolley(k: MeshKit) -> void:
	for x: float in SIDES:                            # Wangen mit Aussparung, außen ein zweites Blech
		k.tone = Craft.tone(Craft.LACQUER, 17)
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.075, 0.000), Vector2(-0.066, -0.026), Vector2(-0.026, -0.042), Vector2(0.026, -0.042), Vector2(0.066, -0.026), Vector2(0.075, 0.000), Vector2(0.075, 0.034), Vector2(0.064, 0.049), Vector2(-0.064, 0.049), Vector2(-0.075, 0.034)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.0185, 0, 0)), 0.0028, 0.0010)
		YardParts.iron(k)
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.030, -0.040), Vector2(0.030, -0.040), Vector2(0.018, 0.010), Vector2(-0.018, 0.010)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.0225, 0, 0)), 0.0016, 0.0006)
		for z: float in SIDES:
			YardParts.bolt(k, Vector3(x * 0.0215, 0.0230, z * 0.0450), Vector3(x, 0, 0), 0.0070)
			ToolParts.turned(k, Vector3(x * 0.0215, 0.0405, z * 0.012), Vector3(x, 0, 0), [Vector2(0.0040, 0), Vector2(0.0034, 0.0012), Vector2(0, 0.0014)], 14)
	for z: float in SIDES:                            # Rollen mit Rille und Speichenlöchern
		var c := Vector3(0, 0.0230, z * 0.0450)
		brass(k)
		ToolParts.turned(k, c, Vector3.RIGHT, [Vector2(0.0070, -0.0110), Vector2(0.0130, -0.0110), Vector2(0.0150, -0.0070), Vector2(0.0240, -0.0070), Vector2(0.0260, -0.0110), Vector2(0.0290, -0.0110), Vector2(0.0296, -0.0085), Vector2(0.0250, -0.0025), Vector2(0.0250, 0.0025), Vector2(0.0296, 0.0085), Vector2(0.0290, 0.0110), Vector2(0.0260, 0.0110), Vector2(0.0240, 0.0070), Vector2(0.0150, 0.0070), Vector2(0.0130, 0.0110), Vector2(0.0070, 0.0110)], 40)
		YardParts.black(k)
		for i in 6:
			var a := TAU * i / 6.0
			for x: float in SIDES:
				ToolParts.turned(k, c + Vector3(x * 0.0070, cos(a) * 0.0195, sin(a) * 0.0195), Vector3(x, 0, 0), [Vector2(0.0030, 0), Vector2(0, 0.0003)], 12)
		YardParts.black(k)
	# Bügel aus Rohr, Quergriff mit Gummi und Endkappen
	for x: float in SIDES:
		YardParts.iron(k)
		pipe(k, GearParts.bend([Vector3(x * 0.0120, -0.0300, 0), Vector3(x * 0.0260, -0.0560, 0), Vector3(x * 0.0800, -0.1300, 0), Vector3(x * 0.1060, -0.1640, 0), Vector3(x * 0.1200, -0.1840, 0)], 5), 0.0072, 14)
		ToolParts.turned(k, Vector3(x * 0.1175, -0.1850, 0), Vector3.RIGHT, [Vector2(0.0125, -0.0110), Vector2(0.0165, -0.0100), Vector2(0.0165, 0.0100), Vector2(0.0125, 0.0110)], 24)
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.7)
		var pr := []
		for i in 7:
			pr.append_array([Vector2(0.0160, 0.0140 + i * 0.0128), Vector2(0.0160, 0.0220 + i * 0.0128), Vector2(0.0146, 0.0234 + i * 0.0128), Vector2(0.0146, 0.0252 + i * 0.0128)])
		ToolParts.turned(k, Vector3(0, -0.1850, 0), Vector3(x, 0, 0), pr, 24)
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.7)
		var tip := []
		for i in 3:
			tip.append_array([Vector2(0.0160, 0.1290 + i * 0.0128), Vector2(0.0160, 0.1370 + i * 0.0128), Vector2(0.0146, 0.1384 + i * 0.0128), Vector2(0.0146, 0.1402 + i * 0.0128)])
		tip.append_array([Vector2(0.0165, 0.1690), Vector2(0.0165, 0.1725), Vector2(0.0140, 0.1750), Vector2(0, 0.1750)])
		ToolParts.turned(k, Vector3(0, -0.1850, 0), Vector3(x, 0, 0), tip, 24)
	steel(k)
	ToolParts.turned(k, Vector3(0, -0.1850, 0), Vector3.RIGHT, [Vector2(0.0130, -0.1700), Vector2(0.0130, 0.1700)], 24)
	YardParts.iron(k)                                 # Steg zwischen den Wangen, Bremsklotz
	box(k, -0.0160, 0.0160, -0.0400, -0.0260, -0.0240, 0.0240, 0.0020)
	k.tone = Craft.tone(Craft.RUBBER, 19)
	box(k, -0.0105, 0.0105, -0.0265, -0.0120, -0.0130, 0.0130, 0.0025)


# --- Stahlwagen ---

const CART_HANDLE := 1.28

## Links liegen die Träger, rechts stehen die Platten am Bügel. Räder kommen aus wheel(), alle bei x ±0,40 und z ±0,72
static func cart(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.LACQUER, 17)
	for x: float in SIDES:                            # Längsträger als U-Profil, Querträger, Eckbleche
		box(k, x * 0.480 - 0.004, x * 0.480 + 0.004, 0.258, 0.342, -1.0, 1.0, 0.002)
		box(k, minf(x * 0.430, x * 0.484), maxf(x * 0.430, x * 0.484), 0.334, 0.342, -1.0, 1.0, 0.002)
		box(k, minf(x * 0.430, x * 0.484), maxf(x * 0.430, x * 0.484), 0.258, 0.266, -1.0, 1.0, 0.002)
	for z: float in [-0.97, -0.32, 0.32, 0.97]:
		box(k, -0.476, 0.476, 0.266, 0.334, z - 0.030, z + 0.030, 0.004)
	for x: float in SIDES:
		for z: float in SIDES:
			YardParts.gusset(k, Vector3(x * 0.476, 0.300, z * 0.94), Vector3(-x * 0.10, 0, 0), Vector3(0, 0, -z * 0.10), 0.004)
	# Deck: Riffelblech, versenkte Schrauben, Holzleisten für die Träger
	YardParts.dark(k)
	box(k, -0.470, 0.470, 0.342, 0.358, -1.0, 1.0, 0.003)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.45)
	for i in 11:
		for j in 24:
			if (i + j) % 2 == 0 or i > 5:
				k.box(Vector3(-0.420 + i * 0.084, 0.3585, -0.948 + j * 0.0824), Vector3(0.040, 0.0050, 0.0100), Basis(Vector3.UP, PI * 0.25 if (i + j) % 2 else -PI * 0.25), 0.002)
	for x: float in [-0.452, 0.452]:
		for i in 7:
			screw(k, Vector3(x, 0.3582, -0.90 + i * 0.30), Vector3.UP, 0.0075)
	# Bügel in der Mitte mit Gummiauflage, links Rungen in Steckhülsen
	k.tone = Craft.tone(Craft.LACQUER, 17)
	pipe(k, GearParts.bend([Vector3(-0.06, 0.36, -0.60), Vector3(-0.06, 0.80, -0.60), Vector3(-0.06, 1.18, -0.60), Vector3(-0.06, 1.238, -0.585), Vector3(-0.06, 1.25, -0.53), Vector3(-0.06, 1.25, 0.53), Vector3(-0.06, 1.238, 0.585), Vector3(-0.06, 1.18, 0.60), Vector3(-0.06, 0.80, 0.60), Vector3(-0.06, 0.36, 0.60)], 4), 0.022, 18)
	pipe(k, [Vector3(-0.06, 0.80, -0.60), Vector3(-0.06, 0.80, 0.60)], 0.015, 14)
	for s: float in SIDES:
		pipe(k, [Vector3(-0.06, 0.37, s * 0.05), Vector3(-0.06, 0.80, s * 0.56)], 0.012, 12)
		pipe(k, [Vector3(-0.48, 0.30, s * 0.60), Vector3(-0.48, 0.890, s * 0.60)], 0.020, 18)
	for s: float in SIDES:
		for x: float in [-0.06, -0.48]:
			YardParts.iron(k)
			k.lathe(Vector3(x, 0.300, s * 0.60), [Vector2(0.0, 0), Vector2(0.030, 0), Vector2(0.030, 0.140), Vector2(0.0225, 0.144)], 24)
			YardParts.bolt(k, Vector3(x, 0.410, s * 0.630), Vector3(0, 0, s), 0.0085)
			if x > -0.3:
				YardParts.iron(k)
				box(k, x - 0.050, x + 0.050, 0.357, 0.366, s * 0.60 - 0.050, s * 0.60 + 0.050, 0.002)
				for q: Vector2 in [Vector2(-0.036, -0.036), Vector2(0.036, -0.036), Vector2(-0.036, 0.036), Vector2(0.036, 0.036)]:
					YardParts.bolt(k, Vector3(x + q.x, 0.366, s * 0.60 + q.y), Vector3.UP, 0.0060)
		plastic(k, 7)                                 # Kappe auf der Runge
		k.lathe(Vector3(-0.48, 0.878, s * 0.60), [Vector2(0.020, 0), Vector2(0.0245, 0.002), Vector2(0.0245, 0.018), Vector2(0.018, 0.024), Vector2(0, 0.025)], 24)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		pipe(k, [Vector3(-0.06, 0.46, s * 0.60), Vector3(-0.06, 0.74, s * 0.60)], 0.0255, 18)
	pipe(k, [Vector3(-0.06, 1.25, -0.44), Vector3(-0.06, 1.25, 0.44)], 0.0255, 18)
	# Anschlag für die Platten: Rinne mit Gummi
	YardParts.iron(k)
	box(k, 0.395, 0.405, 0.357, 0.425, -0.80, 0.80, 0.002)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	for i in 8:
		box(k, 0.385, 0.396, 0.362, 0.418, -0.76 + i * 0.20, -0.64 + i * 0.20, 0.003)
	# Schiebegriff
	k.tone = Craft.tone(Craft.LACQUER, 17)
	for x: float in SIDES:
		pipe(k, GearParts.bend([Vector3(x * 0.40, 0.31, 0.945), Vector3(x * 0.40, 0.56, 0.985), Vector3(x * 0.40, 0.80, 1.04), Vector3(x * 0.40, 0.905, 1.12), Vector3(x * 0.40, 0.94, 1.21), Vector3(x * 0.40, 0.94, CART_HANDLE)], 5), 0.0200, 18)
		YardParts.gusset(k, Vector3(x * 0.40, 0.342, 0.965), Vector3(0, 0.12, 0.018), Vector3(0, 0, -0.09), 0.004)
		YardParts.iron(k)
		box(k, x * 0.40 - 0.040, x * 0.40 + 0.040, 0.266, 0.336, 1.000, 1.008, 0.002)
		for q: float in SIDES:
			YardParts.bolt(k, Vector3(x * 0.40 + q * 0.027, 0.301, 1.008), Vector3.BACK, 0.0075)
		k.tone = Craft.tone(Craft.LACQUER, 17)
	pipe(k, [Vector3(-0.40, 0.62, 0.996), Vector3(0.40, 0.62, 0.996)], 0.0130, 14)
	pipe(k, [Vector3(-0.452, 0.94, CART_HANDLE), Vector3(0.452, 0.94, CART_HANDLE)], 0.0195, 18)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.7)
	for x: float in SIDES:
		var pr := []
		for i in 14:
			pr.append_array([Vector2(0.0252, 0.065 + i * 0.022), Vector2(0.0252, 0.080 + i * 0.022), Vector2(0.0236, 0.082 + i * 0.022), Vector2(0.0236, 0.085 + i * 0.022)])
		ToolParts.turned(k, Vector3(0, 0.94, CART_HANDLE), Vector3(x, 0, 0), pr, 20)
		plastic(k, 7)
		ToolParts.turned(k, Vector3(x * 0.446, 0.94, CART_HANDLE), Vector3(x, 0, 0), [Vector2(0.0195, 0), Vector2(0.0265, 0.002), Vector2(0.0265, 0.012), Vector2(0.020, 0.017), Vector2(0, 0.018)], 20)
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.7)
	YardParts.iron(k)                                 # Bremshebel
	pipe(k, GearParts.bend([Vector3(-0.32, 0.905, 1.235), Vector3(-0.31, 0.900, 1.262), Vector3(-0.20, 0.900, 1.272), Vector3(-0.14, 0.902, 1.262)], 4), 0.0055, 10)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	pipe(k, GearParts.bend([Vector3(-0.32, 0.905, 1.235), Vector3(-0.36, 0.880, 1.140), Vector3(-0.376, 0.780, 1.055), Vector3(-0.376, 0.560, 1.000), Vector3(-0.376, 0.340, 0.960)], 5), 0.0045, 8)
	# Radgabeln unter dem Rahmen, an derselben Stelle wie die Räder
	for x: float in SIDES:
		for z: float in SIDES:
			var c := Vector3(x * 0.40, 0.13, z * 0.72)
			YardParts.iron(k)
			box(k, c.x - 0.062, c.x + 0.062, 0.250, 0.259, c.z - 0.075, c.z + 0.075, 0.002)
			for q: float in SIDES:
				ToolParts.plate(k, PackedVector2Array([Vector2(-0.060, 0.252), Vector2(0.060, 0.252), Vector2(0.030, 0.118), Vector2(0.018, 0.106), Vector2(-0.018, 0.106), Vector2(-0.030, 0.118)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(c.x + q * 0.048, 0, c.z)), 0.0035, 0.001)
				YardParts.bolt(k, c + Vector3(q * 0.0515, 0, 0), Vector3(q, 0, 0), 0.0100)
				YardParts.iron(k)
				for r: float in SIDES:
					YardParts.bolt(k, Vector3(c.x + q * 0.040, 0.250, c.z + r * 0.062), Vector3.DOWN, 0.0058)
					YardParts.iron(k)


## Rad, Achse entlang y: Profilreifen, lackierte Felge mit Löchern, Nabe
static func cart_wheel(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.RUBBER, 7)
	k.lathe(Vector3.ZERO, [Vector2(0.088, -0.030), Vector2(0.112, -0.034), Vector2(0.124, -0.029), Vector2(0.1285, -0.018), Vector2(0.1285, 0.018), Vector2(0.124, 0.029), Vector2(0.112, 0.034), Vector2(0.088, 0.030)], 48)
	for i in 24:
		var a := TAU * i / 24.0
		for s: float in SIDES:
			k.box(Vector3(cos(a + s * 0.065) * 0.1280, s * 0.0130, sin(a + s * 0.065) * 0.1280), Vector3(0.0045, 0.0190, 0.0130), Basis(Vector3.UP, -a - s * 0.065) * Basis(Vector3.RIGHT, 0.35 * s), 0.0012)
	for s: float in SIDES:
		k.tone = Craft.tone(Craft.LACQUER, 9)
		ToolParts.turned(k, Vector3.ZERO, Vector3(0, s, 0), [Vector2(0.090, 0.031), Vector2(0.086, 0.032), Vector2(0.080, 0.022), Vector2(0.046, 0.014), Vector2(0.036, 0.026), Vector2(0.022, 0.028)], 44)
		YardParts.black(k)
		for i in 8:
			var a := TAU * i / 8.0
			ToolParts.turned(k, Vector3(cos(a) * 0.063, s * 0.0186, sin(a) * 0.063), Vector3(-cos(a) * 0.235, s, -sin(a) * 0.235).normalized(), [Vector2(0.0105, 0), Vector2(0, 0.0004)], 18)
		YardParts.iron(k)
		ToolParts.turned(k, Vector3.ZERO, Vector3(0, s, 0), [Vector2(0.026, 0.026), Vector2(0.026, 0.036), Vector2(0.020, 0.040), Vector2(0, 0.040)], 28)
		for i in 5:
			var a := TAU * i / 5.0
			YardParts.bolt(k, Vector3(cos(a) * 0.034, s * 0.0255, sin(a) * 0.034), Vector3(0, s, 0), 0.0042)
