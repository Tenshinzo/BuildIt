class_name MeshKit
extends RefCounted
## Baukasten für prozedurale Modelle, hervorgegangen aus der Look-Demo.
## Flächen sammeln, dann mesh() aufrufen. "xf" verschiebt alles, was danach kommt.

var xf := Transform3D()
var tone := Color(1, 1, 1, 1)    ## Oberfläche für alles, was danach kommt, siehe Mats.TONE_*. Weiß: das Material des Teils
var _toned := false
var _c := PackedColorArray()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _u := PackedVector2Array()


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _u
	if _toned:
		a[Mesh.ARRAY_COLOR] = _c
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.index()
	return st.commit()


## Dreht die Reihenfolge der Ecken so, dass die Fläche in Richtung ihrer Normalen zeigt.
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua := Vector2(), ub := Vector2(), uc := Vector2()) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b; b = c; c = t
		t = nb; nb = nc; nc = t
		var tu := ub; ub = uc; uc = tu
	_v.append(xf * a); _v.append(xf * b); _v.append(xf * c)
	_n.append((xf.basis * na).normalized()); _n.append((xf.basis * nb).normalized()); _n.append((xf.basis * nc).normalized())
	_u.append(ua); _u.append(ub); _u.append(uc)
	_c.append(tone); _c.append(tone); _c.append(tone)
	_toned = _toned or tone.a < 1.0


## Eine einzelne Ecke, für fertige Netze. Drei davon sind ein Dreieck.
func corner(p: Vector3, n: Vector3, u: Vector2, c: Color) -> void:
	_v.append(p)
	_n.append(n)
	_u.append(u)
	_c.append(c)
	_toned = true


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua := Vector2(0, 0), ub := Vector2(1, 0), uc := Vector2(1, 1), ud := Vector2(0, 1)) -> void:
	tri(a, b, c, n, n, n, ua, ub, uc)
	tri(a, c, d, n, n, n, ua, uc, ud)


func quads(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, ua := Vector2(0, 0), ub := Vector2(1, 0), uc := Vector2(1, 1), ud := Vector2(0, 1)) -> void:
	tri(a, b, c, na, nb, nc, ua, ub, uc)
	tri(a, c, d, na, nc, nd, ua, uc, ud)


static func seg(a: Vector3, b: Vector3, steps := 1) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in steps + 1:
		r.append(a.lerp(b, float(i) / steps))
	return r


## Quader mit gefasten Kanten. Die Holzmaserung (V) läuft entlang der längsten Seite.
func box(c: Vector3, sz: Vector3, bas := Basis(), bevel := 0.012, uv_off := Vector2.ZERO) -> void:
	var h := sz * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.45)
	var lng := 0 if sz.x >= sz.y and sz.x >= sz.z else (1 if sz.y >= sz.z else 2)
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var at := func(q: Vector3) -> Vector3: return c + bas * q
	var uv := func(q: Vector3, i: int) -> Vector2:
		var o := 3 - i - lng if i != lng else (lng + 1) % 3
		return Vector2(q[o], q[lng] if i != lng else q[(lng + 2) % 3]) + uv_off + Vector2(i * 0.31, 0)
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		for s: float in [-1.0, 1.0]:
			var q := []
			for t in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var w := Vector3()
				w[i] = s * h[i]; w[j] = t[0] * (h[j] - b); w[k] = t[1] * (h[k] - b)
				q.append(w)
			quad(at.call(q[0]), at.call(q[1]), at.call(q[2]), at.call(q[3]), bas * (ax[i] * s), uv.call(q[0], i), uv.call(q[1], i), uv.call(q[2], i), uv.call(q[3], i))
			for t: float in [-1.0, 1.0]:
				var a1 := Vector3(); a1[i] = s * h[i]; a1[j] = t * (h[j] - b)
				var a2 := Vector3(); a2[i] = s * (h[i] - b); a2[j] = t * h[j]
				var e := Vector3(); e[k] = h[k] - b
				var n0: Vector3 = bas * (ax[i] * s)
				var n1: Vector3 = bas * (ax[j] * t)
				quads(at.call(a1 - e), at.call(a1 + e), at.call(a2 + e), at.call(a2 - e), n0, n0, n1, n1, uv.call(a1 - e, i), uv.call(a1 + e, i), uv.call(a2 + e, i), uv.call(a2 - e, i))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz_: float in [-1.0, 1.0]:
				var q0 := Vector3(sx, sy, sz_) * (h - Vector3(b, b, b))
				tri(at.call(q0 + Vector3(sx * b, 0, 0)), at.call(q0 + Vector3(0, sy * b, 0)), at.call(q0 + Vector3(0, 0, sz_ * b)), bas * Vector3(sx, 0, 0), bas * Vector3(0, sy, 0), bas * Vector3(0, 0, sz_))


