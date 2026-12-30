class_name GearParts
extends RefCounted
## Geräte der Baustelle aus Geometrie: Kaffeetisch, Kiste, Seilpfosten, Spendenbox, Drohne, Strahler, Mast und Aufzug.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Die leuchtenden Felder der Strahler kommen weiter aus Blender.

const SIDES := [-1.0, 1.0]


static func add(k: MeshKit, name: String) -> void:
	match name:
		"Kaffeetisch": coffee(k)
		"Materialkiste": crate(k)
		"Seilpfosten": post(k)
		"Spendenbox": donations(k)
		"Drohne": drone(k)
		"Drohnenrotor": rotor(k)
		"Drohnenladung": load_box(k)
		"Baustrahler": lamp(k)
		"Flutlichtmast": mast(k)
		"Aufzug_Rahmen": lift_frame(k)
		"Aufzug_Plattform": lift_deck(k)


# --- Helfer ---

static func plastic(k: MeshKit, color: int) -> void: k.tone = Craft.tone(Craft.SHELL, color)
static func glow(k: MeshKit, color: int) -> void: k.tone = Craft.tone(Craft.GLOW, color)


static func box(k: MeshKit, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.003) -> void:
	YardParts.box(k, x0, x1, y0, y1, z0, z1, bevel)


static func pipe(k: MeshKit, p: Array, r: float, sides := 12) -> void:
	k.tube(PackedVector3Array(p), r, sides)


## Weicher Bogen durch die Punkte, für Kabel, Bügel und Tülle
static func bend(p: Array, steps := 6) -> Array:
	var out := []
	for i in p.size() - 1:
		var a: Vector3 = p[maxi(i - 1, 0)]
		var b: Vector3 = p[i]
		var c: Vector3 = p[i + 1]
		var d: Vector3 = p[mini(i + 2, p.size() - 1)]
		for j in steps:
			out.append(b.cubic_interpolate(c, a, d, float(j) / steps))
	out.append(p[-1])
	return out


## Drehknopf mit Griffmulden
static func knob(k: MeshKit, at: Vector3, out: Vector3, r: float, high: float) -> void:
	plastic(k, 7)
	ToolParts.turned(k, at, out, [Vector2(r * 0.55, 0), Vector2(r * 0.55, high * 0.35), Vector2(r * 0.86, high * 0.42), Vector2(r * 0.86, high * 0.92), Vector2(r * 0.74, high), Vector2(0, high)], 20)
	var x := ToolParts.facing(at, out)
	for i in 6:
		var a := TAU * i / 6.0
		ToolParts.turned(k, x * Vector3(cos(a) * r * 0.80, high * 0.38, sin(a) * r * 0.80), out, [Vector2(0, 0), Vector2(r * 0.26, 0), Vector2(r * 0.26, high * 0.50), Vector2(r * 0.18, high * 0.58), Vector2(0, high * 0.58)], 10)


## Rechteckiger Rahmen in der Ebene quer zu z, w und h halbe Außenmaße
static func frame(k: MeshKit, at: Vector3, w: float, h: float, wide: float, z0: float, z1: float, bevel := 0.003) -> void:
	box(k, at.x - w, at.x + w, at.y + h - wide, at.y + h, at.z + z0, at.z + z1, bevel)
	box(k, at.x - w, at.x + w, at.y - h, at.y - h + wide, at.z + z0, at.z + z1, bevel)
	for s: float in SIDES:
		var x := at.x + s * (w - wide * 0.5)
		box(k, x - wide * 0.5, x + wide * 0.5, at.y - h + wide * 0.6, at.y + h - wide * 0.6, at.z + z0, at.z + z1, bevel)


# --- Kaffeetisch ---

static func coffee(k: MeshKit) -> void:
	for i in 3:                                       # Platte aus drei Bohlen mit Hirnleisten
		k.tone = Craft.tone(Craft.WOOD, 21, 0.3)
		k.box(Vector3(0, 0.7365, -0.150 + i * 0.150), Vector3(0.686, 0.027, 0.1478), Basis(), 0.003, Vector2(i * 0.37, i * 0.61))
	for s: float in SIDES:
		k.tone = Craft.tone(Craft.WOOD, 8, 0.3)
		k.box(Vector3(s * 0.360, 0.7360, 0), Vector3(0.032, 0.029, 0.452), Basis(), 0.005, Vector2(s, 0.2))
		for z: float in [-0.19, -0.11, -0.04, 0.04, 0.11, 0.19]:
			ToolParts.screw(k, Vector3(s * 0.360, 0.7505, z), Vector3.UP, 0.0042, Craft.BRASS, 25)
	YardParts.dark(k)                                 # Zarge
	for s: float in SIDES:
		box(k, -0.312, 0.312, 0.688, 0.723, s * 0.172 - 0.010, s * 0.172 + 0.010, 0.003)
		box(k, s * 0.312 - 0.010, s * 0.312 + 0.010, 0.688, 0.723, -0.172, 0.172, 0.003)
	for x: float in SIDES:
		for z: float in SIDES:
			var top := Vector3(x * 0.292, 0.706, z * 0.152)
			var low := Vector3(x * 0.334, 0.018, z * 0.184)
			YardParts.dark(k)
			pipe(k, [top, low], 0.0125, 16)
			k.box(Vector3(x * 0.290, 0.7195, z * 0.150), Vector3(0.070, 0.007, 0.064), Basis(), 0.002)
			gusset_leg(k, x, z)
			for q: Vector2 in [Vector2(-0.024, -0.022), Vector2(0.024, -0.022), Vector2(-0.024, 0.022)]:
				YardParts.bolt(k, Vector3(x * (0.290 + q.x), 0.716, z * (0.150 + q.y)), Vector3.DOWN, 0.0045)
			YardParts.rubber(k)
			k.lathe(low + Vector3(0, -0.018, 0), [Vector2(0, 0), Vector2(0.021, 0), Vector2(0.024, 0.004), Vector2(0.024, 0.012), Vector2(0.0175, 0.018), Vector2(0.0165, 0.040), Vector2(0.0125, 0.042)], 24)
	# Ablage: Rohrrahmen an Schellen, Leisten, vorn und hinten ein Haltedraht
	YardParts.dark(k)
	for s: float in SIDES:
		pipe(k, [Vector3(-0.320, 0.236, s * 0.162), Vector3(0.320, 0.236, s * 0.162)], 0.0075, 12)
		pipe(k, [Vector3(s * 0.318, 0.236, -0.174), Vector3(s * 0.318, 0.236, 0.174)], 0.0075, 12)
		for z: float in SIDES:
			k.lathe(Vector3(s * 0.3206, 0.222, z * 0.1738), [Vector2(0.0125, 0), Vector2(0.0170, 0.002), Vector2(0.0170, 0.026), Vector2(0.0125, 0.028)], 18)
			YardParts.bolt(k, Vector3(s * 0.337, 0.236, z * 0.1738), Vector3(s, 0, 0), 0.0042)
			YardParts.dark(k)
	for i in 5:
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(0, 0.2487, -0.124 + i * 0.062), Vector3(0.645, 0.012, 0.054), Basis(), 0.002, Vector2(0.4 + i * 0.29, i * 0.53))
		for s: float in SIDES:
			ToolParts.screw(k, Vector3(s * 0.310, 0.2548, -0.124 + i * 0.062), Vector3.UP, 0.0036)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
	for s: float in SIDES:
		pipe(k, bend([Vector3(-0.300, 0.240, s * 0.166), Vector3(-0.296, 0.284, s * 0.166), Vector3(-0.27, 0.290, s * 0.166), Vector3(0.27, 0.290, s * 0.166), Vector3(0.296, 0.284, s * 0.166), Vector3(0.300, 0.240, s * 0.166)], 4), 0.0028, 8)
	BenchParts.crate(k, Vector3(-0.150, 0.2547, 0.004), Vector3(0.238, 0.146, 0.190), 5)
	_bag(k, Vector3(0.105, 0.2547, 0.020))
	_cup_stack(k, Vector3(0.232, 0.2547, -0.030))
	_pot(k, Vector3(-0.215, 0.750, 0.079))
	# Tablett mit Rand und Griffen
	plastic(k, 7)
	box(k, -0.080, 0.310, 0.750, 0.7555, -0.155, 0.135, 0.002)
	var ring := PackedVector3Array()
	for q: Array in [[0.290, 0.115, 0.0], [-0.060, 0.115, 0.25], [-0.060, -0.135, 0.5], [0.290, -0.135, 0.75]]:
		for i in 6:
			var a: float = TAU * (float(q[2]) + i / 20.0)
			ring.append(Vector3(float(q[0]) + cos(a) * 0.022, 0.7600, float(q[1]) + sin(a) * 0.022))
	k.tube(ring, 0.0052, 10, true)
	for s: float in SIDES:
		var x := 0.115 + s * 0.196
		pipe(k, bend([Vector3(x, 0.760, -0.065), Vector3(x + s * 0.010, 0.774, -0.045), Vector3(x + s * 0.012, 0.778, -0.010), Vector3(x + s * 0.010, 0.774, 0.025), Vector3(x, 0.760, 0.045)], 5), 0.0048, 10)
	for q: Array in [[0.0, -0.085, 5, 0.6], [0.114, -0.075, 4, -0.7], [0.234, -0.090, 6, -0.3], [0.020, 0.054, 5, 2.6], [0.159, 0.069, 4, 0.0]]:
		_mug(k, Vector3(q[0], 0.7555, q[1]), q[2], q[3])
	_sugar(k, Vector3(-0.240, 0.750, -0.112))


## Knotenblech zwischen Bein und Zarge
static func gusset_leg(k: MeshKit, x: float, z: float) -> void:
	YardParts.gusset(k, Vector3(x * 0.297, 0.690, z * 0.172), Vector3(-x * 0.070, 0, 0), Vector3(0, -0.055, 0), 0.0025)


## Kanne: gebürsteter Stahl mit Sicken, Deckel mit Knauf, Schwanenhals, Bakelitgriff, Thermometer
static func _pot(k: MeshKit, at: Vector3) -> void:
	plastic(k, 7)
	k.lathe(at, [Vector2(0, 0), Vector2(0.066, 0), Vector2(0.069, 0.003), Vector2(0.069, 0.014), Vector2(0.063, 0.017)], 48)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.9)
	var pr := [Vector2(0.062, 0.016), Vector2(0.0665, 0.021), Vector2(0.0668, 0.036)]
	pr.append_array([Vector2(0.0648, 0.0375), Vector2(0.0648, 0.0415), Vector2(0.0668, 0.043), Vector2(0.0660, 0.090), Vector2(0.0628, 0.132), Vector2(0.0582, 0.160)])
	pr.append_array([Vector2(0.0560, 0.1615), Vector2(0.0555, 0.1650), Vector2(0.0572, 0.1670), Vector2(0.0525, 0.186), Vector2(0.0470, 0.200), Vector2(0.0468, 0.2085), Vector2(0.0500, 0.2105), Vector2(0.0500, 0.2135), Vector2(0.044, 0.2145)])
	k.lathe(at, pr, 56)
	k.tone = Craft.tone(Craft.LACQUER, 5)              # farbiger Ring in der Sicke
	k.lathe(at, [Vector2(0.0640, 0.0375), Vector2(0.0660, 0.0378), Vector2(0.0660, 0.0412), Vector2(0.0640, 0.0415)], 56)
	plastic(k, 7)                                     # Deckel, Knauf
	k.lathe(at, [Vector2(0.0485, 0.2135), Vector2(0.0490, 0.2180), Vector2(0.0450, 0.2235), Vector2(0.0300, 0.2300), Vector2(0.0110, 0.2325), Vector2(0.0085, 0.2370), Vector2(0.0135, 0.2440), Vector2(0.0145, 0.2500), Vector2(0.0110, 0.2540), Vector2(0, 0.2550)], 40)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.9)
	k.lathe(at, [Vector2(0.0142, 0.2440), Vector2(0.0150, 0.2450), Vector2(0.0150, 0.2470), Vector2(0.0144, 0.2480)], 30)
	# Tülle nach +x
	var p := bend([at + Vector3(0.055, 0.100, 0), at + Vector3(0.080, 0.118, 0), at + Vector3(0.084, 0.150, 0), at + Vector3(0.088, 0.186, 0), at + Vector3(0.108, 0.206, 0)], 6)
	var rows := []
	for i in p.size():
		var t := float(i) / (p.size() - 1)
		var dir: Vector3 = ((p[mini(i + 1, p.size() - 1)] as Vector3) - (p[maxi(i - 1, 0)] as Vector3)).normalized()
		var r := lerpf(0.0165, 0.0072, pow(t, 0.6))
		if i == 0:
			rows.append([p[i], Vector3.ZERO, Vector3.ZERO])
		rows.append([p[i], Vector3.BACK * r, dir.cross(Vector3.BACK) * r])
	rows.append([(p[-1] as Vector3) + Vector3(0.0015, 0.0010, 0), Vector3.BACK * 0.0088, Vector3(-0.0045, 0.0076, 0)])
	rows.append([p[-1], Vector3.BACK * 0.0055, Vector3(-0.0030, 0.0047, 0)])
	rows.append([(p[-1] as Vector3) - Vector3(0.006, 0.006, 0), Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, rows, 2.0, 20)
	k.lathe(at + Vector3(0.0600, 0.088, 0), [Vector2(0.004, 0), Vector2(0.0135, 0.006), Vector2(0.0135, 0.014), Vector2(0.004, 0.022)], 16)
	# Griff nach -x auf zwei Haltern
	for y: float in [0.058, 0.178]:
		box(k, at.x - (0.092 if y < 0.1 else 0.080), at.x - (0.058 if y < 0.1 else 0.048), at.y + y - 0.006, at.y + y + 0.006, at.z - 0.009, at.z + 0.009, 0.003)
	k.tone = Craft.tone(Craft.SHELL, 7, 0.4)
	var g := bend([at + Vector3(-0.074, 0.180, 0), at + Vector3(-0.100, 0.176, 0), at + Vector3(-0.114, 0.150, 0), at + Vector3(-0.112, 0.105, 0), at + Vector3(-0.100, 0.066, 0), at + Vector3(-0.086, 0.052, 0)], 5)
	rows = []
	for i in g.size():
		var t := float(i) / (g.size() - 1)
		var dir: Vector3 = ((g[mini(i + 1, g.size() - 1)] as Vector3) - (g[maxi(i - 1, 0)] as Vector3)).normalized()
		var f := 1.0 + 0.35 * sin(t * PI) + 0.06 * sin(t * TAU * 4.0)
		if i == 0:
			rows.append([g[i], Vector3.ZERO, Vector3.ZERO])
		rows.append([g[i], Vector3.BACK * 0.0088 * f, dir.cross(Vector3.BACK) * 0.0062 * f])
	rows.append([g[-1], Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, rows, 3.0, 16)
	# Thermometer nach -z
	var d := at + Vector3(0, 0.100, -0.0640)
	k.tone = Craft.tone(Craft.BRASS, 3)
	ToolParts.turned(k, d, Vector3.FORWARD, [Vector2(0.0150, 0), Vector2(0.0150, 0.0050), Vector2(0.0130, 0.0062), Vector2(0.0125, 0.0040)], 28)
	k.tone = Craft.tone(Craft.BONE, 9)
	ToolParts.turned(k, d, Vector3.FORWARD, [Vector2(0.0128, 0.0040), Vector2(0, 0.0040)], 28)
	YardParts.black(k)
	for i in 9:
		var a := lerpf(-2.3, 2.3, i / 8.0)
		k.box(d + Vector3(sin(a) * 0.0102, cos(a) * 0.0102, -0.0042), Vector3(0.0008, 0.0026, 0.0006), Basis(Vector3.BACK, -a), 0.0001)
	k.tone = Craft.tone(Craft.LACQUER, 19)
	k.box(d + Vector3(0.0028, 0.0028, -0.0046), Vector3(0.0009, 0.0105, 0.0006), Basis(Vector3.BACK, -PI * 0.25), 0.0001)


## Emaillebecher, innen hohl, mit Kaffee
static func _mug(k: MeshKit, at: Vector3, color: int, turn: float) -> void:
	plastic(k, 9)
	k.lathe(at, [Vector2(0, 0.002), Vector2(0.0250, 0.002), Vector2(0.0255, 0.0), Vector2(0.0280, 0.0), Vector2(0.0290, 0.004), Vector2(0.0345, 0.010), Vector2(0.0362, 0.018), Vector2(0.0366, 0.034)], 40)
	k.lathe(at, [Vector2(0.0368, 0.052), Vector2(0.0374, 0.074), Vector2(0.0378, 0.0772), Vector2(0.0366, 0.0790), Vector2(0.0350, 0.0772), Vector2(0.0344, 0.070), Vector2(0.0340, 0.060)], 40)
	k.tone = Craft.tone(Craft.LACQUER, color)
	k.lathe(at, [Vector2(0.0364, 0.0330), Vector2(0.0374, 0.0340), Vector2(0.0376, 0.0520), Vector2(0.0366, 0.0530)], 40)
	k.tone = Craft.tone(Craft.LACQUER, 20, 1.0)        # Kaffee mit hellem Rand
	k.lathe(at, [Vector2(0.0342, 0.0612), Vector2(0.0330, 0.0608), Vector2(0, 0.0606)], 32)
	k.tone = Craft.tone(Craft.SHELL, 8)
	k.lathe(at, [Vector2(0.0343, 0.0618), Vector2(0.0331, 0.0612), Vector2(0.0322, 0.0609)], 32)
	plastic(k, 9)
	var o := Vector3(cos(turn), 0, -sin(turn))
	var p := bend([at + o * 0.0345 + Vector3(0, 0.066, 0), at + o * 0.049 + Vector3(0, 0.067, 0), at + o * 0.0595 + Vector3(0, 0.055, 0), at + o * 0.0585 + Vector3(0, 0.036, 0), at + o * 0.048 + Vector3(0, 0.024, 0), at + o * 0.0345 + Vector3(0, 0.020, 0)], 4)
	k.tube(PackedVector3Array(p), 0.0042, 10, false, 1.35)


static func _sugar(k: MeshKit, at: Vector3) -> void:
	plastic(k, 9)
	k.lathe(at, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.028, 0.003), Vector2(0.0345, 0.014), Vector2(0.0362, 0.028), Vector2(0.0345, 0.042), Vector2(0.0305, 0.050), Vector2(0.0318, 0.053), Vector2(0.0300, 0.055)], 40)
	k.lathe(at, [Vector2(0.0335, 0.0548), Vector2(0.0335, 0.0572), Vector2(0.0260, 0.0630), Vector2(0.0080, 0.0665), Vector2(0.0050, 0.0690), Vector2(0.0075, 0.0730), Vector2(0.0070, 0.0765), Vector2(0, 0.0780)], 36)
	k.tone = Craft.tone(Craft.LACQUER, 4)
	k.lathe(at, [Vector2(0.0352, 0.0255), Vector2(0.0367, 0.0262), Vector2(0.0367, 0.0298), Vector2(0.0352, 0.0305)], 40)
	k.tone = Craft.tone(Craft.STEEL, 1, 1.0)            # Löffel daneben
	var s := at + Vector3(0.062, 0.0028, -0.020)
	ToolParts.loft(k, [[s + Vector3(0, 0, -0.018), Vector3.ZERO, Vector3.ZERO], [s + Vector3(0, 0.001, -0.015), Vector3(0.006, 0, 0), Vector3(0, 0.001, 0)], [s + Vector3(0, 0, -0.004), Vector3(0.0105, 0, 0), Vector3(0, 0.0016, 0)], [s + Vector3(0, 0.001, 0.010), Vector3(0.005, 0, 0), Vector3(0, 0.0014, 0)], [s + Vector3(0, 0.0035, 0.018), Vector3(0.0022, 0, 0), Vector3(0, 0.0012, 0)], [s + Vector3(0, 0.0015, 0.066), Vector3(0.0030, 0, 0), Vector3(0, 0.0010, 0)], [s + Vector3(0, 0, 0.090), Vector3(0.0050, 0, 0), Vector3(0, 0.0010, 0)], [s + Vector3(0, 0, 0.096), Vector3.ZERO, Vector3.ZERO]], 2.0, 16)


