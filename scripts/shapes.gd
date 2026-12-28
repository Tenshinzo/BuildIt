class_name Shapes
extends RefCounted
## Baut die Modelle der Bauteile aus ihren Maßen. Gleiche Teile teilen sich ein Modell.

static var _cache := {}


## holo: ohne den Mörtelkern, der im durchsichtigen Hologramm stören würde
static func body(p: Plan.Part, holo := false) -> Mesh:
	var varied := p.shape == &"stone" or p.shape == &"slates"
	holo = holo and p.shape == &"stone"
	var key := "%s%s%d%s" % [p.shape, p.size, p.variant if varied else 0, holo]
	if not _cache.has(key):
		_cache[key] = _make(p, holo)
	return _cache[key]


static func _make(p: Plan.Part, holo: bool) -> Mesh:
	var m := MeshKit.new()
	var s := p.size
	match p.shape:
		&"stone":
			m.stone(s, p.variant * 17 + 3)
			if not holo:      # Mörtel, der die Fugen zum Nachbarn schließt
				var core := s + Vector3.ONE * 0.05
				core.y = s.y + 0.012
				core[0 if s.x < s.z else 2] = minf(s.x, s.z) - 0.10
				m.box(Vector3(), core)
		&"panel":
			m.box(Vector3(), s, Basis(), 0.01)
		&"beam":
			m.box(Vector3(), s, Basis(), 0.012)
		&"plank":
			m.box(Vector3(), s, Basis(), 0.005)
		&"gable":
			m.prism(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(0, s.y)]), s.z)
		&"birdfront", &"birdback":
			_bird_wall(m, s, 0.085 if p.shape == &"birdfront" else 0.0)
		&"slates":
			_slates(m, s, p.variant)
		&"cap":
			var tilt := Plan.PITCH
			for side: float in [-1.0, 1.0]:
				m.box(Vector3(side * 0.10, -0.03, 0), Vector3(0.27, 0.025, s.z), Basis(Vector3.BACK, -side * tilt), 0.006)
			m.tube(MeshKit.seg(Vector3(0, 0.045, -s.z * 0.5), Vector3(0, 0.045, s.z * 0.5)), 0.035, 12)
		&"frame":
			_frame(m, s)
		&"door":
			for i in 5:
				m.box(Vector3(-s.x * 0.5 + s.x * (i + 0.5) / 5.0, 0, 0), Vector3(s.x / 5.0 - 0.004, s.y, 0.045), Basis(), 0.006, Vector2(i * 0.7, i * 0.3))
			for y: float in [-0.72, 0.72]:
				m.box(Vector3(0, y, 0.034), Vector3(s.x - 0.08, 0.16, 0.028), Basis(), 0.006)
			m.box(Vector3(0, 0, 0.034), Vector3(0.12, 1.55, 0.026), Basis(Vector3.BACK, 0.52), 0.006)
		&"glass":
			for z: float in [-1.0, 1.0]:
				var h := s * 0.5
				m.quad(Vector3(-h.x, -h.y, z * h.z), Vector3(h.x, -h.y, z * h.z), Vector3(h.x, h.y, z * h.z), Vector3(-h.x, h.y, z * h.z), Vector3(0, 0, z))
	return m.mesh()


static func _frame(m: MeshKit, s: Vector3) -> void:
	var w := 0.075
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * (s.x - w) * 0.5, 0, 0), Vector3(w, s.y, s.z))
	for y: float in [-1.0, 1.0]:
		m.box(Vector3(0, y * (s.y - w) * 0.5, 0), Vector3(s.x - w * 2.0, w, s.z))
	m.box(Vector3(), Vector3(0.05, s.y - w * 2.0, 0.09))
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * 0.40, 0.18, 0), Vector3(0.74, 0.035, 0.06))


