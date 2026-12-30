class_name BenchParts
extends RefCounted
## Die fünf Stufen der Werkbank aus Geometrie. Maße wie in scripts/bench.gd: vorn ist -z, Arbeitsfläche bei TOP.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd).

const TOP := Bench.TOP


# --- Stufe 1: Klapptisch ---

static func trestles(k: MeshKit) -> void:
	for i in 6:
		k.tone = Craft.tone(Craft.WOOD, 21)
		k.box(Vector3(0.004 * sin(i * 2.3), 0.904, -0.3085 + i * 0.1234), Vector3(2.196, 0.0405, 0.1205), Basis(), 0.004, Vector2(i * 0.37, i * 0.83))
		for x: float in [-0.75, 0.75]:
			for s: float in [-0.032, 0.032]:
				ToolParts.screw(k, Vector3(x, 0.9238, -0.3085 + i * 0.1234 + s), Vector3.UP, 0.0050)
	for m: float in [-0.75, 0.75]:
		YardParts.orange(k)
		YardParts.box(k, m - 0.036, m + 0.036, 0.838, 0.8835, -0.372, 0.372, 0.004)
		k.tone = Craft.tone(Craft.SHELL, 7)
		for s: float in [-1.0, 1.0]:
			YardParts.box(k, m - 0.039, m + 0.039, 0.834, 0.886, s * 0.374 - 0.006, s * 0.374 + 0.006, 0.004)
		for z: float in [-0.318, 0.318]:
			for s: float in [-1.0, 1.0]:              # Beine als U-Profil, unten schmaler
				var a := Vector3(m + s * 0.022, 0.862, z)
				var b := Vector3(m + s * 0.198, 0.020, z)
				var d := (b - a).normalized()
				var u := d.cross(Vector3.BACK)
				YardParts.orange(k)
				ToolParts.loft(k, [[a, u * 0.020, Vector3(0, 0, 0.031)], [a.lerp(b, 0.5), u * 0.018, Vector3(0, 0, 0.027)], [b, u * 0.015, Vector3(0, 0, 0.021)]], 7.0, 20)
				YardParts.black(k)                    # Rinne außen
				for side: float in [-1.0, 1.0]:
					YardParts.strut(k, a.lerp(b, 0.10) + u * side * 0.0185, a.lerp(b, 0.94) + u * side * 0.0152, 0.026, 0.004, u * side, 0.001)
				YardParts.rubber(k)
				k.box(b + Vector3(0, -0.004, 0), Vector3(0.054, 0.032, 0.056), Basis(), 0.006)
				for i in 3:
					k.box(b + Vector3(0, -0.012 + i * 0.008, 0), Vector3(0.058, 0.003, 0.060), Basis(), 0.001)
			for side: float in [-1.0, 1.0]:           # Gelenkblech
				YardParts.iron(k)
				ToolParts.plate(k, PackedVector2Array([Vector2(m - 0.052, 0.775), Vector2(m + 0.052, 0.775), Vector2(m + 0.040, 0.862), Vector2(m - 0.040, 0.862)]), Transform3D(Basis(), Vector3(0, 0, z + side * 0.034)), 0.0020, 0.0008)
				for s: float in [-1.0, 1.0]:
					YardParts.bolt(k, Vector3(m + s * 0.031, 0.800, z + side * 0.036), Vector3(0, 0, side), 0.0058)
		for s: float in [-1.0, 1.0]:                  # Querrohr und Ablageblech
			k.tone = Craft.tone(Craft.STEEL, 1)
			k.tube(PackedVector3Array([Vector3(m + s * 0.130, 0.360, -0.340), Vector3(m + s * 0.130, 0.360, 0.340)]), 0.0120, 14)
			k.tone = Craft.tone(Craft.SHELL, 7)
			for z: float in [-0.346, 0.346]:
				ToolParts.turned(k, Vector3(m + s * 0.130, 0.360, z), Vector3(0, 0, signf(z)), [Vector2(0.0145, -0.012), Vector2(0.0145, 0.003), Vector2(0.010, 0.006), Vector2(0, 0.006)], 16)
		k.tone = Craft.tone(Craft.STEEL, 1)            # Spreizkette
		for z: float in [-0.318, 0.318]:
			for i in 14:
				var t := (i + 0.5) / 14
				k.box(Vector3(m + lerpf(-0.10, 0.10, t), 0.520 - 0.030 * sin(t * PI), z), Vector3(0.0130, 0.0060 if i % 2 else 0.0022, 0.0022 if i % 2 else 0.0060), Basis(Vector3.BACK, (t - 0.5) * 0.4 * (1 if t > 0.5 else 1)), 0.0008)
	_worklight(k)
	# Kiste mit Nägeln, Zollstock und Bleistift liegen herum
	k.tone = Craft.tone(Craft.LACQUER, 17)
	for i in 5:
		k.box(Vector3(-0.02 + 0.0035 * (i % 2), 0.9262 + i * 0.0029, -0.285), Vector3(0.232, 0.0026, 0.016), Basis(Vector3.UP, 0.16), 0.0006)
	k.tone = Craft.tone(Craft.LACQUER, 19)
	ToolParts.turned(k, Vector3(0.245, 0.9285, -0.300), Vector3(1, 0, 0.25), [Vector2(0, -0.088), Vector2(0.0040, -0.088), Vector2(0.0040, 0.070)], 6)
	k.tone = Craft.tone(Craft.WOOD, 21)
	ToolParts.turned(k, Vector3(0.245, 0.9285, -0.300), Vector3(1, 0, 0.25), [Vector2(0.0040, 0.070), Vector2(0.0012, 0.084)], 6)
	YardParts.black(k)
	ToolParts.turned(k, Vector3(0.245, 0.9285, -0.300), Vector3(1, 0, 0.25), [Vector2(0.0012, 0.084), Vector2(0, 0.089)], 6)