## Kaffeetüte mit umgeschlagenem Rand und Klammer
static func _bag(k: MeshKit, at: Vector3) -> void:
	k.tone = Craft.tone(Craft.BONE, 27)
	var row := func(y: float, x: float, z: float, dx := 0.0) -> Array: return [at + Vector3(dx, y, 0), Vector3(x, 0, 0), Vector3(0, 0, z)]
	ToolParts.loft(k, [row.call(0.0, 0.0, 0.0), row.call(0.0, 0.040, 0.028), row.call(0.004, 0.043, 0.031), row.call(0.050, 0.045, 0.034), row.call(0.095, 0.043, 0.030, 0.001), row.call(0.128, 0.044, 0.016, 0.002), row.call(0.150, 0.045, 0.006, 0.002), row.call(0.178, 0.045, 0.004, 0.002), row.call(0.180, 0.0, 0.0, 0.002)], 5.0, 28)
	plastic(k, 5)
	k.box(at + Vector3(0.002, 0.163, 0), Vector3(0.100, 0.011, 0.014), Basis(), 0.003)
	k.tone = Craft.tone(Craft.BONE, 9)
	k.box(at + Vector3(0, 0.062, -0.0335), Vector3(0.052, 0.046, 0.0016), Basis(), 0.0005)
	k.tone = Craft.tone(Craft.LACQUER, 20)
	var bean := at + Vector3(0, 0.064, -0.0343)        # Kaffeebohne als Zeichen
	var t := Basis(Vector3.BACK, -0.6)
	ToolParts.loft(k, [[bean + Vector3(0, 0, 0.001), Vector3.ZERO, Vector3.ZERO], [bean + Vector3(0, 0, 0.001), t.x * 0.0095, t.y * 0.0135], [bean + Vector3(0, 0, -0.0012), t.x * 0.0080, t.y * 0.0120], [bean + Vector3(0, 0, -0.0016), Vector3.ZERO, Vector3.ZERO]], 2.0, 24)
	k.tone = Craft.tone(Craft.BONE, 27)
	for i in 5:
		var v := (i - 2) * 0.0048
		k.box(bean + t * Vector3(sin(i * 1.5) * 0.0010, v, -0.0017), Vector3(0.0016, 0.0056, 0.0008), t, 0.0002)


static func _cup_stack(k: MeshKit, at: Vector3) -> void:
	for i in 7:
		k.tone = Craft.tone(Craft.BONE, 9)
		var y := i * 0.0115
		k.lathe(at + Vector3(0, y, 0), [Vector2(0, 0.004), Vector2(0.0250, 0.004), Vector2(0.0252, 0.0), Vector2(0.0262, 0.0), Vector2(0.0335, 0.078), Vector2(0.0350, 0.0795), Vector2(0.0350, 0.0815), Vector2(0.0330, 0.0820), Vector2(0.0290, 0.050)] if i in [0, 6] else [Vector2(0.0325, 0.070), Vector2(0.0335, 0.078), Vector2(0.0350, 0.0795), Vector2(0.0350, 0.0815), Vector2(0.0330, 0.0820)], 28)


# --- Materialkiste ---

static func crate(k: MeshKit) -> void:
	for i in 5:                                       # Boden
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(0, 0.054, -0.166 + i * 0.083), Vector3(0.690, 0.022, 0.078), Basis(), 0.003, Vector2(i * 0.31, i * 0.47))
	for i in 3:
		var y := 0.125 + i * 0.1145
		for s: float in SIDES:
			k.tone = Craft.tone(Craft.WOOD, 21)
			k.box(Vector3(0, y, s * 0.2140), Vector3(0.728, 0.102, 0.020), Basis(Vector3.BACK, 0.002 * s * (i - 1)), 0.004, Vector2(i * 0.43 + s, i * 0.29))
			k.tone = Craft.tone(Craft.WOOD, 21)
			k.box(Vector3(s * 0.3545, y, 0), Vector3(0.020, 0.102, 0.408), Basis(), 0.004, Vector2(i * 0.23 + s * 0.4, i * 0.67))
	for s: float in SIDES:                            # Leisten innen, außen vernagelt
		for x: float in [-0.150, 0.150]:
			k.tone = Craft.tone(Craft.WOOD, 8)
			k.box(Vector3(x, 0.245, s * 0.1960), Vector3(0.046, 0.360, 0.016), Basis(), 0.003, Vector2(x * 3.0, s))
			for i in 3:
				for j: float in SIDES:
					YardParts.iron(k)
					ToolParts.turned(k, Vector3(x + j * 0.011, 0.125 + i * 0.1145 + j * 0.026, s * 0.2240), Vector3(0, 0, s), [Vector2(0.0050, 0), Vector2(0.0042, 0.0011), Vector2(0, 0.0014)], 10)
	for x: float in SIDES:
		for z: float in SIDES:                        # Eckwinkel aus Stahl, je Brett zwei Schlossschrauben
			YardParts.orange(k)
			box(k, minf(x * 0.374, x * 0.310), maxf(x * 0.374, x * 0.310), 0.012, 0.446, minf(z * 0.224, z * 0.2305), maxf(z * 0.224, z * 0.2305), 0.002)
			box(k, minf(x * 0.3645, x * 0.3715), maxf(x * 0.3645, x * 0.3715), 0.012, 0.446, minf(z * 0.2305, z * 0.166), maxf(z * 0.2305, z * 0.166), 0.002)
			for i in 3:
				for j: float in SIDES:
					YardParts.bolt(k, Vector3(x * (0.340 + j * 0.010), 0.125 + i * 0.1145 + j * 0.026, z * 0.2305), Vector3(0, 0, z), 0.0056)
					YardParts.bolt(k, Vector3(x * 0.3715, 0.125 + i * 0.1145 + j * 0.026, z * (0.194 - j * 0.010)), Vector3(x, 0, 0), 0.0056)
			YardParts.iron(k)                          # Stapelecke
			box(k, minf(x * 0.386, x * 0.300), maxf(x * 0.386, x * 0.300), 0.430, 0.460, minf(z * 0.2405, z * 0.2320), maxf(z * 0.2405, z * 0.2320), 0.002)
			box(k, minf(x * 0.3785, x * 0.3860), maxf(x * 0.3785, x * 0.3860), 0.430, 0.460, minf(z * 0.2405, z * 0.156), maxf(z * 0.2405, z * 0.156), 0.002)
			box(k, minf(x * 0.386, x * 0.305), maxf(x * 0.386, x * 0.305), 0.004, 0.040, minf(z * 0.2375, z * 0.2305), maxf(z * 0.2375, z * 0.2305), 0.002)
	YardParts.dark(k)                                 # Rand oben: Winkelprofil
	for s: float in SIDES:
		box(k, -0.374, 0.374, 0.446, 0.453, s * 0.217 - 0.0165, s * 0.217 + 0.0165, 0.002)
		box(k, s * 0.358 - 0.0165, s * 0.358 + 0.0165, 0.446, 0.453, -0.202, 0.202, 0.002)
		box(k, -0.310, 0.310, 0.402, 0.449, s * 0.2285 - 0.0025, s * 0.2285 + 0.0025, 0.001)
		box(k, s * 0.3690 - 0.0025, s * 0.3690 + 0.0025, 0.402, 0.449, -0.166, 0.166, 0.001)
		for i in 5:
			ToolParts.screw(k, Vector3(-0.24 + i * 0.12, 0.426, s * 0.2310), Vector3(0, 0, s), 0.0042)
			YardParts.dark(k)
	for s: float in SIDES:                            # Kufen mit Stahlschuh
		k.tone = Craft.tone(Craft.WOOD, 8)
		k.box(Vector3(s * 0.230, 0.024, 0), Vector3(0.070, 0.036, 0.450), Basis(), 0.004, Vector2(s * 0.4, 0.1))
		YardParts.iron(k)
		box(k, s * 0.230 - 0.038, s * 0.230 + 0.038, 0.0, 0.006, -0.230, 0.230, 0.002)
		for z: float in SIDES:
			box(k, s * 0.230 - 0.038, s * 0.230 + 0.038, 0.0, 0.040, z * 0.229 - 0.003, z * 0.229 + 0.003, 0.0015)
	for s: float in SIDES:                            # Klappgriffe
		var x := s * 0.3645
		YardParts.iron(k)
		for z: float in SIDES:
			box(k, minf(x, x + s * 0.006), maxf(x, x + s * 0.006), 0.330, 0.390, z * 0.088 - 0.020, z * 0.088 + 0.020, 0.002)
			ToolParts.turned(k, Vector3(x + s * 0.012, 0.358, z * 0.088), Vector3.BACK, [Vector2(0, -0.018), Vector2(0.008, -0.018), Vector2(0.008, 0.018), Vector2(0, 0.018)], 14)
			for y: float in [0.337, 0.383]:
				ToolParts.screw(k, Vector3(x + s * 0.006, y, z * 0.088), Vector3(s, 0, 0), 0.0046)
			YardParts.iron(k)
		k.tone = Craft.tone(Craft.STEEL, 1)
		pipe(k, bend([Vector3(x + s * 0.013, 0.358, -0.088), Vector3(x + s * 0.018, 0.320, -0.087), Vector3(x + s * 0.019, 0.309, -0.070), Vector3(x + s * 0.019, 0.309, 0.070), Vector3(x + s * 0.018, 0.320, 0.087), Vector3(x + s * 0.013, 0.358, 0.088)], 4), 0.0055, 10)
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
		var pr := [Vector2(0.0055, -0.056)]
		for i in 9:                                   # Griffrillen
			pr.append_array([Vector2(0.0098, -0.0545 + i * 0.0122), Vector2(0.0098, -0.0465 + i * 0.0122), Vector2(0.0084, -0.0450 + i * 0.0122), Vector2(0.0084, -0.0435 + i * 0.0122)])
		pr.append(Vector2(0.0055, 0.056))
		ToolParts.turned(k, Vector3(x + s * 0.019, 0.309, 0), Vector3.BACK, pr, 16)
	for s: float in SIDES:                            # Schild mit Rahmen, vier Schrauben
		var was := k.xf
		k.xf = was * Transform3D(Basis(Vector3.UP, 0.0 if s < 0 else PI), Vector3.ZERO)
		plastic(k, 7)
		box(k, -0.100, 0.100, 0.196, 0.282, -0.2275, -0.2235, 0.002)
		k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
		frame(k, Vector3(0, 0.239, -0.2275), 0.100, 0.044, 0.006, -0.0035, 0.002, 0.001)
		YardParts.card(k, Vector3(-0.045, 0.239, -0.2280), 0.066, 0.040)
		for q: Vector2 in [Vector2(-0.092, 0.274), Vector2(0.092, 0.274), Vector2(-0.092, 0.204), Vector2(0.092, 0.204)]:
			ToolParts.screw(k, Vector3(q.x, q.y, -0.2310), Vector3.FORWARD, 0.0036)
		k.xf = was


