class_name Shapes
extends RefCounted
## Baut die Modelle der Bauteile aus ihren Maßen. Gleiche Teile teilen sich ein Modell.

static var _cache := {}


## holo: ohne den Mörtelkern, der im durchsichtigen Hologramm stören würde
static func body(p: Plan.Part, holo := false) -> Mesh:
	var varied := p.shape == &"stone" or p.shape == &"slates"
	holo = p.shape == &"stone" and (holo or not p.cuts.is_empty())      # an einer Schnittfläche steht kein Mörtel über
	var key := "%s%s%d%s" % [p.shape, p.size, p.variant if varied else 0, holo]
	if not _cache.has(key):
		_cache[key] = _make(p, holo)
	return _cache[key]


static func _make(p: Plan.Part, holo: bool) -> Mesh:
	var m := MeshKit.new()
	var s := p.size
	match p.shape:
		&"stone":
			m.box(Vector3(), s, Basis(), 0.014)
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
		&"arch":
			_arch(m, s)
		&"slates":
			_slates(m, s, p.variant)
		&"cap":
			var tilt := Plan.PITCH
			for side: float in [-1.0, 1.0]:      # gekantetes Blech
				m.box(Vector3(side * 0.115, -0.055, 0), Vector3(0.31, 0.018, s.z), Basis(Vector3.BACK, -side * tilt), 0.004)
			m.box(Vector3(0, 0.038, 0), Vector3(0.05, 0.03, s.z), Basis(), 0.004)
		&"frame":
			_frame(m, s)
		&"door":
			for i in 8:      # schmale Lamellen mit Schattenfuge
				m.box(Vector3(-s.x * 0.5 + s.x * (i + 0.5) / 8.0, 0, 0), Vector3(s.x / 8.0 - 0.008, s.y, 0.045), Basis(), 0.004, Vector2(i * 0.7, i * 0.3))
			m.box(Vector3(), Vector3(s.x - 0.02, s.y - 0.02, 0.030), Basis(), 0.004)
			for z: float in [-1.0, 1.0]:      # Griffleiste
				m.box(Vector3(s.x * 0.5 - 0.13, 0, z * 0.052), Vector3(0.035, 1.10, 0.024), Basis(), 0.006)
				for y: float in [-0.45, 0.45]:
					m.box(Vector3(s.x * 0.5 - 0.13, y, z * 0.032), Vector3(0.022, 0.03, 0.03), Basis(), 0.003)
		&"girder":
			girder(m, s)
		&"sheet":
			sheet(m, s)
		&"glass":
			for z: float in [-1.0, 1.0]:
				var h := s * 0.5
				m.quad(Vector3(-h.x, -h.y, z * h.z), Vector3(h.x, -h.y, z * h.z), Vector3(h.x, h.y, z * h.z), Vector3(-h.x, h.y, z * h.z), Vector3(0, 0, z))
	return m.mesh()


## Schweißnaht mit Schuppen, vom Ursprung aus entlang +y
static func bead(length: float) -> Mesh:
	var m := MeshKit.new()
	var line := []
	var n := maxi(3, roundi(length / 0.012))
	for i in n + 1:
		var y := length * i / n
		line.append(Vector2(0.0075, y))
		if i < n:
			line.append(Vector2(0.0110, y + length / n * 0.55))
	m.lathe(Vector3.ZERO, line, 10)
	return m.mesh()


## Doppel-T-Träger entlang x, um seine Mitte
static func girder(m: MeshKit, s: Vector3) -> void:
	var t := 0.018
	for y: float in [-1.0, 1.0]:
		m.box(Vector3(0, y * (s.y - t) * 0.5, 0), Vector3(s.x, t, s.z), Basis(), 0.003)
	m.box(Vector3(), Vector3(s.x, s.y - t * 2.0, 0.014), Basis(), 0.002)
	for x: float in [-1.0, 1.0]:                # Kopfplatten
		m.box(Vector3(x * (s.x * 0.5 - 0.007), 0, 0), Vector3(0.014, s.y, s.z), Basis(), 0.002)


