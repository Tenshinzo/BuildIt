class_name ToolModels
extends RefCounted
## Die Werkzeugfamilie aus dem Moodboard: gleicher Eichengriff, Messingzwinge, brünierter Stahl,
## Farbring je Tätigkeit. Stufe 0 ist das Startwerkzeug, 1 bis 3 sind gekauft.
## Hammer: Schlagfläche bei x = -FACE. Säge: Zähne bei y = 0, Blatt entlang +x. Schrauber: Spitze bei y = 0.

const FACE := 0.104


static var _made := {}          ## [Stufe, Tätigkeit] -> Teile, damit jede Figur dieselben Netze benutzt


## Stufe 0 und 1 sind Handwerkzeuge, 2 und 3 elektrisch. Was sich dreht, hängt am Knoten "Spin".
static func make(act: int, tier: int) -> Node3D:
	var key := act * 10 + tier
	if not _made.has(key):
		var n := Node3D.new()
		match key:
			2: _electric_hammer(n)
			3: _jackhammer(n)
			12: _jigsaw(n)
			13: _circular_saw(n)
			22, 23: _power_driver(n, tier)
			_:
				match act:
					Plan.HAMMER: _hammer(n, tier)
					Plan.SAW: _saw(n, tier)
					Plan.SCREW: _driver(n, tier)
		var parts := []
		for q: Node3D in n.find_children("*", "MeshInstance3D", true, false):
			parts.append([q.mesh, q.material_override, q.transform, q.get_parent() != n])
		_made[key] = [parts, n.get_node("Spin").position if n.has_node("Spin") else Vector3.ZERO]
		n.free()
	var out := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position = _made[key][1]
	out.add_child(spin)
	for q: Array in _made[key][0]:
		var i := MeshInstance3D.new()
		i.mesh = q[0]
		i.material_override = q[1]
		i.transform = q[2]
		i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(spin if q[3] else out).add_child(i)
	return out


static func _put(n: Node3D, m: MeshKit, mat: Material, x := Transform3D()) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m.mesh()
	i.material_override = mat
	i.transform = x
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.add_child(i)


static var _wood: ShaderMaterial

static func _oak() -> ShaderMaterial:
	if _wood == null:
		_wood = Mats.pbr("oak", {"triplanar": false, "scale": 5.0, "tint": Color(0.86, 0.76, 0.68), "rough_mul": 0.55, "normal_strength": 0.6, "vary": 0.0, "carried": true})
	return _wood


## Griff entlang -y, Zwinge bei y = 0
static func _grip(n: Node3D, x: Transform3D, length: float, ring: Color) -> void:
	var f := func(a: float, y: float) -> Vector2:
		var t := clampf(-y / length, 0.0, 1.0)
		var r := lerpf(0.0150, 0.0185, smoothstep(0.0, 0.55, t)) + 0.0022 * sin(t * PI * 2.0 - 0.6) * smoothstep(0.1, 0.4, t)
		r *= sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.93) / 0.07), 2.4)))
		r = maxf(r, 0.0004) - 0.0013 * pow(absf(cos(a * 4.0)), 6.0) * smoothstep(0.22, 0.32, t) * (1.0 - smoothstep(0.72, 0.82, t))
		return Vector2(cos(a) * r, sin(a) * r * 1.1)
	var w := MeshKit.new()
	w.revolve(f, 0.0, -length, 48, 40)
	_put(n, w, _oak(), x)
	var b := MeshKit.new()
	b.lathe(Vector3(0, -0.028, 0), [Vector2(0.0145, 0), Vector2(0.0180, 0.0015), Vector2(0.0180, 0.0045), Vector2(0.0172, 0.0055), Vector2(0.0172, 0.024), Vector2(0.0182, 0.0252), Vector2(0.0182, 0.0285), Vector2(0.0168, 0.030), Vector2(0, 0.030)], 36)
	_put(n, b, Mats.brass(), x)
	var c := MeshKit.new()
	c.lathe(Vector3(0, -length * 0.88, 0), [Vector2(0.015, -0.0045), Vector2(0.0204, -0.003), Vector2(0.0204, 0.003), Vector2(0.015, 0.0045)], 36)
	_put(n, c, Mats.paint(ring, 0.55), x)