# --- Seilpfosten ---

static func post(k: MeshKit) -> void:
	YardParts.dark(k)
	k.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.196, 0), Vector2(0.206, 0.006), Vector2(0.206, 0.020), Vector2(0.200, 0.026), Vector2(0.086, 0.030), Vector2(0.080, 0.034), Vector2(0.080, 0.050), Vector2(0.074, 0.056), Vector2(0.055, 0.058), Vector2(0.055, 0.180), Vector2(0.051, 0.186), Vector2(0.044, 0.186)], 64)
	for i in 8:
		var a := TAU * i / 8.0
		var o := Vector3(cos(a), 0, sin(a))
		if i % 2:                                     # Rippen im Wechsel mit Ankern
			YardParts.dark(k)
			ToolParts.plate(k, PackedVector2Array([Vector2(0.050, 0.030), Vector2(0.180, 0.026), Vector2(0.180, 0.042), Vector2(0.076, 0.165), Vector2(0.050, 0.176)]), Transform3D(Basis(o, Vector3.UP, o.cross(Vector3.UP)), Vector3.ZERO), 0.004, 0.0015)
		else:
			YardParts.bolt(k, o * 0.158 + Vector3(0, 0.027, 0), Vector3.UP, 0.0115)
			k.lathe(o * 0.158 + Vector3(0, 0.036, 0), [Vector2(0.0058, 0), Vector2(0.0058, 0.020), Vector2(0.0045, 0.022), Vector2(0, 0.022)], 12)
	YardParts.orange(k)
	k.lathe(Vector3.ZERO, [Vector2(0.0445, 0.180), Vector2(0.0445, 1.178), Vector2(0.040, 1.182)], 40)
	k.lathe(Vector3.ZERO, [Vector2(0.0385, 1.170), Vector2(0.0385, 2.215), Vector2(0.030, 2.222)], 40)
	k.tone = Craft.tone(Craft.BONE, 9)                 # Leuchtbänder mit Kanten
	for q: Array in [[0.500, 0.0445], [0.950, 0.0445], [1.400, 0.0385]]:
		var r: float = q[1]
		var y: float = q[0]
		k.lathe(Vector3(0, y, 0), [Vector2(r, 0), Vector2(r + 0.0018, 0.001), Vector2(r + 0.0018, 0.027), Vector2(r + 0.0006, 0.029), Vector2(r + 0.0006, 0.031), Vector2(r + 0.0018, 0.033), Vector2(r + 0.0018, 0.057), Vector2(r + 0.0006, 0.059), Vector2(r + 0.0006, 0.061), Vector2(r + 0.0018, 0.063), Vector2(r + 0.0018, 0.089), Vector2(r, 0.090)], 40)
	# Klemmschelle am Auszug mit Spannhebel
	YardParts.iron(k)
	k.lathe(Vector3(0, 1.150, 0), [Vector2(0.044, 0), Vector2(0.053, 0.002), Vector2(0.053, 0.058), Vector2(0.050, 0.062), Vector2(0.038, 0.062)], 40)
	for z: float in SIDES:
		box(k, 0.046, 0.088, 1.156, 1.206, z * 0.010 - 0.0045, z * 0.010 + 0.0045, 0.002)
	YardParts.bolt(k, Vector3(0.072, 1.181, 0.0145), Vector3.BACK, 0.0080)
	plastic(k, 7)
	ToolParts.loft(k, [[Vector3(0.072, 1.181, -0.015), Vector3.ZERO, Vector3.ZERO], [Vector3(0.072, 1.181, -0.015), Vector3(0.010, 0, 0), Vector3(0, 0.010, 0)], [Vector3(0.074, 1.176, -0.026), Vector3(0.010, 0, 0), Vector3(0, 0.010, 0)], [Vector3(0.078, 1.130, -0.034), Vector3(0.009, 0, 0), Vector3(0, 0.004, 0.006)], [Vector3(0.080, 1.082, -0.034), Vector3(0.012, 0, 0), Vector3(0, 0.004, 0.006)], [Vector3(0.080, 1.076, -0.034), Vector3.ZERO, Vector3.ZERO]], 3.0, 16)
	# Kurbelwinde
	YardParts.dark(k)
	for y: float in [0.700, 0.800]:
		k.lathe(Vector3(0, y - 0.012, 0), [Vector2(0.0445, 0), Vector2(0.0500, 0.001), Vector2(0.0500, 0.023), Vector2(0.0445, 0.024)], 32)
	for x: float in SIDES:
		ToolParts.plate(k, PackedVector2Array([Vector2(0.040, 0.690), Vector2(0.118, 0.715), Vector2(0.136, 0.750), Vector2(0.118, 0.785), Vector2(0.040, 0.812)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.036, 0, 0)), 0.003, 0.001)
		YardParts.bolt(k, Vector3(x * 0.039, 0.750, 0.098), Vector3(x, 0, 0), 0.0090)
		YardParts.dark(k)
	k.tone = Craft.tone(Craft.STEEL, 1)
	var drum := [Vector2(0.034, -0.032), Vector2(0.034, -0.029), Vector2(0.022, -0.029)]
	for i in 8:
		var y := -0.0255 + i * 0.0073
		drum.append_array([Vector2(0.0225, y - 0.0034), Vector2(0.0255, y - 0.0018), Vector2(0.0255, y + 0.0018), Vector2(0.0225, y + 0.0034)])
	drum.append_array([Vector2(0.022, 0.029), Vector2(0.034, 0.029), Vector2(0.034, 0.032)])
	ToolParts.turned(k, Vector3(0, 0.750, 0.098), Vector3.RIGHT, drum, 28)
	pipe(k, [Vector3(0.0, 0.765, 0.076), Vector3(0.0, 1.915, 0.062)], 0.0028, 8)
	ToolParts.turned(k, Vector3(0.039, 0.750, 0.098), Vector3.RIGHT, [Vector2(0, 0), Vector2(0.007, 0), Vector2(0.007, 0.030), Vector2(0, 0.030)], 12)
	YardParts.strut(k, Vector3(0.067, 0.745, 0.092), Vector3(0.067, 0.838, 0.160), 0.018, 0.006, Vector3.RIGHT, 0.002)
	k.tone = Craft.tone(Craft.SHELL, 7, 0.5)
	ToolParts.turned(k, Vector3(0.070, 0.832, 0.156), Vector3.RIGHT, [Vector2(0.006, 0), Vector2(0.0125, 0.003), Vector2(0.0145, 0.030), Vector2(0.0135, 0.058), Vector2(0.009, 0.064), Vector2(0, 0.065)], 18)
	# Seilkopf: Drehkranz, Wangen, gerillte Rollen, Ösen
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0.0385, 1.905), Vector2(0.054, 1.908), Vector2(0.057, 1.914), Vector2(0.057, 1.924), Vector2(0.050, 1.927), Vector2(0.050, 1.932), Vector2(0.058, 1.935), Vector2(0.058, 1.948), Vector2(0.0385, 1.950)], 40)
	k.lathe(Vector3.ZERO, [Vector2(0.0385, 2.020), Vector2(0.056, 2.022), Vector2(0.056, 2.040), Vector2(0.052, 2.045), Vector2(0.0385, 2.046)], 40)
	for z: float in SIDES:
		for s: float in SIDES:
			var zz := z * (0.063 + s * 0.016)
			YardParts.dark(k)
			ToolParts.plate(k, PackedVector2Array([Vector2(-0.040, 1.940), Vector2(0.040, 1.940), Vector2(0.046, 1.984), Vector2(0.040, 2.030), Vector2(-0.040, 2.030), Vector2(-0.046, 1.984)]), Transform3D(Basis(), Vector3(0, 0, zz)), 0.0030, 0.001)
		k.tone = Craft.tone(Craft.BRASS, 3, 0.6)
		ToolParts.turned(k, Vector3(0, 1.984, z * 0.063), Vector3.BACK, [Vector2(0.010, -0.0115), Vector2(0.037, -0.0115), Vector2(0.038, -0.0085), Vector2(0.0285, -0.0025), Vector2(0.0285, 0.0025), Vector2(0.038, 0.0085), Vector2(0.037, 0.0115), Vector2(0.010, 0.0115)], 36)
		YardParts.bolt(k, Vector3(0, 1.984, z * 0.082), Vector3(0, 0, z), 0.0100)
	for s: float in SIDES:                            # Ringösen
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(s * 0.038, 1.984, 0), Vector3(s, 0, 0), [Vector2(0.012, 0), Vector2(0.012, 0.010), Vector2(0.006, 0.012), Vector2(0.006, 0.020)], 16)
		var ring := PackedVector3Array()
		for i in 18:
			ring.append(Vector3(s * (0.071 + cos(TAU * i / 18.0) * 0.015), 1.984 + sin(TAU * i / 18.0) * 0.015, 0))
		k.tube(ring, 0.0045, 10, true)
	# Warnleuchte mit Drahtkorb
	plastic(k, 7)
	k.lathe(Vector3.ZERO, [Vector2(0.034, 2.205), Vector2(0.050, 2.210), Vector2(0.052, 2.216), Vector2(0.052, 2.230), Vector2(0.047, 2.234), Vector2(0, 2.234)], 40)
	glow(k, 13)
	var dome := [Vector2(0.041, 2.232)]
	for i in 5:                                       # Rippen im Glas
		dome.append_array([Vector2(0.041, 2.236 + i * 0.008), Vector2(0.0385, 2.240 + i * 0.008)])
	dome.append_array([Vector2(0.036, 2.276), Vector2(0.026, 2.286), Vector2(0, 2.290)])
	k.lathe(Vector3.ZERO, dome, 36)
	YardParts.iron(k)
	for i in 3:
		var a := PI * i / 3.0
		var o := Vector3(cos(a), 0, sin(a))
		pipe(k, bend([o * 0.047 + Vector3(0, 2.228, 0), o * 0.047 + Vector3(0, 2.268, 0), o * 0.030 + Vector3(0, 2.292, 0), Vector3(0, 2.297, 0), o * -0.030 + Vector3(0, 2.292, 0), o * -0.047 + Vector3(0, 2.268, 0), o * -0.047 + Vector3(0, 2.228, 0)], 4), 0.0022, 8)
	k.ring(Vector3(0, 2.256, 0), 0.0475, 0.0020, 36)


# --- Spendenbox ---

static func donations(k: MeshKit) -> void:
	YardParts.dark(k)
	box(k, -0.200, 0.200, 0.0, 0.014, -0.160, 0.160, 0.004)
	box(k, -0.090, 0.090, 0.012, 0.022, -0.090, 0.090, 0.003)
	for x: float in SIDES:
		for z: float in SIDES:
			YardParts.bolt(k, Vector3(x * 0.166, 0.014, z * 0.126), Vector3.UP, 0.0110)
			k.lathe(Vector3(x * 0.166, 0.022, z * 0.126), [Vector2(0.0055, 0), Vector2(0.0055, 0.018), Vector2(0, 0.020)], 12)
	YardParts.dark(k)
	box(k, -0.052, 0.052, 0.018, 0.880, -0.052, 0.052, 0.010)
	for s: float in SIDES:
		YardParts.gusset(k, Vector3(s * 0.050, 0.014, 0), Vector3(s * 0.085, 0, 0), Vector3(0, 0.120, 0), 0.004)
		YardParts.gusset(k, Vector3(0, 0.014, s * 0.050), Vector3(0, 0, s * 0.075), Vector3(0, 0.120, 0), 0.004)
		YardParts.gusset(k, Vector3(s * 0.050, 0.872, 0), Vector3(s * 0.110, 0, 0), Vector3(0, -0.100, 0), 0.004)
	box(k, -0.150, 0.150, 0.866, 0.878, -0.105, 0.105, 0.003)
	for s: float in SIDES:                            # Zierrillen im Pfosten
		YardParts.black(k)
		for q: float in [-0.018, 0.018]:
			box(k, q - 0.002, q + 0.002, 0.17, 0.76, s * 0.052 - 0.0008, s * 0.052 + 0.0008, 0.0002)
			box(k, s * 0.052 - 0.0008, s * 0.052 + 0.0008, 0.17, 0.76, q - 0.002, q + 0.002, 0.0002)
		YardParts.orange(k)
		box(k, -0.0545, 0.0545, 0.808, 0.822, -0.0545, 0.0545, 0.002) if s > 0 else box(k, -0.0545, 0.0545, 0.160, 0.174, -0.0545, 0.0545, 0.002)
	# Kasten: gerundeter Blechkörper mit umlaufenden Sicken
	YardParts.orange(k)
	var row := func(y: float, x: float, z: float) -> Array: return [Vector3(0, y, 0), Vector3(x, 0, 0), Vector3(0, 0, z)]
	ToolParts.loft(k, [row.call(0.878, 0.0, 0.0), row.call(0.878, 0.184, 0.122), row.call(0.884, 0.192, 0.130), row.call(0.900, 0.194, 0.132), row.call(0.902, 0.199, 0.1365), row.call(0.924, 0.199, 0.1365), row.call(0.926, 0.194, 0.132), row.call(1.206, 0.194, 0.132), row.call(1.208, 0.199, 0.1365), row.call(1.228, 0.199, 0.1365), row.call(1.230, 0.0, 0.0)], 12.0, 64)
	for s: float in SIDES:                            # Tafel, davor steht die Schrift aus gear.gd
		plastic(k, 7)
		box(k, -0.162, 0.162, 0.970, 1.168, minf(s * 0.120, s * 0.1400), maxf(s * 0.120, s * 0.1400), 0.002)
		var was := k.xf
		k.xf = was * Transform3D(Basis(Vector3.UP, 0.0 if s < 0 else PI), Vector3.ZERO)
		k.tone = Craft.tone(Craft.BRASS, 3, 0.6)
		frame(k, Vector3(0, 1.069, -0.1400), 0.170, 0.106, 0.010, -0.0060, 0.006, 0.002)
		for q: Vector2 in [Vector2(-0.165, 1.170), Vector2(0.165, 1.170), Vector2(-0.165, 0.968), Vector2(0.165, 0.968)]:
			ToolParts.screw(k, Vector3(q.x, q.y, -0.1460), Vector3.FORWARD, 0.0036)
		for x: float in SIDES:                        # kleine Münzen neben der Schrift unten
			_coin(k, Vector3(x * 0.125, 0.996, -0.1400), Vector3.FORWARD, 0.0110)
		k.xf = was
		_heart(k, s)
	# Deckel mit Wulst, Schlitz mit Messinglippe, Scharnier hinten
	YardParts.dark(k)
	for s: float in SIDES:
		box(k, -0.217, 0.217, 1.226, 1.258, minf(s * 0.011, s * 0.157), maxf(s * 0.011, s * 0.157), 0.007)
		box(k, minf(s * 0.092, s * 0.217), maxf(s * 0.092, s * 0.217), 1.226, 1.258, -0.020, 0.020, 0.002)
		box(k, -0.200, 0.200, 1.254, 1.264, minf(s * 0.024, s * 0.140), maxf(s * 0.024, s * 0.140), 0.004)
	YardParts.black(k)
	box(k, -0.100, 0.100, 1.225, 1.232, -0.016, 0.016, 0.001)
	k.tone = Craft.tone(Craft.BRASS, 3, 1.0)
	for s: float in SIDES:
		box(k, -0.100, 0.100, 1.232, 1.268, s * 0.0125 - 0.004, s * 0.0125 + 0.004, 0.0025)
		box(k, s * 0.096 - 0.005, s * 0.096 + 0.005, 1.232, 1.268, -0.0165, 0.0165, 0.0025)
		pipe(k, [Vector3(s * 0.120, 1.236, 0.160), Vector3(s * 0.060, 1.236, 0.160)], 0.0070, 14)
		k.tone = Craft.tone(Craft.STEEL, 1)
		pipe(k, [Vector3(s * 0.124, 1.236, 0.160), Vector3(s * 0.056, 1.236, 0.160)], 0.0040, 10)
		k.tone = Craft.tone(Craft.BRASS, 3, 1.0)
	# Überfalle mit Vorhängeschloss an der rechten Seite unten
	var c := Vector3(0.150, 0.944, -0.1365)
	YardParts.iron(k)
	box(k, c.x - 0.013, c.x + 0.013, c.y - 0.016, c.y + 0.018, c.z - 0.004, c.z + 0.002, 0.0015)
	k.tone = Craft.tone(Craft.STEEL, 1, 1.0)
	pipe(k, bend([c + Vector3(-0.010, -0.018, -0.012), c + Vector3(-0.010, 0.002, -0.012), c + Vector3(0, 0.012, -0.012), c + Vector3(0.010, 0.002, -0.012), c + Vector3(0.010, -0.018, -0.012)], 5), 0.0030, 10)
	k.tone = Craft.tone(Craft.BRASS, 3, 0.8)
	k.box(c + Vector3(0, -0.032, -0.012), Vector3(0.034, 0.030, 0.014), Basis(), 0.004)
	YardParts.black(k)
	k.box(c + Vector3(0, -0.034, -0.0192), Vector3(0.0026, 0.010, 0.0010), Basis(), 0.0002)