## Behauener Stein: abgerundeter Quader mit echter, unregelmäßiger Oberfläche.
func stone(sz: Vector3, noise_seed: int, rough := 0.012, radius := 0.035, cell := 0.085) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = noise_seed
	nz.frequency = 3.2
	nz.fractal_octaves = 3
	var h := sz * 0.5
	var inner := h - Vector3.ONE * radius
	var shape := func(p: Vector3) -> Vector3:
		var core := p.clamp(-inner, inner)
		var n := (p - core).normalized()
		var chip := maxf(0.0, nz.get_noise_3dv(p * 0.8 + Vector3(9, 3, 5)) - 0.18) * 0.10
		var corner := (p.abs() / h)
		var on_edge := smoothstep(1.55, 2.1, corner.x + corner.y + corner.z - minf(corner.x, minf(corner.y, corner.z)))
		return core + n * (radius + nz.get_noise_3dv(p) * rough - chip * on_edge - rough * 0.4)
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		var nj := maxi(3, roundi(sz[j] / cell))
		var nk := maxi(3, roundi(sz[k] / cell))
		for s: float in [-1.0, 1.0]:
			var grid := []
			for a in nj + 1:
				var row := PackedVector3Array()
				for b in nk + 1:
					var p := Vector3()
					p[i] = s * h[i]
					p[j] = lerpf(-h[j], h[j], _edge_dense(float(a) / nj))
					p[k] = lerpf(-h[k], h[k], _edge_dense(float(b) / nk))
					row.append(shape.call(p))
				grid.append(row)
			var norm := func(a: int, b: int) -> Vector3:
				var p := Vector3()
				p[i] = s * h[i]
				p[j] = lerpf(-h[j], h[j], _edge_dense(float(a) / nj))
				p[k] = lerpf(-h[k], h[k], _edge_dense(float(b) / nk))
				if a == 0 or b == 0 or a == nj or b == nk:
					return (p - p.clamp(-inner, inner)).normalized()
				var n: Vector3 = (grid[a + 1][b] - grid[a - 1][b]).cross(grid[a][b + 1] - grid[a][b - 1]).normalized() * s
				return n
			for a in nj:
				for b in nk:
					quads(grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1], norm.call(a, b), norm.call(a + 1, b), norm.call(a + 1, b + 1), norm.call(a, b + 1))


## Mehr Punkte nahe der Kanten, damit die Rundung sauber wird
static func _edge_dense(t: float) -> float:
	return lerpf(t, 0.5 - 0.5 * cos(t * PI), 0.65)