static func _hammer(n: Node3D, tier: int) -> void:
	var k := 1.0 if tier == 0 else 1.38      # der Fäustel hat einen schweren, breiten Kopf
	var h := MeshKit.new()
	h.box(Vector3(0.004, 0, 0), Vector3(0.088, 0.046 * k, 0.046 * k), Basis(), 0.0075)
	h.xf = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.038, 0, 0))
	h.lathe(Vector3(), [Vector2(0.0205 * k, 0), Vector2(0.0180 * k, 0.012), Vector2(0.0195 * k, 0.026), Vector2(0.0262 * k, 0.036), Vector2(0.0262 * k, 0.054), Vector2(0.0250 * k, 0.058)], 40)
	h.xf = Transform3D()
	if tier == 0:
		h.box(Vector3(0.075, 0.004, 0), Vector3(0.07, 0.018, 0.038), Basis(Vector3.BACK, -0.18), 0.006)
	else:
		h.xf = Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.046, 0, 0))
		h.lathe(Vector3(), [Vector2(0.0205 * k, 0), Vector2(0.0180 * k, 0.012), Vector2(0.0262 * k, 0.030), Vector2(0.0262 * k, 0.046), Vector2(0.024 * k, 0.050), Vector2(0, 0.051)], 40)
		h.xf = Transform3D()
	_put(n, h, Mats.dark())
	var f := MeshKit.new()
	f.xf = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.038, 0, 0))
	f.lathe(Vector3(), [Vector2(0.0250 * k, 0.058), Vector2(0.021 * k, 0.0645), Vector2(0, 0.066)], 40)
	_put(n, f, Mats.bright())
	var e := MeshKit.new()
	e.box(Vector3(0, 0.0235 * k, 0), Vector3(0.030, 0.004, 0.024))
	if tier > 0:
		e.box(Vector3(0.004, 0, 0), Vector3(0.022, 0.0665, 0.0665), Basis(), 0.006)
	_put(n, e, Mats.brass())
	var neck := MeshKit.new()
	neck.lathe(Vector3(0, -0.040, 0), [Vector2(0.0155, 0), Vector2(0.0165, 0.012), Vector2(0.0190, 0.022)], 32)
	_put(n, neck, Mats.dark())
	_grip(n, Transform3D(Basis(), Vector3(0, -0.036, 0)), 0.245 if tier == 0 else 0.29, Mats.TONES[0] * 0.7)