## Stahlplatte in der xy-Ebene mit gekantetem Rand und zwei Sicken
static func sheet(m: MeshKit, s: Vector3) -> void:
	m.box(Vector3(), Vector3(s.x - 0.01, s.y - 0.01, 0.010), Basis(), 0.002)
	for q: float in [-1.0, 1.0]:
		m.box(Vector3(q * (s.x * 0.5 - 0.014), 0, 0), Vector3(0.028, s.y, s.z), Basis(), 0.005)
		m.box(Vector3(0, q * (s.y * 0.5 - 0.014), 0), Vector3(s.x - 0.05, 0.028, s.z), Basis(), 0.005)
		m.box(Vector3(q * s.x * 0.17, 0, 0), Vector3(0.05, s.y - 0.16, s.z * 0.75), Basis(), 0.008)


## Brett oder Steinplatte mit gewölbter Oberkante. In der Mitte s.y hoch, an den Enden halb so hoch
static func _arch(m: MeshKit, s: Vector3) -> void:
	var h := s * 0.5
	var n := 28
	for i in n:
		var a := Vector2(-h.x + s.x * i / n, 0)
		var b := Vector2(-h.x + s.x * (i + 1) / n, 0)
		a.y = h.y * (1.0 - a.x * a.x / (h.x * h.x))
		b.y = h.y * (1.0 - b.x * b.x / (h.x * h.x))
		for f: float in [-1.0, 1.0]:
			m.quad(Vector3(a.x, -h.y, h.z * f), Vector3(b.x, -h.y, h.z * f), Vector3(b.x, b.y, h.z * f), Vector3(a.x, a.y, h.z * f), Vector3(0, 0, f), Vector2(a.x, -h.y), Vector2(b.x, -h.y), b, a)
		var up := (b - a).orthogonal().normalized()
		if up.y < 0.0:
			up = -up
		m.quad(Vector3(a.x, a.y, -h.z), Vector3(b.x, b.y, -h.z), Vector3(b.x, b.y, h.z), Vector3(a.x, a.y, h.z), Vector3(up.x, up.y, 0), Vector2(a.x, -h.z), Vector2(b.x, -h.z), Vector2(b.x, h.z), Vector2(a.x, h.z))
	m.quad(Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z), Vector3.DOWN, Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z))
	for x: float in [-1.0, 1.0]:
		m.quad(Vector3(x * h.x, -h.y, -h.z), Vector3(x * h.x, 0, -h.z), Vector3(x * h.x, 0, h.z), Vector3(x * h.x, -h.y, h.z), Vector3(x, 0, 0), Vector2(-h.y, -h.z), Vector2(0, -h.z), Vector2(0, h.z), Vector2(-h.y, h.z))


## Was beim Sägen abfällt, um seine eigene Mitte herum gebaut. Beim Bogen das passende Gegenstück.
static func offcut(p: Plan.Part, cut: Dictionary) -> Mesh:
	if cut.mode == &"curve":
		var key := "gegen%s" % p.size
		if not _cache.has(key):
			var m := MeshKit.new()
			_counter_arch(m, p.size)
			_cache[key] = m.mesh()
		return _cache[key]
	return box(offcut_size(p, cut))


static func offcut_size(p: Plan.Part, cut: Dictionary) -> Vector3:
	match cut.mode:
		&"curve": return Vector3(p.size.x, p.size.y * 0.5 + OVER, p.size.z)
		&"cross":
			var size := p.size - Vector3.ONE * 0.004
			size[cut.dir.abs().max_axis_index()] = cut.stub
			return size
	var strip := Vector3.ONE * 0.04
	var axis: int = (cut.b - cut.a).abs().max_axis_index()
	strip[axis] = p.size[axis] * 0.9
	return strip