## Baustrahler um das Leuchtfeld der ersten Stufe (x 0.80..0.92, y 0.949..1.019, z 0.13)
static func _worklight(k: MeshKit) -> void:
	var c := Vector3(0.860, 0.984, 0)
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(c + Vector3(0, 0, 0.158), Vector3(0.150, 0.100, 0.040), Basis(), 0.006)
	k.tone = Craft.tone(Craft.SHELL, 5)
	for q: Array in [[Vector3(0, 0.046, 0.134), Vector3(0.156, 0.016, 0.026)], [Vector3(0, -0.046, 0.134), Vector3(0.156, 0.016, 0.026)], [Vector3(-0.070, 0, 0.134), Vector3(0.016, 0.106, 0.026)], [Vector3(0.070, 0, 0.134), Vector3(0.016, 0.106, 0.026)]]:
		k.box(c + q[0], q[1], Basis(), 0.004)
	for x: float in [-0.070, 0.070]:
		for y: float in [-0.046, 0.046]:
			ToolParts.screw(k, c + Vector3(x, y, 0.121), Vector3.FORWARD, 0.0032)
	YardParts.iron(k)
	for i in 9:                                       # Kühlrippen
		k.box(c + Vector3((i - 4) * 0.0155, 0, 0.190), Vector3(0.0040, 0.088, 0.034), Basis(), 0.001)
	k.tone = Craft.tone(Craft.STEEL, 1)               # Drahtgitter
	for i in 5:
		k.tube(PackedVector3Array([c + Vector3((i - 2) * 0.026, -0.040, 0.122), c + Vector3((i - 2) * 0.026, 0.040, 0.122)]), 0.0014, 6)
	k.tone = Craft.tone(Craft.SHELL, 5)               # Bügel als Griff und Standfuß
	k.tube(PackedVector3Array([c + Vector3(-0.088, 0.010, 0.170), c + Vector3(-0.088, 0.120, 0.180), c + Vector3(-0.074, 0.146, 0.180), c + Vector3(0.074, 0.146, 0.180), c + Vector3(0.088, 0.120, 0.180), c + Vector3(0.088, 0.010, 0.170)]), 0.0075, 12)
	k.tone = Craft.tone(Craft.RUBBER, 7, 0.5)
	k.tube(PackedVector3Array([c + Vector3(-0.050, 0.146, 0.180), c + Vector3(0.050, 0.146, 0.180)]), 0.0110, 14)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, c + Vector3(s * 0.076, 0.010, 0.170), Vector3(s, 0, 0), [Vector2(0.0150, 0), Vector2(0.0150, 0.020), Vector2(0.0125, 0.026), Vector2(0, 0.026)], 10)
		YardParts.rubber(k)
		k.box(c + Vector3(s * 0.050, -0.0545, 0.165), Vector3(0.020, 0.010, 0.080), Basis(), 0.003)


# --- Stufe 2: Stahlwerkbank ---

static func steel(k: MeshKit, front: int) -> void:
	# Platte aus verleimten Stäben, je drei Stücke versetzt
	for i in 13:
		var z := -0.396 + i * 0.066
		var cut := [-1.099, -0.62 + 0.55 * absf(sin(i * 2.1)), 0.30 + 0.52 * absf(sin(i * 1.3 + 1.0)), 1.099]
		for j in 3:
			k.tone = Craft.tone(Craft.WOOD, 21)
			YardParts.box(k, cut[j] + 0.0002, cut[j + 1] - 0.0002, 0.8705, 0.9250, z - 0.0329, z + 0.0329, 0.0010)
	YardParts.dark(k)
	YardParts.box(k, -1.068, 1.068, 0.852, 0.871, -0.398, 0.398, 0.002)
	YardParts.box(k, -1.068, 1.068, 0.830, 0.854, -0.380, 0.380, 0.002)
	for s: float in [-1.0, 1.0]:                      # Stahlecken an der Platte
		YardParts.iron(k)
		YardParts.box(k, s * 1.1005 - 0.0015, s * 1.1005 + 0.0015, 0.872, 0.923, -0.431, -0.375, 0.0006)
		YardParts.box(k, minf(s * 1.046, s * 1.102), maxf(s * 1.046, s * 1.102), 0.872, 0.923, -0.4315, -0.4285, 0.0006)
		ToolParts.screw(k, Vector3(s * 1.102, 0.898, -0.400), Vector3(s, 0, 0), 0.0045)
		ToolParts.screw(k, Vector3(s * 1.075, 0.898, -0.4315), Vector3.FORWARD, 0.0045)
	for m: float in [-0.770, 0.770]:
		YardParts.dark(k)
		YardParts.box(k, m - 0.278, m + 0.278, 0.130, 0.852, -0.338, 0.374, 0.004)
		YardParts.box(k, m - 0.282, m + 0.282, 0.112, 0.150, -0.346, 0.378, 0.004)
		for s: float in [-1.0, 1.0]:                  # Seitenwand: Rahmen, Kiemen, Lochreihe
			var x := m + s * 0.279
			YardParts.dark(k)
			YardParts.box(k, x - 0.005, x + 0.005, 0.120, 0.848, -0.344, -0.312, 0.002)
			YardParts.box(k, x - 0.005, x + 0.005, 0.120, 0.848, 0.344, 0.376, 0.002)
			YardParts.box(k, x - 0.005, x + 0.005, 0.816, 0.848, -0.32, 0.35, 0.002)
			YardParts.box(k, x - 0.005, x + 0.005, 0.150, 0.180, -0.32, 0.35, 0.002)
			for i in 6:
				k.box(Vector3(x, 0.700 + i * 0.018, 0.015), Vector3(0.011, 0.011, 0.26), Basis(Vector3.BACK, -s * 0.5), 0.002)
			for y: float in [0.165, 0.832]:
				for z: float in [-0.328, 0.360]:
					ToolParts.screw(k, Vector3(x + s * 0.005, y, z), Vector3(s, 0, 0), 0.0046)
			for z: float in [-0.270, 0.300]:
				YardParts.caster(k, Vector3(m + s * 0.200, 0.114, z), 0.044, [0.4, -0.7, 2.4, -2.2][int(m > 0.0) * 2 + int(z > 0.0)] * s)
	for q: Array in [[-1.032, -0.508, 0.720, 0.840, true], [-1.032, -0.508, 0.590, 0.708, false], [-1.032, -0.508, 0.401, 0.578, false], [-1.032, -0.508, 0.161, 0.389, false], [0.508, 1.032, 0.720, 0.840, true], [0.508, 1.032, 0.450, 0.708, false], [0.508, 1.032, 0.161, 0.438, false]]:
		YardParts.drawer(k, q[0], q[1], q[2], q[3], -0.362, front, q[4])
	# Ablage aus Streckgitter auf Rahmen, darauf zwei Werkzeugkisten
	YardParts.dark(k)
	for z: float in [-0.250, 0.350]:
		YardParts.box(k, -0.495, 0.495, 0.282, 0.312, z - 0.012, z + 0.012, 0.003)
	for i in 25:
		YardParts.box(k, -0.482 + i * 0.040, -0.472 + i * 0.040, 0.298, 0.309, -0.245, 0.345, 0.001)
	YardParts.box(k, -0.500, 0.500, 0.195, 0.245, 0.276, 0.324, 0.004)
	crate(k, Vector3(-0.220, 0.311, 0.020), Vector3(0.400, 0.234, 0.420), 4)
	crate(k, Vector3(0.220, 0.311, 0.040), Vector3(0.360, 0.174, 0.400), 4)
	_wall(k)
	_vise(k)
	for i in 5:
		wrench(k, Vector3([0.359, 0.424, 0.489, 0.560, 0.635][i], 1.62, 0.3700), 0.150 + i * 0.022)
	# Kabelkanal und Steckdosen an der Rückwand unten
	k.tone = Craft.tone(Craft.SHELL, 9)
	YardParts.box(k, 0.10, 0.90, 0.955, 1.005, 0.352, 0.386, 0.003)
	for i in 5:
		var at := Vector3(0.20 + i * 0.15, 0.980, 0.352)
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, at, Vector3.FORWARD, [Vector2(0.021, -0.001), Vector2(0.021, 0.002), Vector2(0.018, 0.002), Vector2(0.018, 0.0006), Vector2(0, 0.0006)], 24)
		YardParts.black(k)
		for s: float in [-1.0, 1.0]:
			ToolParts.turned(k, at + Vector3(s * 0.0085, 0, -0.0006), Vector3.FORWARD, [Vector2(0.0030, 0), Vector2(0, 0.0004)], 10)