static func _saw(n: Node3D, tier: int) -> void:
	var length := 0.34 if tier == 0 else 0.44
	var high := 0.118 if tier == 0 else 0.082
	var teeth := 52 if tier == 0 else 88
	var th := 0.0016
	var b := MeshKit.new()
	var slope := 0.018 if tier == 0 else -0.022        # die Japansäge wird nach vorn breiter
	for sz: float in [-1.0, 1.0]:
		for i in 12:
			for j in 5:
				var q := []
				var qn := []
				for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var a := float(i + o[0]) / 12.0
					var t := float(j + o[1]) / 5.0
					q.append(Vector3(a * length, lerpf(0.006, high - slope * a, t), th * sz))
					qn.append(Vector3((a - 0.5) * 0.75, (t - 0.5) * 0.55, sz).normalized())
				b.quads(q[0], q[1], q[2], q[3], qn[0], qn[1], qn[2], qn[3])
	b.quad(Vector3(length, 0.006, -th), Vector3(length, 0.006, th), Vector3(length, high - slope, th), Vector3(length, high - slope, -th), Vector3.RIGHT)
	for i in teeth:
		var a := length * i / teeth
		var c := length * (i + 1) / teeth
		var tip := Vector3(a + (c - a) * 0.3, -0.0015, th * (1.2 if i % 2 == 0 else -1.2))
		for sz: float in [-1.0, 1.0]:
			b.tri(Vector3(a, 0.006, th * sz), Vector3(c, 0.006, th * sz), tip, Vector3(0, 0, sz), Vector3(0, 0, sz), Vector3(0, 0, sz))
	_put(n, b, Mats.metal(0.33, Color(0.66, 0.67, 0.69)))
	var r := MeshKit.new()
	r.box(Vector3(length / 2 + 0.002, high - slope * 0.5 + 0.003, 0), Vector3(length + 0.012, 0.021 if tier == 0 else 0.012, 0.0145), Basis(Vector3.BACK, -atan(slope / length)), 0.005)
	_put(n, r, Mats.brass())
	if tier > 0:   # gerader, langer Griff
		_grip(n, Transform3D(Basis(Vector3.BACK, -PI / 2) * Basis().scaled(Vector3(1.1, 1, 1.1)), Vector3(0.0, high * 0.55, 0)), 0.30, Mats.TONES[1] * 0.8)
		return
	var p := PackedVector3Array()
	for q: Vector2 in [Vector2(0.012, -0.004), Vector2(-0.032, -0.016), Vector2(-0.082, -0.012), Vector2(-0.103, 0.022), Vector2(-0.094, 0.070), Vector2(-0.104, 0.112), Vector2(-0.070, 0.138), Vector2(-0.020, 0.134), Vector2(0.018, 0.116), Vector2(0.016, 0.060)]:
		p.append(Vector3(q.x, q.y, 0))
	var curve := Curve3D.new()
	for q in p.size() + 1:
		var tangent := (p[(q + 1) % p.size()] - p[(q - 1 + p.size()) % p.size()]) * 0.17
		curve.add_point(p[q % p.size()], -tangent, tangent)
	var path := curve.tessellate_even_length(4, 0.008)
	path.remove_at(path.size() - 1)
	var w := MeshKit.new()
	w.tube(path, 0.0182, 18, true)
	w.box(Vector3(0.022, 0.056, 0), Vector3(0.062, 0.112, 0.031), Basis(), 0.009)
	_put(n, w, _oak())
	var s := MeshKit.new()
	for y: float in [0.026, 0.082]:
		s.xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.030, y, 0))
		s.lathe(Vector3(), [Vector2(0, -0.0185), Vector2(0.0095, -0.0165), Vector2(0.0095, 0.0165), Vector2(0, 0.0185)], 24)
	_put(n, s, Mats.brass())
	var ring := MeshKit.new()
	ring.xf = Transform3D(Basis(Vector3.BACK, 0.12), Vector3(-0.0965, 0.09, 0))
	ring.lathe(Vector3(), [Vector2(0.017, -0.0045), Vector2(0.0200, -0.003), Vector2(0.0200, 0.003), Vector2(0.017, 0.0045)], 32)
	_put(n, ring, Mats.paint(Mats.TONES[1] * 0.8, 0.55))


static func _driver(n: Node3D, tier: int) -> void:
	var k := Transform3D(Basis().scaled(Vector3.ONE * 1.22), Vector3())
	_grip(n, k * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.122, 0)), 0.135, Mats.TONES[2] * 0.8)
	var c := MeshKit.new()
	c.lathe(Vector3(), [Vector2(0.0085, 0.105), Vector2(0.0138, 0.112), Vector2(0.0138, 0.124)], 32)
	if tier > 0:   # Ratschenkopf mit Rändelring
		c.lathe(Vector3(), [Vector2(0.009, 0.082), Vector2(0.019, 0.086), Vector2(0.0205, 0.092), Vector2(0.0205, 0.106), Vector2(0.018, 0.112), Vector2(0.010, 0.114)], 32)
	_put(n, c, Mats.dark(), k)
	var s := MeshKit.new()
	s.lathe(Vector3(), [Vector2(0.0068, 0.107), Vector2(0.0068, 0.026), Vector2(0.0060, 0.018)].map(func(q: Vector2) -> Vector2: return q), 24)
	s.box(Vector3(0, 0.0095, 0), Vector3(0.0105, 0.019, 0.0028), Basis(), 0.0006)
	_put(n, s, Mats.bright(), k)
	if tier > 0:
		var g := MeshKit.new()
		for i in 20:
			var a := TAU * i / 20
			g.box(Vector3(cos(a) * 0.0205, 0.099, sin(a) * 0.0205), Vector3(0.003, 0.012, 0.003), Basis(Vector3.UP, -a), 0.0005)
		_put(n, g, Mats.brass(), k)