static func _coin(k: MeshKit, at: Vector3, out: Vector3, r: float) -> void:
	k.tone = Craft.tone(Craft.BRASS, 3, 0.8)
	ToolParts.turned(k, at, out, [Vector2(r, 0), Vector2(r, r * 0.22), Vector2(r * 0.94, r * 0.28), Vector2(r * 0.80, r * 0.28), Vector2(r * 0.76, r * 0.18), Vector2(0, r * 0.18)], 28)


## Herz aus Messing an der Seite, s: welche
static func _heart(k: MeshKit, s: float) -> void:
	var p := PackedVector2Array()
	for i in 36:
		var t := TAU * i / 36.0
		p.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 0.0036)
	var turn := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	k.tone = Craft.tone(Craft.LACQUER, 16)
	ToolParts.turned(k, Vector3(s * 0.190, 1.069, 0), Vector3(s, 0, 0), [Vector2(0.086, 0), Vector2(0.086, 0.0060), Vector2(0.082, 0.0085), Vector2(0, 0.0085)], 48)
	k.tone = Craft.tone(Craft.BRASS, 3, 0.8)
	ToolParts.plate(k, p, Transform3D(turn, Vector3(s * 0.1995, 1.072, 0)), 0.0030, 0.0014)
	ToolParts.turned(k, Vector3(s * 0.190, 1.069, 0), Vector3(s, 0, 0), [Vector2(0.079, 0.0080), Vector2(0.079, 0.0105), Vector2(0.076, 0.0110), Vector2(0.0745, 0.0080)], 48)


# --- Drohne ---

static func drone(k: MeshKit) -> void:
	# Unterschale, oranger Rahmen, weiße Haube
	var row := func(z: float, y: float, x: float, h: float) -> Array: return [Vector3(0, y, z), Vector3(x, 0, 0), Vector3(0, h, 0)]
	plastic(k, 7)
	ToolParts.loft(k, [row.call(-0.142, -0.022, 0.0, 0.0), row.call(-0.142, -0.022, 0.060, 0.014), row.call(-0.132, -0.026, 0.082, 0.020), row.call(-0.080, -0.030, 0.104, 0.022), row.call(0.080, -0.030, 0.104, 0.022), row.call(0.132, -0.026, 0.082, 0.020), row.call(0.142, -0.022, 0.060, 0.014), row.call(0.142, -0.022, 0.0, 0.0)], 4.0, 40)
	plastic(k, 5)
	ToolParts.loft(k, [row.call(-0.155, -0.005, 0.0, 0.0), row.call(-0.155, -0.005, 0.064, 0.007), row.call(-0.146, -0.005, 0.090, 0.0095), row.call(-0.090, -0.005, 0.119, 0.0095), row.call(0.090, -0.005, 0.119, 0.0095), row.call(0.146, -0.005, 0.090, 0.0095), row.call(0.155, -0.005, 0.064, 0.007), row.call(0.155, -0.005, 0.0, 0.0)], 5.0, 40)
	plastic(k, 9)
	var hood := []
	for i in 19:                                      # Haube von vorn nach hinten, vorn steiler
		var t := i / 18.0
		var z := lerpf(-0.146, 0.080, t)
		var f := pow(sin(clampf(t * 0.62 + 0.03, 0.0, 1.0) * PI), 0.55)
		if i == 0:
			hood.append(row.call(z, 0.004, 0.0, 0.0))
		hood.append(row.call(z, 0.004, 0.104 * minf(1.0, 0.55 + f * 0.48), 0.056 * f))
	hood.append(row.call(0.080, 0.004, 0.0, 0.0))
	ToolParts.loft(k, hood, 2.6, 44)
	# Akku hinten, eingeschoben, mit Riegel und Ladeanzeige
	plastic(k, 7)
	ToolParts.loft(k, [row.call(0.076, 0.022, 0.0, 0.0), row.call(0.076, 0.022, 0.066, 0.028), row.call(0.138, 0.018, 0.064, 0.024), row.call(0.146, 0.017, 0.058, 0.019), row.call(0.146, 0.017, 0.0, 0.0)], 6.0, 32)
	for i in 6:
		box(k, -0.050, 0.050, 0.046 - i * 0.0004, 0.0495 - i * 0.0006, 0.084 + i * 0.0080, 0.0875 + i * 0.0080, 0.001)
	plastic(k, 5)
	k.box(Vector3(0, 0.028, 0.1465), Vector3(0.040, 0.012, 0.006), Basis(), 0.002)
	for i in 4:
		glow(k, 10)
		k.box(Vector3(-0.018 + i * 0.012, 0.010, 0.1468), Vector3(0.007, 0.0034, 0.002), Basis(), 0.0006)
	# Lüftungsschlitze, Schrauben, Fuge der Haube, GPS-Pilz
	YardParts.black(k)
	for s: float in SIDES:
		for i in 6:
			k.box(Vector3(s * 0.1015, 0.016, -0.050 + i * 0.014), Vector3(0.010, 0.016, 0.0050), Basis(Vector3.RIGHT, 0.5), 0.0012)
	for x: float in SIDES:
		for z: float in SIDES:
			ToolParts.screw(k, Vector3(x * 0.098, 0.0045, z * 0.112), Vector3.UP, 0.0040)
	plastic(k, 7)
	k.lathe(Vector3(0, 0.056, 0.010), [Vector2(0.026, 0), Vector2(0.026, 0.0045), Vector2(0.022, 0.0075), Vector2(0, 0.0090)], 28)
	plastic(k, 5)
	k.lathe(Vector3(0, 0.056, 0.010), [Vector2(0.0264, 0.0015), Vector2(0.0270, 0.0020), Vector2(0.0270, 0.0034), Vector2(0.0264, 0.0040)], 28)
	for x: float in SIDES:
		for z: float in SIDES:
			_arm(k, x, z)
	_camera(k)
	for s: float in SIDES:                            # Kufen aus gebogenem Rohr
		k.tone = Craft.tone(Craft.SHELL, 7)
		pipe(k, bend([Vector3(s * 0.060, -0.044, -0.062), Vector3(s * 0.088, -0.078, -0.060), Vector3(s * 0.099, -0.112, -0.058), Vector3(s * 0.100, -0.1195, -0.048), Vector3(s * 0.100, -0.1195, 0.048), Vector3(s * 0.099, -0.112, 0.058), Vector3(s * 0.088, -0.078, 0.060), Vector3(s * 0.060, -0.044, 0.062)], 4), 0.0050, 12)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		pipe(k, [Vector3(s * 0.100, -0.1195, -0.036), Vector3(s * 0.100, -0.1195, 0.036)], 0.0072, 12)
		plastic(k, 5)
		for z: float in SIDES:
			k.box(Vector3(s * 0.066, -0.048, z * 0.061), Vector3(0.028, 0.012, 0.022), Basis(), 0.003)
			ToolParts.screw(k, Vector3(s * 0.066, -0.054, z * 0.061), Vector3.DOWN, 0.0030)
			plastic(k, 5)
	YardParts.iron(k)                                 # Lasthaken unter dem Bauch
	k.lathe(Vector3(0, -0.075, 0), [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.014, 0.004), Vector2(0.014, 0.014), Vector2(0.024, 0.018), Vector2(0.024, 0.026)], 24)
	k.tone = Craft.tone(Craft.STEEL, 1, 1.0)
	pipe(k, bend([Vector3(0, -0.074, 0), Vector3(0, -0.086, 0), Vector3(0.010, -0.094, 0), Vector3(0.009, -0.106, 0), Vector3(-0.002, -0.110, 0), Vector3(-0.011, -0.103, 0)], 4), 0.0036, 10)


## Ausleger mit Klappgelenk, Motor und Schutzring
static func _arm(k: MeshKit, x: float, z: float) -> void:
	var c := Vector3(x * 0.270, 0, z * 0.270)
	var root := Vector3(x * 0.086, 0.004, z * 0.096)
	var dir := (Vector3(c.x, 0.018, c.z) - root).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	var end := Vector3(c.x, 0.020, c.z)
	plastic(k, 5)                                     # Gelenk
	k.lathe(root + dir * 0.026 + Vector3(0, -0.019, 0), [Vector2(0, 0), Vector2(0.017, 0), Vector2(0.019, 0.003), Vector2(0.019, 0.035), Vector2(0.017, 0.038), Vector2(0, 0.038)], 28)
	ToolParts.screw(k, root + dir * 0.026 + Vector3(0, 0.019, 0), Vector3.UP, 0.0075)
	k.tone = Craft.tone(Craft.SHELL, 23, 0.3)          # Kohlefaserrohr, zur Mitte hin dünner
	ToolParts.loft(k, [[root, Vector3.ZERO, Vector3.ZERO], [root, side * 0.016, up * 0.014], [root + dir * 0.050, side * 0.0135, up * 0.0120], [root.lerp(end, 0.55), side * 0.0105, up * 0.0092], [end - dir * 0.030, side * 0.0105, up * 0.0092], [end, side * 0.013, up * 0.010], [end, Vector3.ZERO, Vector3.ZERO]], 4.0, 24)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)           # Schellen
	for t: float in [0.42, 0.86]:
		var p := root.lerp(end, t)
		ToolParts.loft(k, [[p - dir * 0.005, side * 0.010, up * 0.009], [p - dir * 0.005, side * 0.0130, up * 0.0118], [p + dir * 0.005, side * 0.0130, up * 0.0118], [p + dir * 0.005, side * 0.010, up * 0.009]], 4.0, 24)
	for i in 3:                                       # Motorkabel oben auf dem Ausleger
		k.tone = Craft.tone(Craft.RUBBER, [19, 23, 4][i])
		var o := side * (i - 1) * 0.0042
		pipe(k, bend([root + dir * 0.055 + up * 0.0125 + o, root.lerp(end, 0.5) + up * 0.0110 + o, end - dir * 0.050 + up * 0.0110 + o, end - dir * 0.022 + up * 0.016 + o], 4), 0.0018, 6)
	# Motor: Sockel, Wicklungen, Glocke mit Fenstern
	plastic(k, 7)
	k.lathe(Vector3(c.x, 0.002, c.z), [Vector2(0, 0), Vector2(0.020, 0), Vector2(0.026, 0.006), Vector2(0.027, 0.028), Vector2(0.020, 0.030)], 32)
	k.tone = Craft.tone(Craft.BRASS, 26)
	k.lathe(Vector3(c.x, 0.030, c.z), [Vector2(0.021, 0), Vector2(0.021, 0.024)], 24)
	plastic(k, 5)
	k.lathe(Vector3(c.x, 0.032, c.z), [Vector2(0.020, 0), Vector2(0.028, 0), Vector2(0.0285, 0.005), Vector2(0.024, 0.006)], 32)
	k.lathe(Vector3(c.x, 0.052, c.z), [Vector2(0.024, 0), Vector2(0.0285, 0.001), Vector2(0.0285, 0.012), Vector2(0.0240, 0.018), Vector2(0.010, 0.0205), Vector2(0, 0.0205)], 32)
	for i in 10:
		var a := TAU * i / 10.0
		k.box(Vector3(c.x + cos(a) * 0.0262, 0.045, c.z + sin(a) * 0.0262), Vector3(0.004, 0.018, 0.006), Basis(Vector3.UP, -a), 0.001)
	# Schutzring als Hohlprofil, außen eine farbige Wulst
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.lathe(Vector3(c.x, 0.0875, c.z), [Vector2(0.1575, 0.012), Vector2(0.1555, 0.0), Vector2(0.1575, -0.014), Vector2(0.1610, -0.0200), Vector2(0.1660, -0.0200), Vector2(0.1690, -0.015), Vector2(0.1690, 0.012), Vector2(0.1660, 0.0190), Vector2(0.1610, 0.0195), Vector2(0.1575, 0.012)], 72)
	plastic(k, 5)
	k.lathe(Vector3(c.x, 0.0875, c.z), [Vector2(0.1685, -0.004), Vector2(0.1705, -0.0025), Vector2(0.1705, 0.0025), Vector2(0.1685, 0.004)], 72)
	k.tone = Craft.tone(Craft.SHELL, 7)
	var turn := atan2(z, x)
	for i in 5:                                       # Speichen mit Profil und Fuß am Ring
		var a := turn + TAU * i / 5.0
		var o := Vector3(cos(a), 0, sin(a))
		var q := Vector3(-o.z, 0, o.x)
		var b := Vector3(c.x, 0, c.z)
		ToolParts.loft(k, [[b + o * 0.022 + Vector3(0, 0.022, 0), Vector3.ZERO, Vector3.ZERO], [b + o * 0.022 + Vector3(0, 0.022, 0), q * 0.0060, Vector3(0, 0.0070, 0)], [b + o * 0.070 + Vector3(0, 0.040, 0), q * 0.0030, Vector3(0, 0.0055, 0)], [b + o * 0.140 + Vector3(0, 0.064, 0), q * 0.0028, Vector3(0, 0.0050, 0)], [b + o * 0.161 + Vector3(0, 0.074, 0), q * 0.0075, Vector3(0, 0.0065, 0)], [b + o * 0.161 + Vector3(0, 0.074, 0), Vector3.ZERO, Vector3.ZERO]], 2.4, 14)
	glow(k, 13 if z < 0 else 10)                       # Positionslicht am Ring
	k.box(c + Vector3(x * 0.1195, 0.0975, z * 0.1195), Vector3(0.016, 0.0055, 0.006), Basis(Vector3.UP, -atan2(z, x) + PI * 0.5), 0.0015)