## Lochwand mit Rahmen aus Vierkantrohr, Lampenleiste darüber
static func _wall(k: MeshKit) -> void:
	YardParts.dark(k)
	YardParts.box(k, -1.056, 1.056, 0.962, 1.938, 0.3845, 0.402, 0.002)
	for s: float in [-1.0, 1.0]:
		var m := s * 1.075
		YardParts.dark(k)
		YardParts.box(k, m - 0.025, m + 0.025, 0.900, 1.965, 0.365, 0.425, 0.005)
		YardParts.slots(k, Vector3(m, 1.05, 0.3645), Vector3(m, 1.90, 0.3645), 17, 0.024, 0.010, Vector3.FORWARD)
		YardParts.slots(k, Vector3(m + s * 0.0255, 1.05, 0.395), Vector3(m + s * 0.0255, 1.90, 0.395), 17, 0.024, 0.010, Vector3(s, 0, 0))
		YardParts.dark(k)
		YardParts.box(k, m - 0.034, m + 0.034, 0.925, 0.936, 0.330, 0.428, 0.002)
		for z: float in [0.342]:
			for o: float in [-0.020, 0.020]:
				YardParts.bolt(k, Vector3(m + o, 0.936, z), Vector3.UP, 0.0055)
		for y: float in [1.08, 1.85]:                 # Winkel, die das Blech halten
			YardParts.iron(k)
			YardParts.box(k, minf(s * 1.012, s * 1.052), maxf(s * 1.012, s * 1.052), y - 0.018, y + 0.018, 0.3800, 0.3850, 0.001)
			ToolParts.screw(k, Vector3(s * 1.030, y, 0.3800), Vector3.FORWARD, 0.0050)
	YardParts.dark(k)
	YardParts.box(k, -1.100, 1.100, 1.936, 1.978, 0.326, 0.425, 0.005)
	YardParts.box(k, -1.056, 1.056, 0.950, 0.966, 0.376, 0.410, 0.002)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.8)          # Reflektor der Leiste
	YardParts.strut(k, Vector3(-1.02, 1.936, 0.346), Vector3(1.02, 1.936, 0.346), 0.020, 0.003, Vector3(0, 1, -0.6))
	for x: float in [-1.022, 1.022]:
		k.tone = Craft.tone(Craft.SHELL, 7)
		YardParts.box(k, x - 0.010, x + 0.010, 1.914, 1.940, 0.308, 0.342, 0.003)
	# Haken in der Lochwand
	k.tone = Craft.tone(Craft.STEEL, 1)
	for q: Vector2 in [Vector2(-0.90, 1.70), Vector2(-0.66, 1.70), Vector2(0.02, 1.60), Vector2(0.14, 1.60), Vector2(0.80, 1.45), Vector2(0.90, 1.45)]:
		k.tube(PackedVector3Array([Vector3(q.x, q.y + 0.010, 0.384), Vector3(q.x, q.y, 0.376), Vector3(q.x, q.y - 0.004, 0.340), Vector3(q.x, q.y + 0.008, 0.332)]), 0.0024, 8)
	# Klebebandrollen am Haken
	for i in 3:
		k.tone = Craft.tone(Craft.CLOTH if i != 1 else Craft.SHELL, [27, 5, 7][i])
		ToolParts.turned(k, Vector3(0.80 + i * 0.030 * 0.0, 1.408, 0.374 - i * 0.022), Vector3.FORWARD, [Vector2(0.036, 0), Vector2(0.052 - i * 0.004, 0), Vector2(0.052 - i * 0.004, 0.019), Vector2(0.036, 0.019), Vector2(0.036, 0)], 32)