## Dreieck in der xy-Ebene mit Dicke in z, für die Giebel
func prism(p: PackedVector2Array, depth: float) -> void:
	var z := depth * 0.5
	for s: float in [-1.0, 1.0]:
		tri(Vector3(p[0].x, p[0].y, z * s), Vector3(p[1].x, p[1].y, z * s), Vector3(p[2].x, p[2].y, z * s), Vector3(0, 0, s), Vector3(0, 0, s), Vector3(0, 0, s), p[0], p[1], p[2])
	var mid := (p[0] + p[1] + p[2]) / 3.0
	for i in 3:
		var a := p[i]
		var b := p[(i + 1) % 3]
		var e := b - a
		var n := Vector2(e.y, -e.x).normalized()
		if n.dot(a - mid) < 0.0:
			n = -n
		quad(Vector3(a.x, a.y, -z), Vector3(b.x, b.y, -z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(n.x, n.y, 0), Vector2(0, 0), Vector2(e.length(), 0), Vector2(e.length(), depth), Vector2(0, depth))


func tube(p: PackedVector3Array, r: float, sides := 10, closed := false, ell := 1.0) -> void:
	var k := p.size()
	var fr := []
	var t0 := (p[1] - p[0]).normalized()
	var side := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	var length := 0.0
	for i in k:
		var t := (p[(i + 1) % k] - p[(i - 1 + k) % k]).normalized() if closed else (p[mini(i + 1, k - 1)] - p[maxi(i - 1, 0)]).normalized()
		side = (side - t * side.dot(t)).normalized()
		fr.append([side, t.cross(side).normalized(), length])
		if i < k - 1:
			length += p[i].distance_to(p[i + 1])
	for i in (k if closed else k - 1):
		var j := (i + 1) % k
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var d := [fr[i][0] * cos(a0) + fr[i][1] * sin(a0) * ell, fr[i][0] * cos(a1) + fr[i][1] * sin(a1) * ell, fr[j][0] * cos(a1) + fr[j][1] * sin(a1) * ell, fr[j][0] * cos(a0) + fr[j][1] * sin(a0) * ell]
			var l0: float = fr[i][2]
			var l1: float = fr[j][2] if j > 0 else length
			quads(p[i] + d[0] * r, p[i] + d[1] * r, p[j] + d[2] * r, p[j] + d[3] * r, d[0], d[1], d[2], d[3], Vector2(a0 * r, l0), Vector2(a1 * r, l0), Vector2(a1 * r, l1), Vector2(a0 * r, l1))


## Drehteil: Profil aus (Radius, Höhe), von unten nach oben
func lathe(c: Vector3, pr: Array, sides := 24) -> void:
	var sn := []
	for i in pr.size() - 1:
		var d: Vector2 = pr[i + 1] - pr[i]
		sn.append(Vector2(d.y, -d.x).normalized())
	for i in pr.size() - 1:
		var a: Vector2 = pr[i]
		var b: Vector2 = pr[i + 1]
		var na: Vector2 = sn[i]
		var nb: Vector2 = sn[i]
		if i > 0 and sn[i - 1].dot(sn[i]) > 0.72:
			na = (sn[i - 1] + sn[i]).normalized()
		if i < pr.size() - 2 and sn[i + 1].dot(sn[i]) > 0.72:
			nb = (sn[i + 1] + sn[i]).normalized()
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var up := Vector3.UP
			quads(c + d0 * a.x + up * a.y, c + d1 * a.x + up * a.y, c + d1 * b.x + up * b.y, c + d0 * b.x + up * b.y, d0 * na.x + up * na.y, d1 * na.x + up * na.y, d1 * nb.x + up * nb.y, d0 * nb.x + up * nb.y, Vector2(a0 * 0.02, a.y), Vector2(a1 * 0.02, a.y), Vector2(a1 * 0.02, b.y), Vector2(a0 * 0.02, b.y))


## Freiform-Drehteil: rf(winkel, y) liefert den Punkt (x, z)
func revolve(rf: Callable, y0: float, y1: float, ny := 60, sides := 64) -> void:
	var g := []
	for j in ny + 1:
		var row := PackedVector3Array()
		var y := lerpf(y0, y1, float(j) / ny)
		for i in sides:
			var q: Vector2 = rf.call(TAU * i / sides, y)
			row.append(Vector3(q.x, y, q.y))
		g.append(row)
	var no := []
	for j in ny + 1:
		var row := PackedVector3Array()
		for i in sides:
			var t: Vector3 = g[j][(i + 1) % sides] - g[j][(i - 1 + sides) % sides]
			var w: Vector3 = g[mini(j + 1, ny)][i] - g[maxi(j - 1, 0)][i]
			var q := w.cross(t).normalized()
			if q.dot(Vector3(g[j][i].x, 0, g[j][i].z)) < 0.0:
				q = -q
			row.append(q)
		no.append(row)
	for j in ny:
		for i in sides:
			var k := (i + 1) % sides
			quads(g[j][i], g[j][k], g[j + 1][k], g[j + 1][i], no[j][i], no[j][k], no[j + 1][k], no[j + 1][i], Vector2(i * 0.0018, g[j][i].y), Vector2((i + 1) * 0.0018, g[j][i].y), Vector2((i + 1) * 0.0018, g[j + 1][i].y), Vector2(i * 0.0018, g[j + 1][i].y))


func ring(c: Vector3, r: float, thick: float, sides := 24) -> void:
	var p := PackedVector3Array()
	for i in sides:
		p.append(c + Vector3(cos(TAU * i / sides) * r, 0, sin(TAU * i / sides) * r))
	tube(p, thick, 6, true)


# --- Profile: Leisten und Kassetten aus wenigen Flächen statt aus vielen Klötzen ---

## Leiste entlang x von a bis b. pr: Punkte (Höhe, Tiefe) von unten nach oben, die Fläche schaut nach +z. Beide Enden sind zu.
func run(a: float, b: float, pr: Array, back := 0.0) -> void:
	var long := 0.0
	for i in pr.size() - 1:
		var p: Vector2 = pr[i]
		var q: Vector2 = pr[i + 1]
		var d := q - p
		if d.length() < 0.00001:
			continue
		var n := Vector3(0, -d.y, d.x).normalized()
		quad(Vector3(a, p.x, p.y), Vector3(b, p.x, p.y), Vector3(b, q.x, q.y), Vector3(a, q.x, q.y), n, Vector2(long, a), Vector2(long, b), Vector2(long + d.length(), b), Vector2(long + d.length(), a))
		for e: Vector2 in [Vector2(a, -1), Vector2(b, 1)]:
			quad(Vector3(e.x, p.x, back), Vector3(e.x, p.x, p.y), Vector3(e.x, q.x, q.y), Vector3(e.x, q.x, back), Vector3(e.y, 0, 0), Vector2(back, p.x), Vector2(p.y, p.x), Vector2(q.y, q.x), Vector2(back, q.x))
		long += d.length()


## Leiste rund um ein Rechteck in der xy-Ebene, auf Gehrung. pr: Punkte (Abstand nach innen, Höhe z) von außen nach innen
func frame(r: Rect2, pr: Array) -> void:
	var at := func(k: int, p: Vector2) -> Vector3:
		return Vector3(r.position.x + p.x if k in [0, 3] else r.end.x - p.x, r.position.y + p.x if k < 2 else r.end.y - p.x, p.y)
	for i in pr.size() - 1:
		var p: Vector2 = pr[i]
		var q: Vector2 = pr[i + 1]
		var d := (q - p).normalized()
		for k in 4:
			var j := (k + 1) % 4
			var inward: Vector3 = [Vector3.UP, Vector3.LEFT, Vector3.DOWN, Vector3.RIGHT][k]
			var a: Vector3 = at.call(k, p)
			var b: Vector3 = at.call(j, p)
			var c: Vector3 = at.call(j, q)
			var e: Vector3 = at.call(k, q)
			var u := func(v: Vector3) -> Vector2: return Vector2(v.y, v.x) if k % 2 == 0 else Vector2(v.x, v.y)
			quad(a, b, c, e, Vector3.BACK * d.x - inward * d.y, u.call(a), u.call(b), u.call(c), u.call(e))


## Ebene Fläche in der xy-Ebene, schaut nach +z
func face(r: Rect2, z: float, along_y := true) -> void:
	var u := func(x: float, y: float) -> Vector2: return Vector2(x, y) if along_y else Vector2(y, x)
	var a := r.position
	var b := r.end
	quad(Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z), Vector3.BACK, u.call(a.x, a.y), u.call(b.x, a.y), u.call(b.x, b.y), u.call(a.x, b.y))


## Vertiefte Kassette mit Kehle und erhabenem Spiegel. z: Höhe des Rahmens, deep: so weit liegt der Grund darunter
func coffer(r: Rect2, z: float, deep: float, rim := Color(1, 1, 1, 1), field := Color(1, 1, 1, 1)) -> void:
	var w := minf(0.030, minf(r.size.x, r.size.y) * 0.12)
	var was := tone
	tone = rim
	frame(r, [Vector2(0, z), Vector2(w * 0.12, z + w * 0.16), Vector2(w * 0.40, z + w * 0.16), Vector2(w * 0.52, z - deep * 0.25), Vector2(w * 0.80, z - deep * 0.55), Vector2(w, z - deep)])
	tone = field
	var slope := minf(0.050, minf(r.size.x, r.size.y) * 0.16)
	frame(r.grow(-w), [Vector2(0, z - deep), Vector2(w * 0.35, z - deep), Vector2(w * 0.35 + slope, z - deep * 0.35), Vector2(w * 0.35 + slope, z - deep * 0.22)])
	face(r.grow(-w * 1.35 - slope), z - deep * 0.22, r.size.y > r.size.x)
	tone = was