## Kamera am Gelenk, schaut nach vorn unten
static func _camera(k: MeshKit) -> void:
	plastic(k, 7)
	k.lathe(Vector3(0, -0.046, -0.128), [Vector2(0, 0), Vector2(0.018, 0), Vector2(0.020, 0.004), Vector2(0.020, 0.020)], 24)
	for s: float in SIDES:
		YardParts.strut(k, Vector3(s * 0.030, -0.040, -0.128), Vector3(s * 0.030, -0.026, -0.158), 0.014, 0.005, Vector3(s, 0, 0), 0.002)
		ToolParts.turned(k, Vector3(s * 0.027, -0.026, -0.158), Vector3(s, 0, 0), [Vector2(0.011, 0), Vector2(0.011, 0.006), Vector2(0.008, 0.008), Vector2(0, 0.008)], 20)
	k.box(Vector3(0, -0.041, -0.128), Vector3(0.064, 0.008, 0.016), Basis(), 0.003)
	k.box(Vector3(0, -0.026, -0.156), Vector3(0.050, 0.042, 0.038), Basis(), 0.008)
	plastic(k, 9)
	k.box(Vector3(0, -0.0045, -0.156), Vector3(0.044, 0.004, 0.032), Basis(), 0.0015)
	plastic(k, 7)
	ToolParts.turned(k, Vector3(0, -0.026, -0.174), Vector3.FORWARD, [Vector2(0.019, 0), Vector2(0.019, 0.010), Vector2(0.0175, 0.0125), Vector2(0.0165, 0.0125), Vector2(0.0155, 0.006), Vector2(0.0110, 0.004)], 32)
	glow(k, 12)
	ToolParts.turned(k, Vector3(0, -0.026, -0.174), Vector3.FORWARD, [Vector2(0.0160, 0.0090), Vector2(0.0140, 0.0100), Vector2(0.0125, 0.0080)], 32)
	k.tone = Craft.tone(Craft.GLASS, 23, 1.0)
	ToolParts.turned(k, Vector3(0, -0.026, -0.174), Vector3.FORWARD, [Vector2(0.0125, 0.0050), Vector2(0.0090, 0.0085), Vector2(0.0045, 0.0100), Vector2(0, 0.0104)], 28)


static func rotor(k: MeshKit) -> void:
	YardParts.iron(k)
	k.lathe(Vector3.ZERO, [Vector2(0, -0.016), Vector2(0.0100, -0.016), Vector2(0.0110, -0.012), Vector2(0.0110, 0.0050), Vector2(0.0085, 0.0070)], 28)
	plastic(k, 5)                                     # Spinner
	k.lathe(Vector3.ZERO, [Vector2(0.0095, 0.0050), Vector2(0.0095, 0.0070), Vector2(0.0082, 0.0105), Vector2(0.0050, 0.0130), Vector2(0, 0.0138)], 28)
	for s: float in SIDES:
		k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
		var rows := []
		# [Abstand, halbe Tiefe, halbe Dicke, Anstellung, nach hinten]
		for q: Array in [[0.006, 0.0, 0.0, 0.5, 0.0], [0.006, 0.0055, 0.0040, 0.5, 0.0], [0.020, 0.0070, 0.0030, 0.45, 0.001], [0.040, 0.0112, 0.0019, 0.36, 0.002], [0.075, 0.0108, 0.0015, 0.25, 0.001], [0.110, 0.0088, 0.0012, 0.18, -0.001], [0.135, 0.0066, 0.0010, 0.14, -0.003]]:
			rows.append(_blade(q, s))
		ToolParts.loft(k, rows + [_blade([0.1352, 0.0, 0.0, 0.14, -0.003], s)], 2.2, 18)
		plastic(k, 5)                                 # farbige Spitze
		ToolParts.loft(k, [_blade([0.1350, 0.0, 0.0, 0.14, -0.003], s), _blade([0.1350, 0.0068, 0.0012, 0.14, -0.003], s), _blade([0.1440, 0.0054, 0.0010, 0.12, -0.004], s), _blade([0.1485, 0.0026, 0.0007, 0.12, -0.005], s), _blade([0.1490, 0.0, 0.0, 0.12, -0.005], s)], 2.2, 18)


static func _blade(q: Array, s: float) -> Array:
	var a: float = q[3]
	var chord := Vector3(0, sin(a), cos(a) * s)
	return [Vector3(s * float(q[0]), 0.0005, float(q[4]) * s), chord * float(q[1]), Vector3(0, cos(a), -sin(a) * s) * float(q[2])]


## Holzkiste mit Rahmen und Schrägleiste, an vier Seilen zur Öse
static func load_box(k: MeshKit) -> void:
	const Y0 := -0.330
	const Y1 := -0.142
	k.tone = Craft.tone(Craft.WOOD, 21)
	for i in 4:
		var y := lerpf(Y0, Y1, (i + 0.5) / 4.0)
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(0, y, 0), Vector3(0.226, 0.0450, 0.226), Basis(), 0.003, Vector2(i * 0.41, i * 0.27))
		k.box(Vector3(-0.084 + i * 0.056, Y1 - 0.003, 0), Vector3(0.0545, 0.010, 0.228), Basis(), 0.002, Vector2(i * 0.17, 0.3))
	for s: float in SIDES:
		for q: float in SIDES:
			k.tone = Craft.tone(Craft.WOOD, 8)
			k.box(Vector3(s * 0.107, (Y0 + Y1) * 0.5, q * 0.1185), Vector3(0.034, Y1 - Y0, 0.012), Basis(), 0.003, Vector2(s, q))
			k.box(Vector3(q * 0.1185, (Y0 + Y1) * 0.5, s * 0.0975), Vector3(0.012, Y1 - Y0, 0.030), Basis(), 0.003, Vector2(q, s * 0.3))
			k.box(Vector3(0, (Y0 + 0.016) if q < 0 else (Y1 - 0.016), s * 0.1185), Vector3(0.180, 0.032, 0.011), Basis(), 0.003, Vector2(s * 0.7, q))
			k.box(Vector3(s * 0.1185, (Y0 + 0.016) if q < 0 else (Y1 - 0.016), 0), Vector3(0.011, 0.032, 0.165), Basis(), 0.003, Vector2(s * 0.2, q * 0.6))
			for y: float in [Y0 + 0.016, Y1 - 0.016]:
				for o: float in [-0.008, 0.008]:
					YardParts.iron(k)
					ToolParts.turned(k, Vector3(s * (0.107 + o), y + o * 0.6, q * 0.1245), Vector3(0, 0, q), [Vector2(0.0032, 0), Vector2(0.0026, 0.0009), Vector2(0, 0.0011)], 8)
					ToolParts.turned(k, Vector3(q * 0.1245, y - o * 0.6, s * (0.0975 + o)), Vector3(q, 0, 0), [Vector2(0.0032, 0), Vector2(0.0026, 0.0009), Vector2(0, 0.0011)], 8)
		k.tone = Craft.tone(Craft.WOOD, 8)
		YardParts.strut(k, Vector3(-0.085 * s, Y0 + 0.034, s * 0.1175), Vector3(0.085 * s, Y1 - 0.034, s * 0.1175), 0.030, 0.009, Vector3(0, 0, s), 0.002)
	# Zurrband über Kreuz mit Schnalle, Seile zur Öse
	k.tone = Craft.tone(Craft.CLOTH, 5)
	for y: float in [Y1 + 0.0035]:
		box(k, -0.1265, 0.1265, y - 0.001, y + 0.001, -0.011, 0.011, 0.0005)
		box(k, -0.011, 0.011, y + 0.0005, y + 0.0025, -0.1265, 0.1265, 0.0005)
	for s: float in SIDES:
		box(k, s * 0.1265 - 0.0012, s * 0.1265 + 0.0012, Y0 - 0.001, Y1 + 0.0045, -0.011, 0.011, 0.0005)
		box(k, -0.011, 0.011, Y0 - 0.001, Y1 + 0.006, s * 0.1265 - 0.0012, s * 0.1265 + 0.0012, 0.0005)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
	frame(k, Vector3(0, -0.225, -0.1280), 0.017, 0.013, 0.0040, -0.0030, 0.0010, 0.001)
	for x: float in SIDES:
		for z: float in SIDES:
			k.tone = Craft.tone(Craft.CLOTH, 27)
			pipe(k, [Vector3(x * 0.100, Y1 + 0.004, z * 0.100), Vector3(x * 0.006, -0.118, z * 0.006)], 0.0026, 8)
			YardParts.iron(k)
			k.ring(Vector3(x * 0.100, Y1 + 0.005, z * 0.100), 0.0070, 0.0020, 14)
	k.tone = Craft.tone(Craft.STEEL, 1, 1.0)
	var ring := PackedVector3Array()
	for i in 16:
		ring.append(Vector3(0, -0.114 + sin(TAU * i / 16.0) * 0.009, cos(TAU * i / 16.0) * 0.009))
	k.tube(ring, 0.0028, 10, true)


# --- Strahler ---

## Leuchtkopf mit Rahmen, Gitter zwischen den Feldern, Kühlkörper, Netzteil. at: Mitte, vorn ist -z. w, h: halbe Maße, px, py: Abstand der Felder
static func _head(k: MeshKit, at: Transform3D, w: float, h: float, px: float, py: float, lift: float) -> void:
	var was := k.xf
	k.xf = was * at
	YardParts.black(k)
	box(k, -w + 0.006, w - 0.006, -h + 0.006, h - 0.006, -0.0375, -0.004, 0.002)
	YardParts.orange(k)
	frame(k, Vector3.ZERO, w, h, 0.0125, -0.0540, -0.0020, 0.004)
	box(k, -w + 0.004, w - 0.004, h - 0.004, h + 0.001, -0.0720, -0.030, 0.0015)     # Blende oben
	for x: float in SIDES:
		for y: float in SIDES:
			ToolParts.screw(k, Vector3(x * (w - 0.0062), y * (h - 0.0062), -0.0540), Vector3.FORWARD, 0.0036)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.5)            # Reflektorstege
	for i in 5:
		var x := (i - 2) * px
		box(k, x - 0.0022, x + 0.0022, -h + 0.012, h - 0.012, -0.0470, -0.0360, 0.0008)
	for i in 4:
		var y := (i - 1.5) * py + lift
		if absf(y) < h - 0.013:
			box(k, -w + 0.012, w - 0.012, y - 0.0022, y + 0.0022, -0.0465, -0.0360, 0.0008)
	YardParts.dark(k)                                 # Kühlkörper: Rippen mit Schräge
	box(k, -w + 0.003, w - 0.003, -h + 0.003, h - 0.003, -0.004, 0.003, 0.002)
	for i in 17:
		var x := lerpf(-w + 0.012, w - 0.012, i / 16.0)
		var d := 0.030 if absf(x) > 0.046 else 0.018
		ToolParts.plate(k, PackedVector2Array([Vector2(0.002, -h + 0.010), Vector2(d, -h + 0.028), Vector2(d, h - 0.028), Vector2(0.002, h - 0.010)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0, 0)), 0.0013, 0.0004)
	plastic(k, 7)                                     # Netzteil mit Verschraubung und Kabel
	box(k, -0.044, 0.044, -0.034, 0.044, 0.016, 0.043, 0.005)
	k.tone = Craft.tone(Craft.BONE, 9)
	k.box(Vector3(0, 0.016, 0.0434), Vector3(0.050, 0.026, 0.0010), Basis(), 0.0003)
	YardParts.black(k)
	for i in 3:
		k.box(Vector3(-0.004, 0.024 - i * 0.007, 0.0441), Vector3(0.034 - i * 0.006, 0.0018, 0.0006), Basis(), 0.0001)
	for x: float in SIDES:
		for y: float in [-0.028, 0.038]:
			ToolParts.screw(k, Vector3(x * 0.038, y, 0.043), Vector3.BACK, 0.0028)
	YardParts.rubber(k)
	ToolParts.turned(k, Vector3(0.018, -0.034, 0.030), Vector3.DOWN, [Vector2(0.0085, 0), Vector2(0.0085, 0.008), Vector2(0.0060, 0.010), Vector2(0.0050, 0.022), Vector2(0, 0.022)], 14)
	k.xf = was


## Bügel um den Kopf, unten auf dem Querträger verschraubt. c: Drehpunkt, low: Oberkante des Trägers
static func _yoke(k: MeshKit, c: Vector3, w: float, low: float, big := Vector2(1, 1)) -> void:
	for s: float in SIDES:
		YardParts.iron(k)
		var x := c.x + s * (w + 0.0050)
		YardParts.strut(k, Vector3(x, low, 0), Vector3(x, c.y, c.z), 0.026, 0.0045, Vector3(s, 0, 0), 0.001)
		ToolParts.turned(k, Vector3(x - s * 0.002, c.y, c.z), Vector3(s, 0, 0), [Vector2(0.019, 0), Vector2(0.019, 0.0045), Vector2(0, 0.0045)], 24)
		if (s > 0.0 and big.y > 0.0) or (s < 0.0 and big.x > 0.0):
			knob(k, Vector3(x + s * 0.002, c.y, c.z), Vector3(s, 0, 0), 0.016, 0.018)
		else:
			YardParts.bolt(k, Vector3(x + s * 0.001, c.y, c.z), Vector3(s, 0, 0), 0.0035)
	YardParts.iron(k)
	box(k, c.x - w - 0.007, c.x + w + 0.007, low - 0.001, low + 0.0045, -0.013, 0.013, 0.001)
	YardParts.bolt(k, Vector3(c.x, low + 0.0045, 0), Vector3.UP, 0.0085)