## Schraubstock auf Drehteller, Backen vorn und hinten, Spindel mit Knebel
static func _vise(k: MeshKit) -> void:
	var o := Vector3(-0.860, TOP, -0.300)
	var blue := Craft.tone(Craft.CAST, 4)
	k.tone = blue
	k.lathe(o, [Vector2(0.092, 0), Vector2(0.092, 0.010), Vector2(0.086, 0.015), Vector2(0.066, 0.016), Vector2(0.062, 0.022), Vector2(0.062, 0.030)], 44)
	for i in 4:
		var a := TAU * (i + 0.5) / 4
		YardParts.bolt(k, o + Vector3(cos(a) * 0.077, 0.015, sin(a) * 0.077), Vector3.UP, 0.0070)
	k.tone = blue
	# fester Teil: Körper mit Amboss hinten
	ToolParts.loft(k, [[o + Vector3(0, 0.026, 0.005), Vector3(0.050, 0, 0), Vector3(0, 0, 0.062)], [o + Vector3(0, 0.040, 0.005), Vector3(0.044, 0, 0), Vector3(0, 0, 0.058)], [o + Vector3(0, 0.075, 0.010), Vector3(0.040, 0, 0), Vector3(0, 0, 0.055)], [o + Vector3(0, 0.092, 0.012), Vector3(0.043, 0, 0), Vector3(0, 0, 0.052)]], 4.5, 28)
	ToolParts.loft(k, [[o + Vector3(0, 0.086, 0.006), Vector3(0.050, 0, 0), Vector3(0, 0, 0.030)], [o + Vector3(0, 0.104, 0.004), Vector3(0.074, 0, 0), Vector3(0, 0, 0.026)], [o + Vector3(0, 0.137, 0.000), Vector3(0.074, 0, 0), Vector3(0, 0, 0.020)], [o + Vector3(0, 0.140, 0.000), Vector3(0.072, 0, 0), Vector3(0, 0, 0.018)], [o + Vector3(0, 0.140, 0.000), Vector3.ZERO, Vector3.ZERO]], 5.0, 28)
	ToolParts.loft(k, [[o + Vector3(0, 0.088, 0.045), Vector3(0.034, 0, 0), Vector3(0, 0, 0.026)], [o + Vector3(0, 0.106, 0.050), Vector3(0.030, 0, 0), Vector3(0, 0, 0.026)], [o + Vector3(0, 0.110, 0.050), Vector3(0.028, 0, 0), Vector3(0, 0, 0.024)], [o + Vector3(0, 0.110, 0.050), Vector3.ZERO, Vector3.ZERO]], 5.0, 24)
	# beweglicher Teil: Schlitten und vordere Backe
	ToolParts.loft(k, [[o + Vector3(0, 0.062, -0.040), Vector3(0.027, 0, 0), Vector3(0, 0.022, 0)], [o + Vector3(0, 0.062, -0.125), Vector3(0.027, 0, 0), Vector3(0, 0.022, 0)], [o + Vector3(0, 0.060, -0.135), Vector3(0.022, 0, 0), Vector3(0, 0.018, 0)], [o + Vector3(0, 0.060, -0.135), Vector3.ZERO, Vector3.ZERO]], 4.5, 24)
	ToolParts.loft(k, [[o + Vector3(0, 0.046, -0.092), Vector3(0.030, 0, 0), Vector3(0, 0, 0.022)], [o + Vector3(0, 0.082, -0.088), Vector3(0.044, 0, 0), Vector3(0, 0, 0.024)], [o + Vector3(0, 0.104, -0.080), Vector3(0.074, 0, 0), Vector3(0, 0, 0.022)], [o + Vector3(0, 0.137, -0.072), Vector3(0.074, 0, 0), Vector3(0, 0, 0.018)], [o + Vector3(0, 0.140, -0.072), Vector3(0.072, 0, 0), Vector3(0, 0, 0.016)], [o + Vector3(0, 0.140, -0.072), Vector3.ZERO, Vector3.ZERO]], 5.0, 28)
	for q: Array in [[-0.019, -1.0], [-0.053, 1.0]]:   # geriffelte Stahlbacken
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.box(o + Vector3(0, 0.122, q[0] - q[1] * 0.002), Vector3(0.150, 0.030, 0.008), Basis(), 0.001)
		YardParts.iron(k)
		for i in 24:
			k.box(o + Vector3(-0.069 + i * 0.006, 0.122, q[0] + q[1] * 0.0024), Vector3(0.0024, 0.028, 0.0014), Basis(Vector3.BACK, 0.4), 0.0003)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.5)
	var pr: Array = [Vector2(0.0, 0.020)]
	pr.append(Vector2(0.0110, 0.020))
	for i in 9:
		pr.append_array([Vector2(0.0110, 0.018 - i * 0.004), Vector2(0.0090, 0.016 - i * 0.004)])
	k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(0, 0.060, -0.160))
	k.lathe(Vector3.ZERO, [Vector2(0, -0.040), Vector2(0.013, -0.038), Vector2(0.0165, -0.030), Vector2(0.0165, -0.010), Vector2(0.0130, -0.004), Vector2(0.0110, 0.0), Vector2(0.0110, 0.060)], 28)
	k.xf = Transform3D()
	var bar := o + Vector3(0, 0.060, -0.180)
	k.tube(PackedVector3Array([bar + Vector3(-0.078, -0.020, 0), bar + Vector3(0.078, 0.020, 0)]), 0.0060, 14)
	for s: float in [-1.0, 1.0]:
		ToolParts.turned(k, bar + Vector3(s * 0.078, s * 0.020, 0), Vector3(s, s * 0.256, 0), [Vector2(0.0060, -0.004), Vector2(0.0098, -0.001), Vector2(0.0112, 0.004), Vector2(0.0098, 0.009), Vector2(0, 0.012)], 18)
	YardParts.iron(k)                                 # Knebel des Drehtellers
	k.tube(PackedVector3Array([o + Vector3(0.060, 0.022, 0.030), o + Vector3(0.098, 0.030, 0.045)]), 0.0045, 10)


## Maulschlüssel an der Wand: c Mitte, long Länge
static func wrench(k: MeshKit, c: Vector3, long: float) -> void:
	var r := long * 0.105
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
	ToolParts.loft(k, [[c + Vector3(0, -long * 0.40, 0), Vector3(r * 0.52, 0, 0), Vector3(0, 0, 0.0028)], [c + Vector3(0, -long * 0.30, 0), Vector3(r * 0.42, 0, 0), Vector3(0, 0, 0.0024)], [c + Vector3(0, long * 0.30, 0), Vector3(r * 0.42, 0, 0), Vector3(0, 0, 0.0024)], [c + Vector3(0, long * 0.40, 0), Vector3(r * 0.52, 0, 0), Vector3(0, 0, 0.0028)]], 2.6, 16)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.box(c + Vector3(0, 0, -0.0021), Vector3(r * 0.34, long * 0.42, 0.0010), Basis(), 0.0003)
	k.tone = Craft.tone(Craft.STEEL, 1, 0.6)
	var p := PackedVector2Array()                     # Maul, 15 Grad geneigt
	for i in 21:
		var a := lerpf(0.62, TAU - 0.62, i / 20.0) + PI * 0.5
		p.append(Vector2(cos(a), sin(a)) * r * (1.0 if i > 2 and i < 18 else 1.06))
	var w := r * 0.56
	p.append_array(PackedVector2Array([Vector2(w, r * 0.80), Vector2(w, -r * 0.10), Vector2(w * 0.5, -r * 0.42), Vector2(-w * 0.5, -r * 0.42), Vector2(-w, -r * 0.10), Vector2(-w, r * 0.80)]))
	ToolParts.plate(k, p, Transform3D(Basis(Vector3.BACK, 0.26), c + Vector3(0, long * 0.44, 0)), 0.0036, 0.0008)
	var e := c + Vector3(0, -long * 0.44, 0)          # Ring am anderen Ende
	ToolParts.turned(k, e + Vector3(0, 0, 0.0040), Vector3.FORWARD, [Vector2(r * 0.60, 0.0), Vector2(r * 0.92, 0.0), Vector2(r * 0.98, 0.0014), Vector2(r * 0.98, 0.0066), Vector2(r * 0.92, 0.0080), Vector2(r * 0.60, 0.0080), Vector2(r * 0.60, 0.0)], 24)
	k.tube(PackedVector3Array([c + Vector3(0, long * 0.33, 0.012), c + Vector3(0, long * 0.33, -0.010), c + Vector3(0, long * 0.33 + 0.006, -0.012)]), 0.0020, 6)