# --- Elektrische Werkzeuge: Gehäuse in der Farbe der Tätigkeit, Griffe aus dunklem Gummi ---

static func _shell(act: int) -> StandardMaterial3D:
	return Mats.paint(Mats.TONES[act].lerp(Color(0.5, 0.5, 0.5), 0.12) * 0.8, 0.38)


static func _rubber() -> StandardMaterial3D:
	return Mats.paint(Color(0.045, 0.047, 0.055), 0.72)


static func _spin(n: Node3D, at: Vector3) -> Node3D:
	var s := Node3D.new()
	s.name = "Spin"
	s.position = at
	n.add_child(s)
	return s


## Liegendes Drehteil entlang x
static func _along_x(m: MeshKit, at: Vector3, pr: Array, sides := 28) -> void:
	m.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5), at)
	m.lathe(Vector3(), pr, sides)
	m.xf = Transform3D()


## Schlagfläche bei x = -FACE, Pistolengriff nach unten
static func _electric_hammer(n: Node3D) -> void:
	var tip := MeshKit.new()
	_along_x(tip, Vector3(-FACE, 0, 0), [Vector2(0, 0), Vector2(0.030, 0.002), Vector2(0.031, 0.016), Vector2(0.012, 0.026), Vector2(0.010, 0.075)])
	_put(n, tip, Mats.bright())
	var d := MeshKit.new()
	_along_x(d, Vector3(-0.036, 0, 0), [Vector2(0.014, 0), Vector2(0.024, 0.006), Vector2(0.026, 0.040), Vector2(0.034, 0.050)])
	d.box(Vector3(0.150, -0.085, 0), Vector3(0.040, 0.125, 0.036), Basis(Vector3.BACK, 0.16), 0.014)
	d.box(Vector3(0.112, -0.052, 0), Vector3(0.014, 0.030, 0.018), Basis(Vector3.BACK, 0.16), 0.005)
	for i in 4:
		d.box(Vector3(0.115 + i * 0.016, 0.012, 0), Vector3(0.006, 0.030, 0.088), Basis(), 0.002)
	var s := MeshKit.new()
	_along_x(s, Vector3(0.012, 0, 0), [Vector2(0.034, 0), Vector2(0.040, 0.010), Vector2(0.041, 0.150), Vector2(0.030, 0.176), Vector2(0, 0.180)])
	d.box(Vector3(0.156, -0.170, 0), Vector3(0.108, 0.044, 0.068), Basis(), 0.009)
	s.box(Vector3(0.156, -0.156, 0), Vector3(0.112, 0.012, 0.072), Basis(), 0.004)
	_put(n, d, _rubber())
	_put(n, s, _shell(Plan.HAMMER))


## Schwerer Abbruchhammer mit Bügelgriff hinten
static func _jackhammer(n: Node3D) -> void:
	var tip := MeshKit.new()
	_along_x(tip, Vector3(-FACE, 0, 0), [Vector2(0, 0), Vector2(0.040, 0.002), Vector2(0.041, 0.018), Vector2(0.016, 0.032), Vector2(0.015, 0.110)])
	for z: float in [-0.022, 0.022]:
		tip.tube(MeshKit.seg(Vector3(0.05, 0.052, z), Vector3(0.25, 0.052, z)), 0.007, 10)
	_put(n, tip, Mats.bright())
	var d := MeshKit.new()
	_along_x(d, Vector3(0.0, 0, 0), [Vector2(0.020, 0), Vector2(0.036, 0.008), Vector2(0.038, 0.050), Vector2(0.050, 0.062)])
	d.tube(MeshKit.seg(Vector3(0.375, 0, -0.075), Vector3(0.375, 0, 0.075)), 0.0175, 16)
	for z: float in [-0.075, 0.075]:
		d.tube(PackedVector3Array([Vector3(0.27, 0, z * 0.45), Vector3(0.32, 0, z), Vector3(0.375, 0, z)]), 0.013, 12)
		Robot._ball(d, Vector3(0.375, 0, z), 0.0178)
	for i in 5:
		_along_x(d, Vector3(0.115 + i * 0.024, 0, 0), [Vector2(0.045, 0), Vector2(0.0565, 0.002), Vector2(0.0565, 0.008), Vector2(0.045, 0.010)])
	_put(n, d, _rubber())
	var s := MeshKit.new()
	_along_x(s, Vector3(0.060, 0, 0), [Vector2(0.046, 0), Vector2(0.053, 0.010), Vector2(0.053, 0.180), Vector2(0.060, 0.190), Vector2(0.058, 0.225), Vector2(0.030, 0.240), Vector2(0, 0.241)])
	_put(n, s, _shell(Plan.HAMMER))