static func lamp(k: MeshKit) -> void:
	# Mast: drei Rohre ineinander, Klemmen mit Knebel
	k.tone = Craft.tone(Craft.STEEL, 1, 0.4)
	for q: Array in [[0.399, 0.990, 0.0185], [0.960, 1.320, 0.0160], [1.290, 1.612, 0.0135]]:
		var r: float = q[2]
		k.lathe(Vector3.ZERO, [Vector2(0, q[0]), Vector2(r, q[0]), Vector2(r, q[1]), Vector2(r * 0.85, float(q[1]) + 0.002)], 28)
	for y: float in [0.949, 1.279]:
		plastic(k, 7)
		k.lathe(Vector3(0, y, 0), [Vector2(0.0160, 0), Vector2(0.0235, 0.002), Vector2(0.0255, 0.008), Vector2(0.0255, 0.040), Vector2(0.0235, 0.046), Vector2(0.0225, 0.058), Vector2(0.0150, 0.061)], 28)
		for i in 8:
			var a := TAU * i / 8.0
			k.box(Vector3(cos(a) * 0.0252, y + 0.024, sin(a) * 0.0252), Vector3(0.003, 0.028, 0.005), Basis(Vector3.UP, -a), 0.001)
		k.box(Vector3(0, y + 0.024, 0.030), Vector3(0.022, 0.026, 0.014), Basis(), 0.003)
		k.tone = Craft.tone(Craft.STEEL, 1)
		ToolParts.turned(k, Vector3(0, y + 0.024, 0.036), Vector3.BACK, [Vector2(0.0045, 0), Vector2(0.0045, 0.014)], 12)
		knob(k, Vector3(0, y + 0.024, 0.044), Vector3.BACK, 0.015, 0.016)
	# Dreibein: obere und untere Gelenkkrone, Rohrbeine, Streben
	for q: Array in [[0.585, 0.036, 0.055], [0.400, 0.028, 0.034]]:
		var y: float = q[0]
		var r: float = q[1]
		var h: float = q[2]
		YardParts.orange(k)
		k.lathe(Vector3(0, y, 0), [Vector2(0.0185, 0), Vector2(r - 0.004, 0), Vector2(r, 0.004), Vector2(r, h - 0.004), Vector2(r - 0.004, h), Vector2(0.0185, h)], 32)
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var hip := o * 0.046 + Vector3(0, 0.612, 0)
		var toe := o * 0.329 + Vector3(0, 0.026, 0)
		YardParts.orange(k)
		for s: float in SIDES:
			k.box(o * 0.044 + side * s * 0.013 + Vector3(0, 0.612, 0), Vector3(0.030, 0.034, 0.005), Basis(o, Vector3.UP, side), 0.002)
			k.box(o * 0.034 + side * s * 0.009 + Vector3(0, 0.417, 0), Vector3(0.022, 0.020, 0.004), Basis(o, Vector3.UP, side), 0.001)
			YardParts.bolt(k, hip + side * s * 0.0155, side * s, 0.0055)
			YardParts.orange(k)
		YardParts.dark(k)
		pipe(k, [hip, hip.lerp(toe, 0.62)], 0.0118, 18)
		pipe(k, [hip.lerp(toe, 0.60), toe], 0.0092, 16)
		var out := (toe - hip).normalized()
		plastic(k, 7)
		ToolParts.turned(k, hip.lerp(toe, 0.60), out, [Vector2(0.0118, -0.012), Vector2(0.0150, -0.010), Vector2(0.0150, 0.014), Vector2(0.0092, 0.018)], 20)
		var mid := hip.lerp(toe, 0.52)
		ToolParts.turned(k, mid, out, [Vector2(0.0118, -0.013), Vector2(0.0148, -0.011), Vector2(0.0148, 0.011), Vector2(0.0118, 0.013)], 20)
		YardParts.iron(k)
		YardParts.strut(k, o * 0.036 + Vector3(0, 0.417, 0), mid, 0.014, 0.005, side, 0.001)
		YardParts.bolt(k, mid + side * 0.003, side, 0.0045)
		YardParts.rubber(k)
		k.lathe(Vector3(toe.x, 0, toe.z), [Vector2(0, 0), Vector2(0.030, 0), Vector2(0.033, 0.003), Vector2(0.033, 0.009), Vector2(0.024, 0.014), Vector2(0.016, 0.030), Vector2(0.013, 0.042), Vector2(0.009, 0.044)], 24)
	# Querträger mit Kappen
	YardParts.dark(k)
	box(k, -0.262, 0.262, 1.604, 1.634, -0.015, 0.015, 0.003)
	plastic(k, 7)
	for s: float in SIDES:
		box(k, s * 0.262 - 0.004, s * 0.262 + 0.004, 1.602, 1.636, -0.017, 0.017, 0.003)
	YardParts.orange(k)
	k.lathe(Vector3(0, 1.560, 0), [Vector2(0.0135, 0), Vector2(0.0215, 0.002), Vector2(0.0215, 0.038), Vector2(0.026, 0.044)], 24)
	box(k, -0.040, 0.040, 1.598, 1.606, -0.022, 0.022, 0.002)
	for s: float in SIDES:
		YardParts.bolt(k, Vector3(s * 0.031, 1.598, 0), Vector3.DOWN, 0.0055)
	for s: float in SIDES:
		var c := Vector3(s * 0.149, 1.7405, -0.0105)
		_head(k, Transform3D(Basis(Vector3.RIGHT, 0.0) * Basis(Vector3.RIGHT, -0.12), c), 0.1340, 0.0915, 0.0582, 0.0520, -0.0025)
		_yoke(k, c, 0.1340, 1.634, Vector2(1, 0) if s < 0 else Vector2(0, 1))
		k.tone = Craft.tone(Craft.RUBBER, 7)
		pipe(k, bend([c + Vector3(0.018, -0.052, 0.022), c + Vector3(0.012, -0.090, 0.034), Vector3(s * 0.075, 1.612, 0.030), Vector3(s * 0.024, 1.580, 0.028), Vector3(0.002 * s, 1.520, 0.021)], 6), 0.0038, 8)
	# Kabel hängt am Mast herunter, aufgewickelt am Haken
	k.tone = Craft.tone(Craft.RUBBER, 7)
	pipe(k, bend([Vector3(0, 1.520, 0.021), Vector3(-0.004, 1.400, 0.021), Vector3(-0.030, 1.310, 0.012), Vector3(-0.031, 1.150, 0.004), Vector3(-0.034, 0.980, 0.004), Vector3(-0.030, 0.840, 0.002)], 6), 0.0038, 8)
	k.tone = Craft.tone(Craft.CLOTH, 5)
	for y: float in [1.440, 1.200]:
		k.lathe(Vector3(0, y, 0), [Vector2(0.0140, 0), Vector2(0.0260, 0.001), Vector2(0.0260, 0.013), Vector2(0.0140, 0.014)], 20) if y > 1.3 else k.lathe(Vector3(-0.004, y, 0), [Vector2(0.0160, 0), Vector2(0.0310, 0.001), Vector2(0.0310, 0.013), Vector2(0.0160, 0.014)], 20)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	for i in 5:
		var ring := PackedVector3Array()
		var rx := 0.040 + i * 0.0015
		for j in 28:
			var a := TAU * j / 28.0
			ring.append(Vector3(-0.030 - (i % 2) * 0.007 + sin(a + i) * 0.002, 0.770 + cos(a) * (0.072 + i * 0.003), (i - 2) * 0.003 + sin(a) * rx))
		k.tube(ring, 0.0036, 7, true)
	YardParts.iron(k)
	pipe(k, bend([Vector3(-0.016, 0.838, 0), Vector3(-0.038, 0.834, 0), Vector3(-0.050, 0.840, 0), Vector3(-0.052, 0.854, 0)], 4), 0.0035, 8)


# --- Flutlichtmast ---

static func mast(k: MeshKit) -> void:
	# Rahmen aus Vierkantrohr, an den Ecken Spindelstützen mit Kurbel
	for x: float in SIDES:
		YardParts.dark(k)
		box(k, x * 0.720 - 0.030, x * 0.720 + 0.030, 0.062, 0.122, -0.419, 0.419, 0.006)
		for z: float in SIDES:
			var c := Vector3(x * 0.720, 0, z * 0.405)
			YardParts.orange(k)
			k.box(c + Vector3(0, 0.105, 0), Vector3(0.074, 0.130, 0.066), Basis(), 0.005)
			k.tone = Craft.tone(Craft.STEEL, 1)
			var pr := [Vector2(0.012, 0.018)]
			for i in 7:                                # Gewinde
				pr.append_array([Vector2(0.0150, 0.020 + i * 0.0060), Vector2(0.0125, 0.023 + i * 0.0060)])
			k.lathe(c, pr, 18)
			k.lathe(c, [Vector2(0.0140, 0.168), Vector2(0.0140, 0.215), Vector2(0, 0.216)], 18)
			YardParts.iron(k)
			k.lathe(c, [Vector2(0.026, 0.168), Vector2(0.026, 0.182), Vector2(0.014, 0.186)], 6)
			YardParts.strut(k, c + Vector3(0, 0.206, 0), c + Vector3(-x * 0.070, 0.206, 0), 0.016, 0.007, Vector3.UP, 0.002)
			k.tone = Craft.tone(Craft.SHELL, 7, 0.4)
			k.lathe(c + Vector3(-x * 0.068, 0.206, 0), [Vector2(0.007, 0), Vector2(0.0105, 0.004), Vector2(0.0115, 0.040), Vector2(0.007, 0.046), Vector2(0, 0.046)], 14)
			YardParts.rubber(k)
			k.lathe(c, [Vector2(0, 0), Vector2(0.046, 0), Vector2(0.050, 0.004), Vector2(0.050, 0.012), Vector2(0.040, 0.018), Vector2(0.018, 0.024), Vector2(0.012, 0.024)], 28)
	YardParts.dark(k)
	for z: float in [-0.150, 0.150]:                  # zwei Längsträger unter dem Aggregat
		box(k, -0.692, 0.692, 0.066, 0.118, z - 0.024, z + 0.024, 0.005)
	for x: float in SIDES:                            # Streben mit Laschen, dazu Knotenbleche
		YardParts.dark(k)
		pipe(k, [Vector3(x * 0.716, 0.128, 0), Vector3(x * 0.085, 1.080, 0)], 0.0175, 18)
		YardParts.iron(k)
		k.box(Vector3(x * 0.720, 0.140, 0), Vector3(0.056, 0.044, 0.050), Basis(), 0.004)
		YardParts.bolt(k, Vector3(x * 0.720, 0.142, -0.025), Vector3.FORWARD, 0.0100)
		YardParts.bolt(k, Vector3(x * 0.720, 0.142, 0.025), Vector3.BACK, 0.0100)
		for z: float in SIDES:
			YardParts.gusset(k, Vector3(x * 0.690, 0.092, z * 0.174), Vector3(-x * 0.090, 0, 0), Vector3(0, 0, z * 0.090), 0.004)
	_genset(k)
	# Mast: unten kräftig mit Rastlöchern, Klemme, oben schlank
	k.tone = Craft.tone(Craft.STEEL, 1, 0.3)
	box(k, -0.063, 0.063, 0.560, 3.060, -0.063, 0.063, 0.010)
	box(k, -0.040, 0.040, 3.000, 5.975, -0.040, 0.040, 0.007)
	for s: float in SIDES:
		YardParts.black(k)
		for i in 15:
			ToolParts.turned(k, Vector3(s * 0.0632, 1.36 + i * 0.105, 0), Vector3(s, 0, 0), [Vector2(0.0100, 0), Vector2(0, 0.0003)], 16)
		for i in 24:
			ToolParts.turned(k, Vector3(s * 0.0402, 3.22 + i * 0.110, 0), Vector3(s, 0, 0), [Vector2(0.0075, 0), Vector2(0, 0.0003)], 14)
	YardParts.orange(k)
	box(k, -0.074, 0.074, 1.030, 1.130, -0.074, 0.074, 0.006)
	box(k, -0.076, 0.076, 3.010, 3.120, -0.076, 0.076, 0.008)
	box(k, -0.054, 0.054, 3.110, 3.160, -0.054, 0.054, 0.006)
	for s: float in SIDES:
		for y: float in [3.035, 3.095]:
			for x: float in [-0.050, 0.050]:
				YardParts.bolt(k, Vector3(x, y, s * 0.076), Vector3(0, 0, s), 0.0080)
		for y: float in [1.052, 1.108]:
			YardParts.bolt(k, Vector3(0.045, y, s * 0.074), Vector3(0, 0, s), 0.0075)
			YardParts.bolt(k, Vector3(-0.045, y, s * 0.074), Vector3(0, 0, s), 0.0075)
	knob(k, Vector3(0, 3.065, -0.076), Vector3.FORWARD, 0.030, 0.034)
	# Seilwinde an der Rückseite, Seil nach oben zur Umlenkrolle
	YardParts.dark(k)
	for x: float in SIDES:
		ToolParts.plate(k, PackedVector2Array([Vector2(0.060, 1.180), Vector2(0.150, 1.205), Vector2(0.176, 1.250), Vector2(0.150, 1.295), Vector2(0.060, 1.320)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.046, 0, 0)), 0.003, 0.001)
		YardParts.bolt(k, Vector3(x * 0.049, 1.250, 0.128), Vector3(x, 0, 0), 0.0110)
		YardParts.dark(k)
	k.tone = Craft.tone(Craft.STEEL, 1)
	var drum := [Vector2(0.044, -0.042), Vector2(0.044, -0.038), Vector2(0.028, -0.038)]
	for i in 10:
		var y := -0.0335 + i * 0.00745
		drum.append_array([Vector2(0.0290, y - 0.0035), Vector2(0.0320, y - 0.0018), Vector2(0.0320, y + 0.0018), Vector2(0.0290, y + 0.0035)])
	drum.append_array([Vector2(0.028, 0.038), Vector2(0.044, 0.038), Vector2(0.044, 0.042)])
	ToolParts.turned(k, Vector3(0, 1.250, 0.128), Vector3.RIGHT, drum, 32)
	pipe(k, [Vector3(0, 1.262, 0.098), Vector3(0, 3.050, 0.094)], 0.0032, 8)
	ToolParts.turned(k, Vector3(0.049, 1.250, 0.128), Vector3.RIGHT, [Vector2(0, 0), Vector2(0.009, 0), Vector2(0.009, 0.040), Vector2(0, 0.040)], 14)
	YardParts.strut(k, Vector3(0.086, 1.258, 0.124), Vector3(0.086, 1.120, 0.190), 0.022, 0.007, Vector3.RIGHT, 0.002)
	k.tone = Craft.tone(Craft.SHELL, 7, 0.5)
	ToolParts.turned(k, Vector3(0.090, 1.126, 0.187), Vector3.RIGHT, [Vector2(0.007, 0), Vector2(0.0145, 0.004), Vector2(0.0165, 0.036), Vector2(0.0150, 0.072), Vector2(0.009, 0.080), Vector2(0, 0.081)], 20)
	YardParts.iron(k)
	for x: float in SIDES:
		box(k, x * 0.014 - 0.002, x * 0.014 + 0.002, 3.030, 3.100, 0.074, 0.112, 0.001)
	k.tone = Craft.tone(Craft.BRASS, 3)
	ToolParts.turned(k, Vector3(0, 3.066, 0.094), Vector3.RIGHT, [Vector2(0.004, -0.011), Vector2(0.024, -0.011), Vector2(0.017, 0.0), Vector2(0.024, 0.011), Vector2(0.004, 0.011)], 24)
	# Wendelkabel um das obere Rohr
	k.tone = Craft.tone(Craft.RUBBER, 7)
	var wire := PackedVector3Array()
	for i in 11 * 14 + 1:
		var a := TAU * i / 14.0
		wire.append(Vector3(cos(a) * 0.064, 3.170 + i * 0.0160, sin(a) * 0.064))
	k.tube(wire, 0.0055, 7)
	pipe(k, bend([wire[-1], Vector3(0.050, 5.700, 0.030), Vector3(0.048, 5.820, 0.048), Vector3(0.045, 5.900, 0.052)], 5), 0.0055, 7)
	# Querträger mit Verteilerkasten und vier Köpfen
	YardParts.dark(k)
	box(k, -0.650, 0.650, 5.972, 6.028, -0.028, 0.028, 0.005)
	for s: float in SIDES:
		YardParts.gusset(k, Vector3(s * 0.038, 5.974, 0), Vector3(s * 0.140, 0, 0), Vector3(0, -0.140, 0), 0.004)
		plastic(k, 7)
		box(k, s * 0.650 - 0.005, s * 0.650 + 0.005, 5.970, 6.030, -0.030, 0.030, 0.004)
		YardParts.dark(k)
	plastic(k, 7)
	box(k, -0.055, 0.055, 5.880, 5.965, 0.040, 0.082, 0.005)
	for s: float in SIDES:
		ToolParts.screw(k, Vector3(s * 0.046, 5.955, 0.082), Vector3.BACK, 0.0038)
		ToolParts.screw(k, Vector3(s * 0.046, 5.890, 0.082), Vector3.BACK, 0.0038)
	for x: float in [-0.4795, -0.1595, 0.1595, 0.4795]:
		var c := Vector3(x, 5.8655, -0.0500)
		_head(k, Transform3D(Basis(Vector3.RIGHT, -0.547), c), 0.1425, 0.1090, 0.0613, 0.0645, 0.0045)
		for s: float in SIDES:                        # Bügel hängt am Träger
			YardParts.iron(k)
			var xx := x + s * 0.1475
			YardParts.strut(k, Vector3(xx, 5.990, -0.004), Vector3(xx, c.y, c.z), 0.030, 0.0045, Vector3(s, 0, 0), 0.001)
			ToolParts.turned(k, Vector3(xx - s * 0.002, c.y, c.z), Vector3(s, 0, 0), [Vector2(0.022, 0), Vector2(0.022, 0.0045), Vector2(0, 0.0045)], 22)
			YardParts.bolt(k, Vector3(xx + s * 0.002, c.y, c.z), Vector3(s, 0, 0), 0.0040)
			YardParts.bolt(k, Vector3(x + s * 0.09, 5.966, 0), Vector3.DOWN, 0.0065)
		YardParts.iron(k)
		box(k, x - 0.150, x + 0.150, 5.966, 5.972, -0.016, 0.016, 0.001)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		pipe(k, bend([c + Vector3(0.018, -0.062, 0.010), c + Vector3(0.018, -0.070, 0.070), Vector3(x * 0.92, 5.900, 0.100), Vector3(x * 0.80, 5.962, 0.044), Vector3(signf(x) * 0.058, 5.950 - absf(x) * 0.05, 0.060)], 6), 0.0042, 8)