## Stapelkiste mit Rippen, Deckel, Griff und Schnallen. at: Mitte des Bodens, Schnallen vorn
static func crate(k: MeshKit, at: Vector3, size: Vector3, tint: int) -> void:
	var h := size * 0.5
	var lid := size.y * 0.76
	k.tone = Craft.tone(Craft.SHELL, tint)
	var row := func(y: float, s: float) -> Array: return [at + Vector3(0, y, 0), Vector3(h.x * s, 0, 0), Vector3(0, 0, h.z * s)]
	ToolParts.loft(k, [row.call(0.0, 0.0), row.call(0.0, 0.90), row.call(0.006, 0.93), row.call(lid - 0.020, 0.965), row.call(lid - 0.018, 0.99), row.call(lid - 0.003, 0.99), row.call(lid - 0.002, 0.95), row.call(lid + 0.002, 0.95), row.call(lid + 0.003, 0.995), row.call(lid + 0.016, 0.995), row.call(lid + 0.020, 0.975), row.call(size.y - 0.010, 0.955), row.call(size.y, 0.92), row.call(size.y, 0.0)], 9.0, 44)
	for s: float in [-1.0, 1.0]:
		for i in 5:                                   # Rippen rundum
			var t := (i - 2) / 2.6
			k.tone = Craft.tone(Craft.SHELL, tint)
			if absf(t) > 0.5 or i == 2:
				k.box(at + Vector3(t * h.x, lid * 0.45, s * h.z * 0.955), Vector3(0.010, lid * 0.78, 0.014), Basis(), 0.003)
			k.box(at + Vector3(s * h.x * 0.955, lid * 0.45, t * h.z), Vector3(0.014, lid * 0.78, 0.010), Basis(), 0.003)
		k.tone = Craft.tone(Craft.SHELL, 7)           # Schnallen
		var l := at + Vector3(s * h.x * 0.38, lid, -h.z * 0.995)
		k.box(l + Vector3(0, 0.004, -0.005), Vector3(0.046, 0.052, 0.010), Basis(), 0.003)
		k.box(l + Vector3(0, -0.018, -0.009), Vector3(0.038, 0.014, 0.008), Basis(), 0.002)
		YardParts.black(k)
		k.box(l + Vector3(0, 0.012, -0.0102), Vector3(0.026, 0.004, 0.0010), Basis(), 0.0002)
		k.tone = Craft.tone(Craft.SHELL, tint)        # Leisten auf dem Deckel
		k.box(at + Vector3(s * h.x * 0.55, size.y + 0.001, 0), Vector3(0.016, 0.008, h.z * 1.5), Basis(), 0.003)
	k.tone = Craft.tone(Craft.SHELL, 7)               # Tragegriff in der Mulde
	k.tube(PackedVector3Array([at + Vector3(-0.075, size.y - 0.002, 0), at + Vector3(-0.066, size.y + 0.017, 0), at + Vector3(0.066, size.y + 0.017, 0), at + Vector3(0.075, size.y - 0.002, 0)]), 0.0085, 12)
	YardParts.card(k, at + Vector3(0, lid * 0.55, -h.z * 0.965 - 0.006), 0.070, 0.034)


# --- Stufe 3: Bildschirm und Ladestation ---

static func station(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.RUBBER, 24)             # Schneidmatte
	YardParts.box(k, -0.400, 0.500, 0.9250, 0.9310, -0.380, 0.120, 0.002)
	# Gehäuse des Bildschirms: Rahmen, Rückteil, Knöpfe
	var c := Vector2(0.620, 1.420)
	k.tone = Craft.tone(Craft.SHELL, 7)
	YardParts.box(k, 0.222, 1.018, 1.172, 1.668, 0.2540, 0.276, 0.006)
	for q: Array in [[0.218, 1.022, 1.652, 1.672], [0.218, 1.022, 1.160, 1.1880], [0.218, 0.2380, 1.165, 1.668], [1.0020, 1.022, 1.165, 1.668]]:
		YardParts.box(k, q[0], q[1], q[2], q[3], 0.2470, 0.270, 0.0035)
	for x: float in [0.2280, 1.0120]:
		for y: float in [1.1720, 1.6620]:
			ToolParts.screw(k, Vector3(x, y, 0.2470), Vector3.FORWARD, 0.0036)
	k.tone = Craft.tone(Craft.RUBBER, 7)              # Eckpuffer
	for x: float in [0.222, 1.018]:
		for y: float in [1.166, 1.666]:
			k.box(Vector3(x, y, 0.262), Vector3(0.034, 0.034, 0.036), Basis(), 0.008)
	k.tone = Craft.tone(Craft.SHELL, 16)
	YardParts.box(k, 0.340, 0.900, 1.250, 1.590, 0.270, 0.296, 0.008)
	for i in 4:
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, Vector3(0.900 + i * 0.022, 1.1740, 0.2470), Vector3.FORWARD, [Vector2(0.0062, 0), Vector2(0.0062, 0.0022), Vector2(0.0052, 0.0030), Vector2(0, 0.0030)], 16)
	k.tone = Craft.tone(Craft.GLOW, 10)
	ToolParts.turned(k, Vector3(0.878, 1.1740, 0.2470), Vector3.FORWARD, [Vector2(0.0026, 0), Vector2(0, 0.0010)], 10)
	# Halterung: Wandplatte, Schwenkarm, Gelenk
	YardParts.iron(k)
	YardParts.box(k, 0.545, 0.695, 1.345, 1.495, 0.374, 0.3845, 0.003)
	for x: float in [0.560, 0.680]:
		for y: float in [1.360, 1.480]:
			YardParts.bolt(k, Vector3(x, y, 0.374), Vector3.FORWARD, 0.0052)
	YardParts.iron(k)
	k.box(Vector3(0.620, 1.420, 0.340), Vector3(0.050, 0.060, 0.070), Basis(), 0.005)
	k.lathe(Vector3(0.620, 1.372, 0.316), [Vector2(0, 0), Vector2(0.020, 0), Vector2(0.022, 0.004), Vector2(0.022, 0.092), Vector2(0.020, 0.096), Vector2(0, 0.096)], 20)
	k.tone = Craft.tone(Craft.RUBBER, 7)              # Kabel
	k.tube(PackedVector3Array([Vector3(0.80, 1.262, 0.296), Vector3(0.80, 1.235, 0.330), Vector3(0.79, 1.14, 0.365), Vector3(0.80, 1.02, 0.372)]), 0.0050, 10)
	# Ladestation mit drei Akkus
	k.tone = Craft.tone(Craft.SHELL, 7)
	ToolParts.loft(k, [[Vector3(0.799, 0.9252, 0.139), Vector3(0.212, 0, 0), Vector3(0, 0, 0.077)], [Vector3(0.799, 0.945, 0.139), Vector3(0.211, 0, 0), Vector3(0, 0, 0.076)], [Vector3(0.799, 0.968, 0.139), Vector3(0.208, 0, 0), Vector3(0, 0, 0.073)], [Vector3(0.799, 0.980, 0.145), Vector3(0.200, 0, 0), Vector3(0, 0, 0.062)], [Vector3(0.799, 0.980, 0.145), Vector3.ZERO, Vector3.ZERO]], 9.0, 44)
	for i in 3:
		var x := 0.669 + i * 0.130
		k.tone = Craft.tone(Craft.RUBBER, 23)
		k.box(Vector3(x, 0.9805, 0.150), Vector3(0.100, 0.004, 0.112), Basis(), 0.0015)
		_pack(k, Vector3(x, 0.982, 0.150))
		k.tone = Craft.tone(Craft.SHELL, 16)
		k.box(Vector3(x, 0.958, 0.0645), Vector3(0.060, 0.022, 0.004), Basis(), 0.0012)
	for i in 14:
		YardParts.black(k)
		k.box(Vector3(0.62 + i * 0.0275, 0.938, 0.0625), Vector3(0.014, 0.0036, 0.0016), Basis(), 0.0004)