## Giebelwand des Vogelhauses, mit rundem Loch oder ohne
static func _bird_wall(m: MeshKit, s: Vector3, hole: float) -> void:
	var h := s * 0.5
	var eave := h.y - h.x * tan(Plan.PITCH)
	var edge := PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, eave), Vector2(0, h.y), Vector2(-h.x, eave)])
	var c := Vector2(0, -0.01)
	var angles: Array[float] = []
	for i in 40:
		angles.append(TAU * i / 40.0)
	for q in edge:       # Ecken genau treffen
		angles.append(fposmod((q - c).angle(), TAU))
	angles.sort()
	var rim := PackedVector2Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		for i in 5:
			var hit: Variant = Geometry2D.segment_intersects_segment(c, c + d * 3.0, edge[i], edge[(i + 1) % 5])
			if hit != null:
				rim.append(hit)
				break
		if rim.size() < angles.find(a) + 1:
			rim.append(c + d * h.x)
	var z := h.z
	for i in angles.size():
		var j := (i + 1) % angles.size()
		var a := rim[i]
		var b := rim[j]
		if a.distance_to(b) < 0.0005:
			continue
		var p := c + Vector2.from_angle(angles[i]) * hole
		var q := c + Vector2.from_angle(angles[j]) * hole
		for f: float in [-1.0, 1.0]:
			m.quad(Vector3(p.x, p.y, z * f), Vector3(a.x, a.y, z * f), Vector3(b.x, b.y, z * f), Vector3(q.x, q.y, z * f), Vector3(0, 0, f), p, a, b, q)
		var n := (b - a).orthogonal().normalized()
		if n.dot(a - c) < 0.0:
			n = -n
		m.quad(Vector3(a.x, a.y, -z), Vector3(b.x, b.y, -z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(n.x, n.y, 0), a, b, b + Vector2(0, 0.05), a + Vector2(0, 0.05))
		if hole > 0.0:
			var o := -Vector2.from_angle((angles[i] + angles[j]) * 0.5 if j > 0 else (angles[i] + TAU) * 0.5)
			m.quad(Vector3(p.x, p.y, -z), Vector3(q.x, q.y, -z), Vector3(q.x, q.y, z), Vector3(p.x, p.y, z), Vector3(o.x, o.y, 0), p, q, q + Vector2(0, 0.05), p + Vector2(0, 0.05))


## Drei überlappende Reihen Schiefer, jeder Schindel ein eigenes Feld der Textur
static func _slates(m: MeshKit, s: Vector3, variant: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = variant * 31 + 5
	for row in 3:
		for i in 4:
			var w := s.z / 4.0
			var l := s.x / 3.0
			var c := Vector3(s.x * 0.5 - (row + 0.5) * l, 0.006 + r.randf() * 0.005, -s.z * 0.5 + (i + 0.5) * w)
			var b := Basis(Vector3.BACK, -0.055 + r.randf_range(-0.008, 0.008)) * Basis(Vector3.UP, r.randf_range(-0.012, 0.012))
			var h := Vector3((l + 0.05) * 0.5, 0.007, (w - 0.006) * 0.5)
			var u := Vector2(r.randi_range(0, 7) * 0.125 + 0.006, r.randi_range(0, 3) * 0.25 + 0.006)
			var d := 0.113
			var at := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x * h.x, y * h.y, z * h.z)
			m.quad(at.call(-1, 1, -1), at.call(1, 1, -1), at.call(1, 1, 1), at.call(-1, 1, 1), b.y, u, u + Vector2(0, d), u + Vector2(d, d), u + Vector2(d, 0))
			m.quad(at.call(-1, -1, -1), at.call(1, -1, -1), at.call(1, -1, 1), at.call(-1, -1, 1), -b.y, u, u + Vector2(0, d), u + Vector2(d, d), u + Vector2(d, 0))
			var e := Vector2(0.02, 0.02)
			m.quad(at.call(1, -1, -1), at.call(1, 1, -1), at.call(1, 1, 1), at.call(1, -1, 1), b.x, u, u + e, u + e, u)
			for z: float in [-1.0, 1.0]:
				m.quad(at.call(-1, -1, z), at.call(1, -1, z), at.call(1, 1, z), at.call(-1, 1, z), b.z * z, u, u + e, u + e, u)


static func screw() -> Mesh:
	if not _cache.has("screw"):
		var m := MeshKit.new()
		var r := 0.013
		m.lathe(Vector3(), [Vector2(0, -0.055), Vector2(r * 0.4, -0.045), Vector2(r * 0.42, -0.001), Vector2(r, -0.001), Vector2(r, 0.002), Vector2(r * 0.8, 0.006), Vector2(0, 0.007)], 12)
		m.box(Vector3(0, 0.0068, 0), Vector3(r * 1.3, 0.0012, 0.0028), Basis(), 0.0001)
		_cache["screw"] = m.mesh()
	return _cache["screw"]


static func plate(size: Vector3) -> Mesh:
	var key := "plate%s" % size
	if not _cache.has(key):
		var m := MeshKit.new()
		m.box(Vector3(), size, Basis(), 0.003)
		_cache[key] = m.mesh()
	return _cache[key]


## Alle Schrauben und Beschläge eines fertigen Teils in einem Modell, spart Zeichenaufrufe
static func hardware(p: Plan.Part) -> Mesh:
	var key := "hw%s%s%d" % [p.label, p.size, hash([p.screws, p.plates])]
	if not _cache.has(key):
		var st := SurfaceTool.new()
		for x in p.screws:
			st.append_from(screw(), 0, x)
		for q in p.plates:
			st.append_from(plate(q[1]), 0, q[0])
		_cache[key] = st.commit()
	return _cache[key]


static func box(size: Vector3, bevel := 0.004) -> Mesh:
	var key := "box%s" % size
	if not _cache.has(key):
		var m := MeshKit.new()
		m.box(Vector3(), size, Basis(), bevel)
		_cache[key] = m.mesh()
	return _cache[key]