## Stromaggregat: Haube mit Türen, Kiemen, Schalttafel, Auspuff, Tankdeckel, Kranösen
static func _genset(k: MeshKit) -> void:
	YardParts.dark(k)
	box(k, -0.300, 0.300, 0.118, 0.150, -0.200, 0.200, 0.004)
	YardParts.orange(k)
	var row := func(y: float, x: float, z: float) -> Array: return [Vector3(0, y, 0), Vector3(x, 0, 0), Vector3(0, 0, z)]
	ToolParts.loft(k, [row.call(0.146, 0.0, 0.0), row.call(0.146, 0.300, 0.200), row.call(0.152, 0.306, 0.206), row.call(0.540, 0.306, 0.206), row.call(0.572, 0.298, 0.198), row.call(0.590, 0.278, 0.178), row.call(0.598, 0.240, 0.140), row.call(0.598, 0.0, 0.0)], 14.0, 64)
	for s: float in SIDES:                            # Kiemen beiderseits
		plastic(k, 7)
		box(k, s * 0.306 - 0.003, s * 0.306 + 0.003, 0.300, 0.530, -0.150, 0.150, 0.002)
		for i in 9:
			YardParts.orange(k)
			k.box(Vector3(s * 0.311, 0.322 + i * 0.0235, 0), Vector3(0.014, 0.016, 0.280), Basis(Vector3.BACK, s * 0.55), 0.002)
		YardParts.black(k)                            # Fuge der Wartungstür
		box(k, s * 0.3062 - 0.0006, s * 0.3062 + 0.0006, 0.170, 0.274, -0.150, -0.147, 0.0002)
		box(k, s * 0.3062 - 0.0006, s * 0.3062 + 0.0006, 0.170, 0.274, 0.147, 0.150, 0.0002)
		box(k, s * 0.3062 - 0.0006, s * 0.3062 + 0.0006, 0.274, 0.277, -0.150, 0.150, 0.0002)
		k.tone = Craft.tone(Craft.STEEL, 1, 0.7)
		ToolParts.turned(k, Vector3(s * 0.306, 0.222, 0.110), Vector3(s, 0, 0), [Vector2(0.016, 0), Vector2(0.016, 0.003), Vector2(0.013, 0.005), Vector2(0, 0.005)], 20)
		YardParts.iron(k)                             # Kranösen
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.030, 0.590), Vector2(0.030, 0.590), Vector2(0.022, 0.630), Vector2(0.010, 0.640), Vector2(-0.010, 0.640), Vector2(-0.022, 0.630)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(s * 0.225, 0, 0)), 0.004, 0.001)
		YardParts.black(k)
		for q: float in SIDES:
			ToolParts.turned(k, Vector3(s * 0.225 + q * 0.0042, 0.620, 0), Vector3(q, 0, 0), [Vector2(0.0095, 0), Vector2(0, 0.0002)], 16)
	# Schalttafel vorn
	plastic(k, 7)
	box(k, -0.150, 0.150, 0.320, 0.520, -0.214, -0.200, 0.004)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
	frame(k, Vector3(0, 0.420, -0.214), 0.154, 0.104, 0.008, -0.003, 0.010, 0.002)
	k.tone = Craft.tone(Craft.GLASS, 23, 1.0)
	box(k, -0.132, -0.036, 0.458, 0.506, -0.2165, -0.212, 0.002)
	glow(k, 10)
	k.box(Vector3(-0.060, 0.429, -0.216), Vector3(0.036, 0.034, 0.008), Basis(), 0.003)
	for i in 4:
		k.box(Vector3(-0.118 + i * 0.012, 0.482, -0.2168), Vector3(0.007, 0.010 + i * 0.006, 0.0008), Basis(), 0.0002)
	k.tone = Craft.tone(Craft.LACQUER, 17)
	ToolParts.turned(k, Vector3(-0.112, 0.429, -0.214), Vector3.FORWARD, [Vector2(0.020, 0), Vector2(0.020, 0.003), Vector2(0, 0.003)], 24)
	plastic(k, 19)                                    # Notaus
	ToolParts.turned(k, Vector3(-0.112, 0.429, -0.217), Vector3.FORWARD, [Vector2(0.008, 0), Vector2(0.008, 0.008), Vector2(0.0145, 0.010), Vector2(0.0145, 0.016), Vector2(0.011, 0.019), Vector2(0, 0.020)], 24)
	for i in 2:                                       # Zeigerinstrumente
		var c := Vector3(0.018 + i * 0.062, 0.480, -0.214)
		k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
		ToolParts.turned(k, c, Vector3.FORWARD, [Vector2(0.024, 0), Vector2(0.024, 0.005), Vector2(0.021, 0.007), Vector2(0.020, 0.003)], 28)
		k.tone = Craft.tone(Craft.BONE, 9)
		ToolParts.turned(k, c, Vector3.FORWARD, [Vector2(0.0205, 0.003), Vector2(0, 0.003)], 28)
		k.tone = Craft.tone(Craft.LACQUER, 19)
		var a := 0.6 - i * 1.3
		k.box(c + Vector3(sin(a) * 0.006, cos(a) * 0.006, -0.0038), Vector3(0.0014, 0.0180, 0.0008), Basis(Vector3.BACK, -a), 0.0002)
		YardParts.black(k)
		for j in 7:
			var b := lerpf(-1.9, 1.9, j / 6.0)
			k.box(c + Vector3(sin(b) * 0.0165, cos(b) * 0.0165, -0.0034), Vector3(0.0010, 0.0040, 0.0006), Basis(Vector3.BACK, -b), 0.0001)
	for i in 3:                                       # Steckdosen mit Klappdeckel
		var c := Vector3(-0.100 + i * 0.058, 0.360, -0.214)
		plastic(k, [4, 4, 19][i])
		k.box(c + Vector3(0, 0, -0.004), Vector3(0.046, 0.050, 0.010), Basis(), 0.004)
		ToolParts.turned(k, c + Vector3(0, -0.003, -0.008), Vector3.FORWARD, [Vector2(0.019, 0), Vector2(0.019, 0.010), Vector2(0.016, 0.013), Vector2(0, 0.013)], 24)
		plastic(k, 7)
		k.box(c + Vector3(0, 0.022, -0.012), Vector3(0.030, 0.006, 0.010), Basis(), 0.002)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.8)            # Drehschalter und Schlüssel
	ToolParts.turned(k, Vector3(0.108, 0.362, -0.214), Vector3.FORWARD, [Vector2(0.012, 0), Vector2(0.012, 0.004), Vector2(0.009, 0.006), Vector2(0, 0.006)], 20)
	k.box(Vector3(0.108, 0.362, -0.228), Vector3(0.003, 0.018, 0.018), Basis(), 0.001)
	knob(k, Vector3(0.076, 0.412, -0.214), Vector3.FORWARD, 0.013, 0.014)
	# Haube: Lüftergitter, Auspuff mit Klappe, Tankdeckel
	YardParts.black(k)
	k.lathe(Vector3(-0.170, 0.5985, 0.0), [Vector2(0.070, 0), Vector2(0, 0.0008)], 36)
	YardParts.iron(k)
	for r: float in [0.016, 0.030, 0.044, 0.058, 0.070]:
		k.ring(Vector3(-0.170, 0.6010, 0), r, 0.0020, 28)
	for i in 4:
		var a := PI * i / 4.0
		pipe(k, [Vector3(-0.170 - cos(a) * 0.071, 0.6030, -sin(a) * 0.071), Vector3(-0.170 + cos(a) * 0.071, 0.6030, sin(a) * 0.071)], 0.0020, 6)
	k.lathe(Vector3(0.165, 0.594, 0.090), [Vector2(0.034, 0), Vector2(0.034, 0.008), Vector2(0.020, 0.012), Vector2(0.020, 0.110), Vector2(0.0175, 0.112), Vector2(0.0165, 0.080), Vector2(0, 0.080)], 24)
	k.box(Vector3(0.158, 0.716, 0.090), Vector3(0.052, 0.004, 0.044), Basis(Vector3.BACK, 0.45), 0.001)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
	k.lathe(Vector3(0.165, 0.594, -0.080), [Vector2(0.036, 0), Vector2(0.036, 0.005), Vector2(0.030, 0.006)], 28)
	knob(k, Vector3(0.165, 0.599, -0.080), Vector3.UP, 0.034, 0.022)


# --- Aufzug ---

static func lift_frame(k: MeshKit) -> void:
	for x: float in SIDES:
		# Pfosten als offenes C, die Öffnung hinten mit Querstegen
		YardParts.dark(k)
		var x0 := minf(x * 0.568, x * 0.634)
		var x1 := maxf(x * 0.568, x * 0.634)
		box(k, x0, x1, 0.0, 3.198, -0.388, -0.374, 0.004)
		for q: float in [x * 0.573, x * 0.629]:
			box(k, q - 0.005, q + 0.005, 0.0, 3.198, -0.468, -0.380, 0.003)
		for i in 9:
			box(k, x0 + 0.006, x1 - 0.006, 0.130 + i * 0.360, 0.180 + i * 0.360, -0.464, -0.458, 0.001)
		YardParts.slots(k, Vector3(x * 0.6344, 0.12, -0.424), Vector3(x * 0.6344, 3.12, -0.424), 30, 0.040, 0.014, Vector3(x, 0, 0))
		# Fuß, verschwindet zusammen mit der Bodenplatte
		YardParts.iron(k)
		box(k, x * 0.598 - 0.052, x * 0.598 + 0.052, 0.0, 0.030, -0.500, -0.340, 0.003)
		# Kopfplatte zum Aufsetzen des nächsten Rahmens
		box(k, x * 0.601 - 0.037, x * 0.601 + 0.037, 3.176, 3.196, -0.478, -0.366, 0.003)
		for z: float in [-0.372, -0.470]:
			box(k, x * 0.601 - 0.024, x * 0.601 + 0.024, 3.070, 3.196, z - 0.003, z + 0.003, 0.001)
			for q: Vector2 in [Vector2(-0.014, 3.090), Vector2(0.014, 3.090), Vector2(-0.014, 3.150), Vector2(0.014, 3.150)]:
				YardParts.bolt(k, Vector3(x * 0.601 + q.x, q.y, z + (0.003 if z > -0.4 else -0.003)), Vector3(0, 0, 1.0 if z > -0.4 else -1.0), 0.0060)
			YardParts.iron(k)
		# Laufschiene auf Klemmen, links daneben die Zahnstange
		k.tone = Craft.tone(Craft.STEEL, 1, 0.7)
		box(k, minf(x * 0.557, x * 0.562), maxf(x * 0.557, x * 0.562), 0.0, 3.196, -0.437, -0.403, 0.001)
		box(k, minf(x * 0.562, x * 0.569), maxf(x * 0.562, x * 0.569), 0.0, 3.196, -0.425, -0.415, 0.001)
		for i in 7:
			var y := 0.240 + i * 0.450
			for z: float in [-0.446, -0.394]:
				YardParts.iron(k)
				box(k, minf(x * 0.560, x * 0.569), maxf(x * 0.560, x * 0.569), y - 0.018, y + 0.018, z - 0.010, z + 0.010, 0.0015)
				YardParts.bolt(k, Vector3(x * 0.560, y, z), Vector3(-x, 0, 0), 0.0050)
		# Warnstreifen: oranges Blech mit schwarzen Schrägen
		for y: float in [0.090, 0.990, 1.890, 2.790]:
			YardParts.orange(k)
			box(k, x * 0.601 - 0.0355, x * 0.601 + 0.0355, y, y + 0.220, -0.3745, -0.3700, 0.001)
			YardParts.black(k)
			for i in 3:
				ToolParts.plate(k, PackedVector2Array([Vector2(-0.0350, 0.020 + i * 0.070), Vector2(0.0350, 0.055 + i * 0.070), Vector2(0.0350, 0.085 + i * 0.070), Vector2(-0.0350, 0.050 + i * 0.070)]), Transform3D(Basis(), Vector3(x * 0.601, y, -0.3700)), 0.0007, 0.0002)
	k.tone = Craft.tone(Craft.STEEL, 1)
	box(k, -0.569, -0.563, 0.050, 3.190, -0.392, -0.376, 0.001)
	for i in 104:
		var y := 0.062 + i * 0.030
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.563, y - 0.0095), Vector2(-0.5555, y - 0.0040), Vector2(-0.5555, y + 0.0040), Vector2(-0.563, y + 0.0095)]), Transform3D(Basis(), Vector3(0, 0, -0.384)), 0.0075, 0.0)
	# Riegel liegen hinter dem Gitter, dort kommt die Plattform nicht hin
	for y: float in [0.080, 1.600, 3.110]:
		YardParts.dark(k)
		box(k, -0.568, 0.568, y - 0.032, y + 0.032, -0.486, -0.438, 0.004)
		for x: float in SIDES:
			for z: float in SIDES:
				YardParts.bolt(k, Vector3(x * 0.540, y + z * 0.018, -0.486), Vector3.FORWARD, 0.0070)
		YardParts.dark(k)
	for s: float in SIDES:                            # Auskreuzung hinten
		YardParts.iron(k)
		for q: Array in [[0.110, 1.570], [1.630, 3.080]]:
			YardParts.strut(k, Vector3(-0.530 * s, q[0], -0.4750 - s * 0.003), Vector3(0.530 * s, q[1], -0.4750 - s * 0.003), 0.026, 0.004, Vector3.BACK, 0.001)
	_lift_foot(k)
	_lift_motor(k)
	_lift_buttons(k, 1.149)
	_lift_buttons(k, 2.749)
	# Kabelrohr am Pfosten zu beiden Tastern
	k.tone = Craft.tone(Craft.RUBBER, 7)
	pipe(k, [Vector3(0.640, 0.060, -0.392), Vector3(0.640, 3.180, -0.392)], 0.0075, 12)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
	for i in 8:
		var y := 0.200 + i * 0.400
		k.lathe(Vector3(0.640, y, -0.392), [Vector2(0.0075, 0), Vector2(0.0095, 0.001), Vector2(0.0095, 0.017), Vector2(0.0075, 0.018)], 14)
		box(k, 0.632, 0.636, y, y + 0.018, -0.414, -0.392, 0.001)