## Akku in der Ladestation: at Mitte unten
static func _pack(k: MeshKit, at: Vector3) -> void:
	k.tone = Craft.tone(Craft.SHELL, 7)
	var rows := []
	for q: Array in [[0.0, 0.92], [0.003, 0.98], [0.034, 1.0], [0.040, 0.96], [0.043, 0.96], [0.048, 1.0], [0.064, 0.98], [0.070, 0.90]]:
		rows.append([at + Vector3(0, q[0], 0), Vector3(0.0420 * q[1], 0, 0), Vector3(0, 0, 0.0500 * q[1])])
	rows.append([at + Vector3(0, 0.070, 0), Vector3.ZERO, Vector3.ZERO])
	ToolParts.loft(k, rows, 7.0, 32)
	k.tone = Craft.tone(Craft.SHELL, 5)
	ToolParts.loft(k, [[at + Vector3(0, 0.0385, 0), Vector3(0.0410, 0, 0), Vector3(0, 0, 0.0490)], [at + Vector3(0, 0.0390, 0), Vector3(0.0424, 0, 0), Vector3(0, 0, 0.0504)], [at + Vector3(0, 0.0440, 0), Vector3(0.0424, 0, 0), Vector3(0, 0, 0.0504)], [at + Vector3(0, 0.0445, 0), Vector3(0.0410, 0, 0), Vector3(0, 0, 0.0490)]], 7.0, 32)
	k.box(at + Vector3(0, 0.0725, 0.004), Vector3(0.054, 0.006, 0.066), Basis(), 0.002)      # Schuh mit Kontakten
	k.tone = Craft.tone(Craft.BRASS, 3)
	for i in 4:
		k.box(at + Vector3((i - 1.5) * 0.011, 0.0760, 0.010), Vector3(0.0040, 0.0022, 0.030), Basis(), 0.0006)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.SHELL, 5)
		k.box(at + Vector3(s * 0.0420, 0.057, 0), Vector3(0.004, 0.012, 0.030), Basis(), 0.0012)
	for i in 4:
		k.tone = Craft.tone(Craft.GLOW, 10)
		k.box(at + Vector3((i - 1.5) * 0.0090, 0.0560, -0.0496), Vector3(0.0058, 0.0040, 0.0016), Basis(), 0.0004)
	for i in 4:
		k.tone = Craft.tone(Craft.SHELL, 7)
		k.box(at + Vector3(0, 0.0080 + i * 0.0072, -0.0500), Vector3(0.0560, 0.0032, 0.0030), Basis(), 0.0010)


# --- Stufe 4: Dach und Sichtkästen ---