## Elektrische Sägen: Schnittpunkt im Ursprung, Bodenplatte bei y = 0, Vorschub nach +x
static func _jigsaw(n: Node3D) -> void:
	var steel := MeshKit.new()
	steel.box(Vector3(-0.030, 0.003, 0), Vector3(0.175, 0.005, 0.074), Basis(), 0.002)
	steel.box(Vector3(0.0, 0.022, 0), Vector3(0.016, 0.040, 0.016), Basis(), 0.004)
	_put(n, steel, Mats.bright())
	var blade := MeshKit.new()
	blade.box(Vector3(0, -0.018, 0), Vector3(0.0085, 0.070, 0.0016), Basis(), 0.0004)
	for i in 9:
		blade.box(Vector3(0.0050, -0.048 + i * 0.006, 0), Vector3(0.004, 0.004, 0.0022), Basis(Vector3.BACK, PI * 0.25), 0.0004)
	_put(_spin(n, Vector3()), blade, Mats.bright())
	var s := MeshKit.new()
	s.box(Vector3(-0.040, 0.064, 0), Vector3(0.150, 0.066, 0.064), Basis(), 0.018)
	s.box(Vector3(0.012, 0.100, 0), Vector3(0.046, 0.090, 0.056), Basis(Vector3.BACK, 0.22), 0.016)
	s.box(Vector3(-0.112, 0.108, 0), Vector3(0.036, 0.095, 0.046), Basis(Vector3.BACK, -0.20), 0.013)
	_put(n, s, _shell(Plan.SAW))
	var d := MeshKit.new()
	d.box(Vector3(-0.052, 0.150, 0), Vector3(0.150, 0.034, 0.036), Basis(), 0.014)
	d.box(Vector3(-0.150, 0.082, 0), Vector3(0.050, 0.072, 0.062), Basis(), 0.009)
	d.box(Vector3(-0.012, 0.130, 0), Vector3(0.030, 0.012, 0.018), Basis(), 0.005)
	_put(n, d, _rubber())


static func _circular_saw(n: Node3D) -> void:
	var c := Vector3(0.0, 0.040, 0)
	var steel := MeshKit.new()
	for z: float in [-0.045, 0.030]:
		steel.box(Vector3(-0.030, 0.003, z), Vector3(0.250, 0.005, 0.060 if z < 0.0 else 0.032), Basis(), 0.002)
	_put(n, steel, Mats.bright())
	var disc := MeshKit.new()
	disc.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3())
	disc.lathe(Vector3(), [Vector2(0, -0.0012), Vector2(0.076, -0.0012), Vector2(0.076, 0.0012), Vector2(0, 0.0012)], 48)
	disc.lathe(Vector3(), [Vector2(0, -0.006), Vector2(0.014, -0.006), Vector2(0.014, 0.006), Vector2(0, 0.006)], 20)
	disc.xf = Transform3D()
	for i in 24:
		var a := TAU * i / 24.0
		disc.box(Vector3(cos(a), sin(a), 0) * 0.077, Vector3(0.008, 0.006, 0.0034), Basis(Vector3.BACK, a + 0.5), 0.0006)
	_put(_spin(n, c), disc, Mats.bright())
	var s := MeshKit.new()          # Haube über der oberen Hälfte
	var arc := PackedVector3Array()
	for i in 17:
		var a := lerpf(-0.10, PI + 0.10, i / 16.0)
		arc.append(c + Vector3(cos(a), sin(a), 0) * 0.076)
	s.tube(arc, 0.0135, 12)
	for z: float in [-0.012, 0.012]:
		for i in 16:
			var a: Vector3 = arc[i]
			var b: Vector3 = arc[i + 1]
			var nz := Vector3(0, 0, signf(z))
			s.tri(c + Vector3(0, 0, z), a + Vector3(0, 0, z), b + Vector3(0, 0, z), nz, nz, nz)
	_put(n, s, _shell(Plan.SAW))
	var d := MeshKit.new()
	d.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c + Vector3(-0.005, 0.022, -0.010))      # Motor an der Seite
	d.lathe(Vector3(), [Vector2(0.036, 0), Vector2(0.040, 0.008), Vector2(0.038, 0.075), Vector2(0.028, 0.085), Vector2(0, 0.086)], 28)
	d.xf = Transform3D()
	d.tube(PackedVector3Array([Vector3(-0.080, 0.075, -0.012), Vector3(-0.135, 0.105, -0.012), Vector3(-0.125, 0.150, -0.012), Vector3(-0.070, 0.165, -0.012), Vector3(0.010, 0.150, -0.012), Vector3(0.030, 0.118, -0.012)]), 0.0165, 14)
	_put(n, d, _rubber())