## Alles unter 4,5 cm, siehe Gear._lift_frame
static func _lift_foot(k: MeshKit) -> void:
	YardParts.dark(k)
	for s: float in SIDES:
		box(k, -0.600, 0.600, 0.0, 0.034, s * 0.550 - 0.019, s * 0.550 + 0.019, 0.004)
		box(k, s * 0.580 - 0.019, s * 0.580 + 0.019, 0.0, 0.034, -0.532, 0.532, 0.004)
	box(k, -0.562, 0.562, 0.0, 0.026, -0.532, 0.532, 0.001)
	for i in 4:
		YardParts.iron(k)
		box(k, -0.560, 0.560, 0.024, 0.033, -0.330 + i * 0.220 - 0.020, -0.330 + i * 0.220 + 0.020, 0.002)
	for x: float in SIDES:
		YardParts.rubber(k)
		for z: float in SIDES:                        # Puffer für die Plattform
			k.lathe(Vector3(x * 0.420, 0.024, z * 0.420), [Vector2(0.040, 0), Vector2(0.040, 0.008), Vector2(0.032, 0.014), Vector2(0, 0.014)], 24)
		k.tone = Craft.tone(Craft.STEEL, 1)
		for z: float in [-0.54, -0.18, 0.18, 0.54]:
			ToolParts.turned(k, Vector3(x * 0.581, 0.034, z), Vector3.UP, [Vector2(0.0120, 0), Vector2(0.0120, 0.0015), Vector2(0.0080, 0.0020), Vector2(0.0080, 0.0070), Vector2(0, 0.0075)], 6)
	YardParts.black(k)                                # Warnkante vorn
	for i in 12:
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.560 + i * 0.096, 0.005), Vector2(-0.515 + i * 0.096, 0.005), Vector2(-0.497 + i * 0.096, 0.029), Vector2(-0.542 + i * 0.096, 0.029)]), Transform3D(Basis(), Vector3(0, 0, 0.5692)), 0.0006, 0.0002)


## Winde oben in der Mitte: alles höher als 2,79 m und schmaler als 32 cm, siehe Gear._lift_frame
static func _lift_motor(k: MeshKit) -> void:
	YardParts.dark(k)
	box(k, -0.156, 0.156, 3.020, 3.034, -0.486, -0.372, 0.003)
	for x: float in [-0.120, 0.120]:                  # Laschen hinauf zum Riegel
		box(k, x - 0.024, x + 0.024, 3.028, 3.128, -0.437, -0.431, 0.002)
		YardParts.bolt(k, Vector3(x, 3.110, -0.431), Vector3.BACK, 0.0070)
		YardParts.dark(k)
	for x: float in [-0.150, 0.030]:
		box(k, x - 0.005, x + 0.005, 2.800, 3.024, -0.470, -0.372, 0.002)
	# Trommel mit aufgelegtem Seil
	k.tone = Craft.tone(Craft.STEEL, 1, 0.3)
	var drum := [Vector2(0.052, -0.088), Vector2(0.052, -0.082), Vector2(0.036, -0.082)]
	for i in 17:
		var y := -0.0768 + i * 0.0096
		drum.append_array([Vector2(0.0370, y - 0.0046), Vector2(0.0412, y - 0.0020), Vector2(0.0412, y + 0.0020), Vector2(0.0370, y + 0.0046)])
	drum.append_array([Vector2(0.036, 0.082), Vector2(0.052, 0.082), Vector2(0.052, 0.088)])
	ToolParts.turned(k, Vector3(-0.060, 2.860, -0.420), Vector3.RIGHT, drum, 32)
	# Getriebe und Motor mit Kühlrippen
	YardParts.orange(k)
	box(k, 0.032, 0.082, 2.800, 3.012, -0.478, -0.362, 0.010)
	for q: Vector2 in [Vector2(2.815, -0.464), Vector2(2.815, -0.376), Vector2(2.997, -0.464), Vector2(2.997, -0.376)]:
		YardParts.bolt(k, Vector3(0.082, q.x, q.y), Vector3.RIGHT, 0.0055)
	YardParts.orange(k)
	ToolParts.turned(k, Vector3(0.080, 2.945, -0.420), Vector3.LEFT, [Vector2(0.044, 0.048), Vector2(0.046, 0.060), Vector2(0.046, 0.190), Vector2(0.044, 0.192), Vector2(0, 0.192)], 32)
	for i in 20:
		var a := TAU * i / 20.0
		k.box(Vector3(-0.045, 2.945 + sin(a) * 0.049, -0.420 + cos(a) * 0.049), Vector3(0.112, 0.010, 0.0032), Basis(Vector3.RIGHT, -a + PI * 0.5), 0.0008)
	plastic(k, 7)                                     # Lüfterhaube
	ToolParts.turned(k, Vector3(-0.106, 2.945, -0.420), Vector3.LEFT, [Vector2(0.052, 0), Vector2(0.054, 0.004), Vector2(0.054, 0.028), Vector2(0.046, 0.036), Vector2(0, 0.036)], 32)
	box(k, -0.080, 0.010, 2.986, 3.018, -0.400, -0.358, 0.004)
	k.tone = Craft.tone(Craft.BONE, 9)
	box(k, -0.068, -0.002, 2.992, 3.012, -0.3585, -0.3572, 0.0003)
	YardParts.black(k)
	for i in 3:
		box(k, -0.062, -0.020 + (i % 2) * 0.010, 3.0065 - i * 0.0055, 3.0085 - i * 0.0055, -0.3574, -0.3567, 0.0001)
	ToolParts.turned(k, Vector3(0.082, 2.860, -0.420), Vector3.RIGHT, [Vector2(0.026, 0), Vector2(0.026, 0.006), Vector2(0.018, 0.010), Vector2(0, 0.010)], 24)


## Tasterkasten am rechten Pfosten: auf, ab, Notaus. y: Mitte
static func _lift_buttons(k: MeshKit, y: float) -> void:
	const X := 0.600
	YardParts.iron(k)
	box(k, X - 0.050, X + 0.050, y - 0.100, y + 0.100, -0.375, -0.366, 0.002)
	plastic(k, 5)
	box(k, X - 0.064, X + 0.064, y - 0.109, y + 0.109, -0.368, -0.322, 0.010)
	box(k, X - 0.061, X + 0.061, y - 0.106, y + 0.106, -0.318, -0.310, 0.006)
	YardParts.rubber(k)
	box(k, X - 0.060, X + 0.060, y - 0.105, y + 0.105, -0.323, -0.317, 0.001)
	plastic(k, 7)
	box(k, X - 0.048, X + 0.048, y - 0.092, y + 0.092, -0.3115, -0.3075, 0.002)
	for q: Vector2 in [Vector2(-0.054, 0.099), Vector2(0.054, 0.099), Vector2(-0.054, -0.099), Vector2(0.054, -0.099)]:
		ToolParts.screw(k, Vector3(X + q.x, y + q.y, -0.310), Vector3.BACK, 0.0040)
	for i in 2:
		var c := Vector3(X, y + (0.050 if i == 0 else -0.008), -0.3075)
		k.tone = Craft.tone(Craft.STEEL, 1, 0.7)
		ToolParts.turned(k, c, Vector3.BACK, [Vector2(0.0260, 0), Vector2(0.0260, 0.005), Vector2(0.0235, 0.008), Vector2(0.0215, 0.008), Vector2(0.0210, 0.002)], 32)
		glow(k, 10 if i == 0 else 13)
		ToolParts.turned(k, c, Vector3.BACK, [Vector2(0.0205, 0.0), Vector2(0.0205, 0.0085), Vector2(0.0185, 0.0105), Vector2(0, 0.0108)], 32)
		YardParts.black(k)                            # Pfeil
		var s := 1.0 if i == 0 else -1.0
		ToolParts.plate(k, PackedVector2Array([Vector2(0, 0.0115 * s), Vector2(0.0110, 0.0005 * s), Vector2(0.0040, 0.0005 * s), Vector2(0.0040, -0.0100 * s), Vector2(-0.0040, -0.0100 * s), Vector2(-0.0040, 0.0005 * s), Vector2(-0.0110, 0.0005 * s)]), Transform3D(Basis(), c + Vector3(0, 0, 0.0108)), 0.0006, 0.0002)
	k.tone = Craft.tone(Craft.LACQUER, 17)              # Notaus auf gelbem Grund
	ToolParts.turned(k, Vector3(X, y - 0.063, -0.3075), Vector3.BACK, [Vector2(0.0230, 0), Vector2(0.0230, 0.0020), Vector2(0, 0.0022)], 28)
	plastic(k, 19)
	ToolParts.turned(k, Vector3(X, y - 0.063, -0.3055), Vector3.BACK, [Vector2(0.009, 0), Vector2(0.009, 0.006), Vector2(0.0165, 0.008), Vector2(0.0170, 0.013), Vector2(0.0130, 0.0165), Vector2(0, 0.0175)], 28)
	YardParts.rubber(k)
	ToolParts.turned(k, Vector3(X + 0.034, y - 0.108, -0.345), Vector3.DOWN, [Vector2(0.011, 0), Vector2(0.011, 0.008), Vector2(0.008, 0.012), Vector2(0.007, 0.024), Vector2(0, 0.024)], 14)
	pipe(k, bend([Vector3(X + 0.034, y - 0.128, -0.345), Vector3(X + 0.037, y - 0.150, -0.352), Vector3(X + 0.040, y - 0.176, -0.380), Vector3(X + 0.040, y - 0.200, -0.392)], 5), 0.0055, 10)


const DECK := Vector2(-0.762, 0.490)     ## Plattform von hinten bis vorn, in echter Tiefe (Gear.LIFT_MORE steckt schon drin)

static func lift_deck(k: MeshKit) -> void:
	# Rahmen und Unterzüge
	YardParts.dark(k)
	for x: float in SIDES:
		box(k, x * 0.525 - 0.018, x * 0.525 + 0.018, -0.039, 0.016, DECK.x, DECK.y, 0.004)
	for z: float in [DECK.x + 0.016, DECK.y - 0.016]:
		box(k, -0.508, 0.508, -0.039, 0.016, z - 0.016, z + 0.016, 0.004)
	YardParts.iron(k)
	for i in 5:
		var z := lerpf(DECK.x, DECK.y, (i + 1) / 6.0)
		box(k, -0.508, 0.508, -0.030, 0.010, z - 0.012, z + 0.012, 0.002)
	# Riffelblech: gekreuzte Stege, dazwischen Schrauben
	YardParts.dark(k)
	box(k, -0.508, 0.508, 0.010, 0.024, DECK.x + 0.004, DECK.y - 0.044, 0.002)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.45)
	for i in 17:
		for j in 20:
			var c := Vector3(-0.480 + i * 0.060, 0.0245, DECK.x + 0.036 + j * 0.0600)
			if absf(c.x) > 0.478 and j in [0, 19]:
				continue
			k.box(c, Vector3(0.034, 0.0055, 0.0085), Basis(Vector3.UP, PI * 0.25 if (i + j) % 2 else -PI * 0.25), 0.0025)
	for x: float in [-0.490, 0.0, 0.490]:
		for z: float in [DECK.x + 0.022, -0.136, DECK.y - 0.062]:
			ToolParts.screw(k, Vector3(x, 0.0245, z), Vector3.UP, 0.0075)
	# Schwellenprofil vorn mit Warnstreifen, seitlich Schrammborde
	k.tone = Craft.tone(Craft.RUBBER, 7)
	for i in 4:
		box(k, -0.508, 0.508, 0.020, 0.0275, DECK.y - 0.040 + i * 0.0095, DECK.y - 0.0345 + i * 0.0095, 0.001)
	YardParts.orange(k)
	box(k, -0.508, 0.508, -0.036, 0.018, DECK.y - 0.003, DECK.y + 0.0015, 0.001)
	YardParts.black(k)
	for i in 11:
		var x := -0.495 + i * 0.0925
		ToolParts.plate(k, PackedVector2Array([Vector2(x, -0.034), Vector2(x + 0.042, -0.034), Vector2(x + 0.066, 0.016), Vector2(x + 0.024, 0.016)]), Transform3D(Basis(), Vector3(0, 0, DECK.y + 0.0016)), 0.0006, 0.0002)
	for x: float in SIDES:
		YardParts.orange(k)
		box(k, x * 0.529 - 0.0195, x * 0.529 + 0.0195, 0.012, 0.039, DECK.x + 0.090, DECK.y + 0.001, 0.007)
		for i in 5:
			ToolParts.screw(k, Vector3(x * 0.529, 0.039, lerpf(DECK.x + 0.18, DECK.y - 0.08, i / 4.0)), Vector3.UP, 0.0050)
		# Führungsschuh mit Rollen auf der Schiene
		var zc := -0.780
		YardParts.iron(k)
		ToolParts.plate(k, PackedVector2Array([Vector2(-0.034, -0.030), Vector2(0.150, -0.030), Vector2(0.150, 0.014), Vector2(0.040, 0.060), Vector2(0.040, 0.172), Vector2(-0.034, 0.172)]), Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x * 0.523, 0, zc)), 0.0045, 0.0015)
		for y: float in [0.030, 0.140]:
			for z: float in SIDES:
				k.tone = Craft.tone(Craft.RUBBER, 7)
				ToolParts.turned(k, Vector3(x * 0.545, y, zc + z * 0.0275), Vector3(x, 0, 0), [Vector2(0.004, -0.007), Vector2(0.0085, -0.007), Vector2(0.0100, -0.005), Vector2(0.0100, 0.005), Vector2(0.0085, 0.007), Vector2(0.004, 0.007)], 20)
				YardParts.bolt(k, Vector3(x * 0.5185, y, zc + z * 0.0270), Vector3(-x, 0, 0), 0.0055)
				k.tone = Craft.tone(Craft.STEEL, 1)
				ToolParts.turned(k, Vector3(x * 0.527, y, zc + z * 0.0275), Vector3(x, 0, 0), [Vector2(0.0045, 0), Vector2(0.0045, 0.026), Vector2(0, 0.026)], 10)
		for z: float in [-0.700, -0.660]:
			YardParts.bolt(k, Vector3(x * 0.5185, 0.032 if z < -0.68 else 0.0, z), Vector3(-x, 0, 0), 0.0060)