static func canopy(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 1.160
		YardParts.dark(k)
		YardParts.box(k, x - 0.034, x + 0.034, 0.012, 2.445, 0.395, 0.463, 0.005)
		YardParts.slots(k, Vector3(x, 0.20, 0.3945), Vector3(x, 2.25, 0.3945), 34, 0.030, 0.012, Vector3.FORWARD)
		YardParts.slots(k, Vector3(x + s * 0.0345, 0.20, 0.429), Vector3(x + s * 0.0345, 2.25, 0.429), 34, 0.030, 0.012, Vector3(s, 0, 0))
		YardParts.foot(k, Vector3(x, 0.0, 0.429), 0.160, 0.160)
		YardParts.dark(k)
		YardParts.gusset(k, Vector3(x, 0.010, 0.395), Vector3(0, 0, -0.045), Vector3(0, 0.080, 0), 0.004)
		# Kragarm als Fachwerk: Ober- und Untergurt, dazwischen Diagonalen
		var a := Vector3(x, 2.345, 0.440)
		var b := Vector3(x, 2.452, -0.510)
		var low := Vector3(x, 2.140, 0.400)
		var tip := Vector3(x, 2.425, -0.480)
		YardParts.strut(k, a, b, 0.052, 0.040, Vector3.UP, 0.004)
		YardParts.strut(k, low, tip, 0.036, 0.026, Vector3.UP, 0.003)
		for i in 5:
			YardParts.iron(k)
			var t := i / 5.0
			k.tube(PackedVector3Array([low.lerp(tip, t), a.lerp(b, t + 0.10)]), 0.0085, 10)
			k.tube(PackedVector3Array([a.lerp(b, t + 0.10), low.lerp(tip, minf(t + 0.20, 1.0))]), 0.0085, 10)
		YardParts.dark(k)
		for side: float in [-1.0, 1.0]:               # Laschen am Knoten
			var p := PackedVector2Array([Vector2(0.455, 2.110), Vector2(0.330, 2.150), Vector2(0.300, 2.370), Vector2(0.455, 2.390)])
			ToolParts.plate(k, p, Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x + side * 0.037, 0, 0)), 0.003, 0.001)
			for q: Vector2 in [Vector2(0.430, 2.140), Vector2(0.430, 2.360), Vector2(0.355, 2.180), Vector2(0.330, 2.345)]:
				YardParts.bolt(k, Vector3(x + side * 0.040, q.y, q.x), Vector3(side, 0, 0), 0.0075)
			YardParts.dark(k)
		k.tone = Craft.tone(Craft.SHELL, 5)
		k.box(b, Vector3(0.060, 0.048, 0.012), Basis(Vector3.RIGHT, 0.11), 0.003)
	# Pfetten unter dem Dach und Leuchtenkästen über den Leisten
	var under := func(z: float) -> float: return 2.4635 - (z + 0.4195) * 0.1005
	YardParts.dark(k)
	for z: float in [-0.56, -0.13, 0.42]:
		k.box(Vector3(0, under.call(z) + 0.012, z), Vector3(2.46, 0.030, 0.034), Basis(Vector3.RIGHT, 0.10), 0.003)
	for z: float in [-0.4195, 0.1195]:
		k.tone = Craft.tone(Craft.SHELL, 9)
		k.box(Vector3(0, under.call(z) + 0.014, z), Vector3(2.060, 0.022, 0.062), Basis(Vector3.RIGHT, 0.10), 0.005)
		k.tone = Craft.tone(Craft.SHELL, 7)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * 1.022, under.call(z) + 0.006, z), Vector3(0.030, 0.036, 0.066), Basis(Vector3.RIGHT, 0.10), 0.005)
	YardParts.rubber(k)
	k.tube(PackedVector3Array([Vector3(1.03, 2.470, -0.41), Vector3(1.10, 2.455, -0.38), Vector3(1.118, 2.44, -0.20), Vector3(1.118, 2.37, 0.35), Vector3(1.120, 2.20, 0.396), Vector3(1.120, 0.80, 0.396), Vector3(1.105, 0.74, 0.390), Vector3(1.045, 0.735, 0.372)]), 0.0060, 10)
	# Sichtkästen mit Kleinteilen, auf einer Schiene
	YardParts.bright(k)
	YardParts.box(k, -0.980, 0.020, 1.082, 1.098, 0.372, 0.3845, 0.002)
	for i in 9:
		var at := Vector3(-0.9195 + i * 0.105 + (i / 3) * 0.020, 1.022, 0.322)
		YardParts.tray(k, at, 0.096, 0.108, 0.086, 0.050, [4, 5, 6][i / 3])
		k.tone = Craft.tone([Craft.STEEL, Craft.BRASS, Craft.DARK][i % 3], [1, 3, 2][i % 3])
		ToolParts.loft(k, [[at + Vector3(0, 0.030, 0.0), Vector3(0.044, 0, 0), Vector3(0, 0, 0.050)], [at + Vector3(0, 0.040, 0.004), Vector3(0.030, 0, 0), Vector3(0, 0, 0.034)], [at + Vector3(0, 0.046, 0.008), Vector3.ZERO, Vector3.ZERO]], 4.0, 16)
		for j in 16:                                  # Muttern, Bolzen, Nieten
			var u := at + Vector3(0.036 * sin(j * 2.4 + i), 0.040 + 0.007 * absf(sin(j * 1.7)), 0.036 * cos(j * 3.1 + i) - 0.004)
			var o := Vector3(sin(j * 5.1), 1.1 + sin(j * 2.2), cos(j * 4.3)).normalized()
			if i % 3 == 0:
				ToolParts.turned(k, u, o, [Vector2(0.0040, 0), Vector2(0.0072, 0.0004), Vector2(0.0072, 0.0050), Vector2(0.0040, 0.0054), Vector2(0.0040, 0.0010)], 6)
			else:
				ToolParts.turned(k, u, o, [Vector2(0.0022, -0.016), Vector2(0.0022, 0.0), Vector2(0.0058, 0.0004), Vector2(0.0050, 0.0036), Vector2(0, 0.0046)], 8)


# --- Stufe 5: Roboterarm und Hologramm ---