## Bit im Ursprung, Gehäuse entlang +y, Griff nach +z
static func _power_driver(n: Node3D, tier: int) -> void:
	var long := 0.0 if tier == 2 else -0.022          # der Schlagschrauber ist kürzer und bulliger
	var fat := 1.0 if tier == 2 else 1.14
	var turn := _spin(n, Vector3())
	var bit := MeshKit.new()
	bit.lathe(Vector3(), [Vector2(0.002, 0), Vector2(0.0058, 0.010), Vector2(0.0058, 0.070)], 8)
	_put(turn, bit, Mats.bright())
	var chuck := MeshKit.new()
	if tier == 2:
		chuck.lathe(Vector3(), [Vector2(0.009, 0.048), Vector2(0.019, 0.062), Vector2(0.022, 0.066), Vector2(0.022, 0.092), Vector2(0.026, 0.096)], 28)
		for i in 10:
			var a := TAU * i / 10.0
			chuck.box(Vector3(cos(a) * 0.022, 0.079, sin(a) * 0.022), Vector3(0.003, 0.022, 0.004), Basis(Vector3.UP, -a), 0.001)
	else:
		chuck.lathe(Vector3(), [Vector2(0.008, 0.040), Vector2(0.013, 0.043), Vector2(0.013, 0.056), Vector2(0.024, 0.066), Vector2(0.031, 0.078)], 28)
	_put(turn, chuck, Mats.dark())
	var s := MeshKit.new()
	s.lathe(Vector3(0, 0.094 + long, 0), [Vector2(0.026, 0), Vector2(0.034 * fat, 0.008), Vector2(0.035 * fat, 0.100), Vector2(0.030 * fat, 0.122)], 32)
	s.box(Vector3(0, 0.165 + long, 0.196), Vector3(0.080, 0.112, 0.014), Basis(), 0.004)
	_put(n, s, _shell(Plan.SCREW))
	var d := MeshKit.new()
	d.lathe(Vector3(0, 0.212 + long, 0), [Vector2(0.031 * fat, 0), Vector2(0.026 * fat, 0.016), Vector2(0, 0.019)], 28)
	d.box(Vector3(0, 0.172 + long, 0.105), Vector3(0.036, 0.044, 0.165), Basis(Vector3.RIGHT, -0.06), 0.014)
	d.box(Vector3(0, 0.146 + long, 0.055), Vector3(0.016, 0.014, 0.030), Basis(), 0.005)
	d.box(Vector3(0, 0.165 + long, 0.215), Vector3(0.076, 0.106, 0.040), Basis(), 0.009)
	_put(n, d, _rubber())
	if tier > 2:
		var b := MeshKit.new()
		b.lathe(Vector3(0, 0.110 + long, 0), [Vector2(0.036, 0), Vector2(0.0415, 0.002), Vector2(0.0415, 0.008), Vector2(0.036, 0.010)], 32)
		_put(n, b, Mats.brass())
