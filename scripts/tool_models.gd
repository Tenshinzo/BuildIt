class_name ToolModels
extends RefCounted
## Die Werkzeugfamilie aus dem Moodboard: gleicher Eichengriff, Messingzwinge, brünierter Stahl,
## Farbring je Tätigkeit. Stufe 0 ist das Startwerkzeug, Stufe 1 das gekaufte.
## Hammer: Schlagfläche bei x = -FACE. Säge: Zähne bei y = 0, Blatt entlang +x. Schrauber: Spitze bei y = 0.

const FACE := 0.104


static func make(act: int, tier: int) -> Node3D:
	var n := Node3D.new()
	match act:
		Plan.HAMMER: _hammer(n, tier)
		Plan.SAW: _saw(n, tier)
		Plan.SCREW: _driver(n, tier)
	return n


static func _put(n: Node3D, m: MeshKit, mat: Material, x := Transform3D()) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m.mesh()
	i.material_override = mat
	i.transform = x
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.add_child(i)


static func _oak() -> ShaderMaterial:
	return Mats.pbr("oak", {"triplanar": false, "scale": 5.0, "tint": Color(0.86, 0.76, 0.68), "rough_mul": 0.55, "normal_strength": 0.6, "vary": 0.0, "carried": true})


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