static func lab(k: MeshKit) -> void:
	# Sockel des Hologramms: gerändelter Ring, Linse, Schrauben
	var h := Vector3(0.050, 0.931, -0.130)
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.lathe(h, [Vector2(0.166, 0), Vector2(0.170, 0.003), Vector2(0.170, 0.012), Vector2(0.162, 0.016), Vector2(0.160, 0.024), Vector2(0.152, 0.029), Vector2(0.136, 0.030), Vector2(0.134, 0.024), Vector2(0.121, 0.024), Vector2(0.119, 0.030), Vector2(0.060, 0.031), Vector2(0.056, 0.027), Vector2(0, 0.027)], 72)
	YardParts.iron(k)
	for i in 60:
		var a := TAU * i / 60
		k.box(h + Vector3(cos(a) * 0.1695, 0.0075, sin(a) * 0.1695), Vector3(0.003, 0.009, 0.007), Basis(Vector3.UP, -a), 0.0008)
	for i in 8:
		var a := TAU * (i + 0.5) / 8
		ToolParts.screw(k, h + Vector3(cos(a) * 0.144, 0.0298, sin(a) * 0.144), Vector3.UP, 0.0042)
	for i in 16:
		var a := TAU * i / 16
		k.tone = Craft.tone(Craft.STEEL, 1, 0.8)
		k.box(h + Vector3(cos(a) * 0.090, 0.0310, sin(a) * 0.090), Vector3(0.050, 0.0022, 0.003), Basis(Vector3.UP, -a), 0.0006)
	k.tone = Craft.tone(Craft.GLASS, 12)
	k.lathe(h, [Vector2(0.055, 0.027), Vector2(0.050, 0.033), Vector2(0.030, 0.038), Vector2(0, 0.040)], 36)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	k.tube(PackedVector3Array([h + Vector3(0.160, 0.007, 0.050), h + Vector3(0.22, 0.002, 0.16), h + Vector3(0.275, 0.002, 0.34), h + Vector3(0.296, 0.012, 0.42), h + Vector3(0.300, 0.040, 0.446), h + Vector3(0.300, 0.049, 0.460)]), 0.0050, 10)
	ToolParts.turned(k, Vector3(0.350, 0.980, 0.352), Vector3.FORWARD, [Vector2(0.0175, 0), Vector2(0.0165, 0.012), Vector2(0.009, 0.024), Vector2(0.005, 0.030)], 18)
	# Roboterarm
	var foot := Vector3(0.970, TOP, -0.250)
	var a := Vector3(0.970, 1.024, -0.250)
	var b := Vector3(0.909, 1.284, -0.200)
	var c := Vector3(0.639, 1.364, -0.230)
	k.tone = Craft.tone(Craft.SHELL, 9)
	k.lathe(foot, [Vector2(0.078, 0), Vector2(0.080, 0.004), Vector2(0.080, 0.014), Vector2(0.074, 0.019), Vector2(0.058, 0.021), Vector2(0.056, 0.030), Vector2(0.050, 0.034)], 48)
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.lathe(foot, [Vector2(0.052, 0.034), Vector2(0.052, 0.040), Vector2(0.044, 0.042)], 48)
	k.tone = Craft.tone(Craft.SHELL, 9)
	k.lathe(foot, [Vector2(0.050, 0.042), Vector2(0.050, 0.052), Vector2(0.040, 0.068), Vector2(0.034, 0.090)], 48)
	for i in 6:
		var t := TAU * i / 6
		YardParts.bolt(k, foot + Vector3(cos(t) * 0.069, 0.018, sin(t) * 0.069), Vector3.UP, 0.0048)
	for q: Array in [[a, b, 0.036, 0.028], [b, c, 0.030, 0.022]]:
		var d: Vector3 = (q[1] - q[0]).normalized()
		var u := d.cross(Vector3.BACK).normalized()
		var v := d.cross(u)
		var rows := []
		for e: Array in [[0.0, 1.0], [0.10, 1.0], [0.20, 0.78], [0.50, 0.70], [0.80, 0.78], [0.90, 1.0], [1.0, 1.0]]:
			var r: float = lerpf(q[2], q[3], e[0]) * e[1]
			rows.append([(q[0] as Vector3).lerp(q[1], e[0]), u * r, v * r * 0.78])
		k.tone = Craft.tone(Craft.SHELL, 9)
		ToolParts.loft(k, rows, 3.0, 28)
		k.tone = Craft.tone(Craft.SHELL, 7)           # Mulde und Ring auf dem Glied
		for s: float in [-1.0, 1.0]:
			YardParts.strut(k, (q[0] as Vector3).lerp(q[1], 0.30) + v * s * q[3] * 0.62, (q[0] as Vector3).lerp(q[1], 0.70) + v * s * q[3] * 0.62, q[3] * 0.62, 0.006, v * s, 0.002)
		k.tone = Craft.tone(Craft.SHELL, 5)
		ToolParts.turned(k, (q[0] as Vector3).lerp(q[1], 0.84), d, [Vector2(q[3] * 0.80, -0.006), Vector2(q[3] * 1.10, -0.005), Vector2(q[3] * 1.10, 0.005), Vector2(q[3] * 0.80, 0.006)], 28)
	for q: Array in [[a, 0.037, 0.050], [b, 0.032, 0.044], [c, 0.026, 0.036]]:      # Gelenke
		k.tone = Craft.tone(Craft.SHELL, 7)
		ToolParts.turned(k, q[0], Vector3.BACK, [Vector2(q[1], -q[2]), Vector2(q[1], q[2])], 36)
		for s: float in [-1.0, 1.0]:
			var e: Vector3 = q[0] + Vector3(0, 0, s * q[2])
			k.tone = Craft.tone(Craft.SHELL, 5)
			ToolParts.turned(k, e, Vector3(0, 0, s), [Vector2(q[1] * 1.06, -0.012), Vector2(q[1] * 1.10, -0.009), Vector2(q[1] * 1.10, 0.004), Vector2(q[1] * 0.92, 0.012), Vector2(q[1] * 0.60, 0.013), Vector2(q[1] * 0.56, 0.009), Vector2(0, 0.009)], 36)
			for i in 6:
				var t := TAU * i / 6
				ToolParts.screw(k, e + Vector3(cos(t) * q[1] * 0.78, sin(t) * q[1] * 0.78, s * 0.0125), Vector3(0, 0, s), 0.0026)
			k.tone = Craft.tone(Craft.STEEL, 1)
			ToolParts.turned(k, e + Vector3(0, 0, s * 0.009), Vector3(0, 0, s), [Vector2(q[1] * 0.30, 0), Vector2(q[1] * 0.30, 0.003), Vector2(0, 0.003)], 6)
	# Kabel am Arm entlang
	k.tone = Craft.tone(Craft.RUBBER, 7)
	k.tube(PackedVector3Array([foot + Vector3(0.040, 0.050, 0.030), a + Vector3(0.055, 0.02, 0.030), a.lerp(b, 0.5) + Vector3(0.052, 0.012, 0.024), b + Vector3(0.036, 0.030, 0.020), b + Vector3(-0.010, 0.052, 0.012), b.lerp(c, 0.5) + Vector3(0.008, 0.042, 0.0), c + Vector3(0.018, 0.040, 0.0), c + Vector3(-0.012, 0.030, 0.0)]), 0.0058, 10)
	# Greifer
	var w := c + Vector3(0, -0.026, 0)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(w, [Vector2(0, -0.034), Vector2(0.014, -0.034), Vector2(0.014, -0.004), Vector2(0.018, 0.004)], 24)
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(w + Vector3(0, -0.044, 0), Vector3(0.074, 0.024, 0.034), Basis(), 0.004)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.SHELL, 5)
		ToolParts.loft(k, [[w + Vector3(s * 0.026, -0.050, 0), Vector3(0.007, 0, 0), Vector3(0, 0, 0.013)], [w + Vector3(s * 0.038, -0.082, 0), Vector3(0.007, 0, 0), Vector3(0, 0, 0.012)], [w + Vector3(s * 0.030, -0.110, 0), Vector3(0.006, 0, 0), Vector3(0, 0, 0.010)], [w + Vector3(s * 0.018, -0.142, 0), Vector3(0.0045, 0, 0), Vector3(0, 0, 0.009)], [w + Vector3(s * 0.018, -0.142, 0), Vector3.ZERO, Vector3.ZERO]], 4.0, 18)
		YardParts.bolt(k, w + Vector3(s * 0.026, -0.046, -0.017), Vector3.FORWARD, 0.0042)
		YardParts.rubber(k)
		for i in 5:
			k.box(w + Vector3(s * (0.0215 - i * 0.0019), -0.112 - i * 0.006, 0), Vector3(0.006, 0.0034, 0.017), Basis(), 0.001)