## Mitte des Abschnitts, solange er noch am Teil hängt
static func offcut_at(p: Plan.Part, cut: Dictionary) -> Vector3:
	match cut.mode:
		&"curve": return Vector3(0, (p.size.y * 0.5 + OVER) * 0.5, 0)
		&"cross": return cut.dir * (p.size[cut.dir.abs().max_axis_index()] * 0.5 + cut.stub * 0.5 + 0.002)
	return (cut.a + cut.b) * 0.5 + cut.dir * 0.08 + Vector3.UP * 0.03


const OVER := 0.07        ## so viel Rohling steht über dem Scheitel des Bogens


static func _counter_arch(m: MeshKit, s: Vector3) -> void:
	var h := s * 0.5
	var mid := (h.y + OVER) * 0.5
	var top := h.y + OVER - mid
	var n := 28
	for i in n:
		var a := Vector2(-h.x + s.x * i / n, 0)
		var b := Vector2(-h.x + s.x * (i + 1) / n, 0)
		a.y = h.y * (1.0 - a.x * a.x / (h.x * h.x)) - mid + 0.002
		b.y = h.y * (1.0 - b.x * b.x / (h.x * h.x)) - mid + 0.002
		for f: float in [-1.0, 1.0]:
			m.quad(Vector3(a.x, a.y, h.z * f), Vector3(b.x, b.y, h.z * f), Vector3(b.x, top, h.z * f), Vector3(a.x, top, h.z * f), Vector3(0, 0, f), a, b, Vector2(b.x, top), Vector2(a.x, top))
		var down := (b - a).orthogonal().normalized()
		if down.y > 0.0:
			down = -down
		m.quad(Vector3(a.x, a.y, -h.z), Vector3(b.x, b.y, -h.z), Vector3(b.x, b.y, h.z), Vector3(a.x, a.y, h.z), Vector3(down.x, down.y, 0), Vector2(a.x, -h.z), Vector2(b.x, -h.z), Vector2(b.x, h.z), Vector2(a.x, h.z))
	m.quad(Vector3(-h.x, top, -h.z), Vector3(h.x, top, -h.z), Vector3(h.x, top, h.z), Vector3(-h.x, top, h.z), Vector3.UP, Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z))
	for x: float in [-1.0, 1.0]:
		m.quad(Vector3(x * h.x, -mid, -h.z), Vector3(x * h.x, top, -h.z), Vector3(x * h.x, top, h.z), Vector3(x * h.x, -mid, h.z), Vector3(x, 0, 0), Vector2(-mid, -h.z), Vector2(top, -h.z), Vector2(top, h.z), Vector2(-mid, h.z))


static func _frame(m: MeshKit, s: Vector3) -> void:
	var w := 0.075
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * (s.x - w) * 0.5, 0, 0), Vector3(w, s.y, s.z))
	for y: float in [-1.0, 1.0]:
		m.box(Vector3(0, y * (s.y - w) * 0.5, 0), Vector3(s.x - w * 2.0, w, s.z))
	m.box(Vector3(), Vector3(0.05, s.y - w * 2.0, 0.09))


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


## Drei überlappende Reihen großer, ebener Platten, von Reihe zu Reihe halb versetzt
static func _slates(m: MeshKit, s: Vector3, variant: int) -> void:
	var l := s.x / 3.0
	for row in 3:
		var edges: Array[float] = [0.0, 0.5, 1.0]
		if row % 2 == 1:
			edges = [0.0, 0.25, 0.75, 1.0]
		for i in edges.size() - 1:
			var a := -s.z * 0.5 + edges[i] * s.z
			var b := -s.z * 0.5 + edges[i + 1] * s.z
			m.box(Vector3(s.x * 0.5 - (row + 0.5) * l, 0.008, (a + b) * 0.5), Vector3(l + 0.045, 0.014, b - a - 0.006), Basis(Vector3.BACK, -0.055), 0.003, Vector2(variant * 0.37 + i * 0.61, row * 0.43))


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
