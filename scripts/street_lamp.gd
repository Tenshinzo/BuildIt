class_name StreetLamp
extends RefCounted
## Straßenlaterne aus Gusseisen: Sockel mit Kassetten, Blattkelch, geriffelter Schaft, Leiterholm und Leuchtkopf.
## Der Mast ist dasselbe Bauteil wie vorher (Plan.post), er liegt im Modell entlang x und steckt Plan.DEEP tief im Boden.

const GREEN := 0


## Vieleck mit weichen Ecken um die Hochachse
static func _poly(sides: int, r: float, soft: float) -> Callable:
	return func(a: float, _y: float) -> Vector2:
		var w := TAU / sides
		var q := fposmod(a, w) - w * 0.5
		var flat := r * cos(w * 0.5) / cos(q)
		return Vector2(cos(a), sin(a)) * lerpf(flat, r * 0.955, soft)


## Aufrechtes Blatt, das sich oben nach außen rollt. b dreht es um die Hochachse
static func _leaf(k: MeshKit, b: Basis, r: float, y: float, high: float, wide: float, curl: float, thick := 0.006) -> void:
	var n := 9
	var m := 6
	var at := func(i: int, j: int, back: float) -> Vector3:
		var u := float(i) / n
		var v := float(j) / m * 2.0 - 1.0
		var w := wide * (0.62 + 0.55 * sin(u * PI * 0.72 + 0.35)) * (1.0 - pow(u, 5.0) * 0.86)
		w *= 1.0 + 0.10 * sin(u * 21.0)                    # gebuchteter Rand
		var out := r + curl * pow(u, 3.2) - absf(v) * 0.16 * wide + 0.10 * wide * exp(-v * v * 26.0)       # Mittelrippe
		var rise := high * (u - 0.16 * pow(u, 6.0))
		return b * Vector3(out - back, y + rise, v * w * 0.5)
	var normal := func(i: int, j: int) -> Vector3:
		var du: Vector3 = at.call(mini(i + 1, n), j, 0.0) - at.call(maxi(i - 1, 0), j, 0.0)
		var dv: Vector3 = at.call(i, mini(j + 1, m), 0.0) - at.call(i, maxi(j - 1, 0), 0.0)
		var w := du.cross(dv).normalized()
		return w if w.dot(b * Vector3(1, 0.3, 0)) > 0.0 else -w
	for i in n:
		for j in m:
			k.quads(at.call(i, j, 0.0), at.call(i, j + 1, 0.0), at.call(i + 1, j + 1, 0.0), at.call(i + 1, j, 0.0), normal.call(i, j), normal.call(i, j + 1), normal.call(i + 1, j + 1), normal.call(i + 1, j))
			k.quads(at.call(i, j, thick), at.call(i, j + 1, thick), at.call(i + 1, j + 1, thick), at.call(i + 1, j, thick), -normal.call(i, j), -normal.call(i, j + 1), -normal.call(i + 1, j + 1), -normal.call(i + 1, j))
		for j: int in [0, m]:                               # Rand schließen
			var side: Vector3 = b * Vector3(0, 0, -1.0 if j == 0 else 1.0)
			k.quad(at.call(i, j, 0.0), at.call(i, j, thick), at.call(i + 1, j, thick), at.call(i + 1, j, 0.0), side)
	for j in m:
		k.quad(at.call(n, j, 0.0), at.call(n, j + 1, 0.0), at.call(n, j + 1, thick), at.call(n, j, thick), b * Vector3(0.3, 1, 0).normalized())


static func _torus(k: MeshKit, y: float, r: float, thick: float, sides := 32) -> void:
	var p := []
	for i in 9:
		var a := PI * i / 8.0 - PI * 0.5
		p.append(Vector2(r + cos(a) * thick, y + sin(a) * thick))
	k.lathe(Vector3.ZERO, p, sides)


static func _nut(k: MeshKit, at: Vector3, r := 0.013, high := 0.012) -> void:
	k.lathe(at, [Vector2(r * 1.45, 0), Vector2(r * 1.45, 0.003), Vector2(r * 1.05, 0.003)], 16)
	k.lathe(at + Vector3(0, 0.003, 0), [Vector2(r, 0), Vector2(r, high - 0.002), Vector2(r * 0.82, high), Vector2(0, high)], 6)
	k.lathe(at + Vector3(0, high, 0), [Vector2(r * 0.48, 0), Vector2(r * 0.48, 0.005), Vector2(r * 0.3, 0.008), Vector2(0, 0.008)], 10)


static func post(k: MeshKit) -> void:
	var half := Plan.GIRDER.x * 0.5
	# Höhe über dem Boden -> x des Bauteils
	k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-half + Plan.DEEP, 0, 0))
	var top := Plan.POST
	# Erdspieß, unten angespitzt
	k.tone = Craft.tone(Craft.DARK, 2)
	k.box(Vector3(0, -0.10, 0), Vector3(0.085, 0.20, 0.085), Basis(), 0.008)
	for i in 4:
		var b := Basis(Vector3.UP, i * PI * 0.5)
		var c := 0.042
		var n := b * Vector3(0.94, -0.34, 0)
		k.tri(b * Vector3(c, -0.199, -c), b * Vector3(c, -0.199, c), Vector3(0, -Plan.DEEP, 0), n, n, n)
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Grundplatte mit vier Muttern
	k.box(Vector3(0, 0.014, 0), Vector3(0.36, 0.028, 0.36), Basis(), 0.006)
	k.box(Vector3(0, 0.036, 0), Vector3(0.27, 0.020, 0.27), Basis(), 0.006)
	k.tone = Craft.tone(Craft.DARK, 2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_nut(k, Vector3(x * 0.150, 0.028, z * 0.150))
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Achteckiger Sockel, jede Seite mit einer Kassette
	var y0 := 0.046
	k.revolve(_poly(8, 0.135, 0.0), y0, y0 + 0.030, 1, 8 * 6)
	_moulding8(k, [Vector2(0.135, y0 + 0.030), Vector2(0.131, y0 + 0.036), Vector2(0.120, y0 + 0.044), Vector2(0.116, y0 + 0.052)])
	var y1 := y0 + 0.052
	var y2 := 0.400
	for i in 8:
		k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-half + Plan.DEEP, 0, 0)) * Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / 8.0 + PI * 0.5), Vector3.ZERO)
		var w := 0.116 * sin(PI / 8.0)
		var d := 0.116 * cos(PI / 8.0)
		var r := Rect2(-w, y1, w * 2.0, y2 - y1)
		var inner := r.grow_individual(-0.014, -0.022, -0.014, -0.022)
		k.frame(r, [Vector2(0, d), Vector2(0.014, d)])
		# Rahmen oben und unten ist breiter
		for y: float in [r.position.y + 0.014, r.end.y - 0.022]:
			k.face(Rect2(inner.position.x, y, inner.size.x, 0.008), d)
		k.coffer(inner, d, 0.010, k.tone, k.tone)
	k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-half + Plan.DEEP, 0, 0))
	_moulding8(k, [Vector2(0.116, y2), Vector2(0.128, y2 + 0.008), Vector2(0.136, y2 + 0.010), Vector2(0.137, y2 + 0.022), Vector2(0.126, y2 + 0.030), Vector2(0.108, y2 + 0.036)])
	k.lathe(Vector3.ZERO, [Vector2(0.112, y2 + 0.034), Vector2(0.106, y2 + 0.042), Vector2(0.088, y2 + 0.050), Vector2(0.080, y2 + 0.062)], 40)
	# Bauchiger Kelch mit acht Blättern
	var bowl := []
	for i in 17:
		var u := i / 16.0
		bowl.append(Vector2(0.050 + 0.032 * sin(clampf(u * 1.18 + 0.10, 0.0, 1.0) * PI), 0.460 + u * 0.200))
	k.lathe(Vector3.ZERO, bowl, 40)
	for i in 8:
		var b := Basis(Vector3.UP, TAU * i / 8.0)
		_leaf(k, b, 0.079, 0.452, 0.170, 0.062, 0.026)
		_leaf(k, b * Basis(Vector3.UP, TAU / 16.0), 0.076, 0.456, 0.115, 0.050, 0.020)
	_torus(k, 0.668, 0.052, 0.013)
	k.tone = Craft.tone(Craft.BRASS, 3)
	_torus(k, 0.688, 0.049, 0.008)
	k.tone = Craft.tone(Craft.CAST, GREEN)
	_torus(k, 0.703, 0.047, 0.010)
	# Geriffelter Schaft, nach oben schlanker
	var flute := func(a: float, y: float) -> Vector2:
		var u := inverse_lerp(0.710, 1.660, y)
		var r := lerpf(0.0480, 0.0345, u)
		var run := smoothstep(0.0, 0.025, u) * smoothstep(1.0, 0.975, u)       # die Rillen laufen an den Enden aus
		var c := absf(cos(a * 6.0))
		return Vector2(cos(a), sin(a)) * (r - run * r * 0.155 * smoothstep(0.10, 0.75, c))
	k.revolve(flute, 0.708, 0.750, 8, 96)
	k.revolve(flute, 0.750, 1.620, 6, 96)
	k.revolve(flute, 1.620, 1.664, 8, 96)
	# Kapitell
	k.lathe(Vector3.ZERO, [Vector2(0.034, 1.655), Vector2(0.047, 1.662), Vector2(0.050, 1.672), Vector2(0.046, 1.682), Vector2(0.036, 1.688), Vector2(0.034, 1.700), Vector2(0.036, 1.730), Vector2(0.045, 1.780), Vector2(0.060, 1.805), Vector2(0.063, 1.815), Vector2(0.060, 1.826), Vector2(0.040, 1.834), Vector2(0.034, 1.846)], 36)
	for i in 8:
		_leaf(k, Basis(Vector3.UP, TAU * i / 8.0), 0.037, 1.692, 0.100, 0.034, 0.028, 0.004)
	k.tone = Craft.tone(Craft.BRASS, 3)
	_torus(k, 1.852, 0.036, 0.007)
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Oberer Schaft mit dem Holm, an dem früher die Leiter lehnte
	k.lathe(Vector3.ZERO, [Vector2(0.032, 1.850), Vector2(0.031, 1.930), Vector2(0.046, 1.942), Vector2(0.050, 1.960), Vector2(0.050, 1.990), Vector2(0.046, 2.008), Vector2(0.031, 2.020), Vector2(0.030, 2.120), Vector2(0.038, 2.132), Vector2(0.040, 2.150), Vector2(0.050, 2.166), Vector2(0.066, 2.196), Vector2(0.086, 2.222), Vector2(0.098, 2.236), Vector2(0.101, 2.246), Vector2(0.098, 2.255), Vector2(0.090, top - 0.001)], 32)
	for s: float in [-1.0, 1.0]:
		var was := k.xf
		k.xf = was * Transform3D(Basis(Vector3.RIGHT, s * PI * 0.5), Vector3(0, 1.975, 0))
		k.lathe(Vector3.ZERO, [Vector2(0.030, 0.040), Vector2(0.026, 0.056), Vector2(0.016, 0.066), Vector2(0.013, 0.080), Vector2(0.0125, 0.215), Vector2(0.019, 0.222), Vector2(0.021, 0.230), Vector2(0.016, 0.238), Vector2(0.013, 0.244), Vector2(0.020, 0.252), Vector2(0.0235, 0.264), Vector2(0.020, 0.277), Vector2(0.010, 0.285), Vector2(0.0, 0.287)], 20)
		k.xf = was
		# Ranke, die den Holm stützt
		var curl := PackedVector3Array()
		for i in 25:
			var u := i / 24.0
			var a := lerpf(-1.9, 4.4, u)
			var r := 0.038 * (1.0 - u * 0.62)
			curl.append(Vector3(0, 1.921 + sin(a) * r, s * (0.082 + cos(a) * r)))
		k.tube(curl, 0.0048, 8)
	k.xf = Transform3D()


## Gesims um das Achteck, Punkte (Halbmesser der Ecke, Höhe)
static func _moulding8(k: MeshKit, pr: Array) -> void:
	for i in pr.size() - 1:
		var p: Vector2 = pr[i]
		var q: Vector2 = pr[i + 1]
		for s in 8:
			var a := TAU * s / 8.0
			var b := TAU * (s + 1) / 8.0
			var m := (a + b) * 0.5
			var d := q - p
			var n := Vector3(cos(m) * d.y, -d.x * cos(PI / 8.0), sin(m) * d.y).normalized()
			k.quad(Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(b) * p.x, p.y, sin(b) * p.x), Vector3(cos(b) * q.x, q.y, sin(b) * q.x), Vector3(cos(a) * q.x, q.y, sin(a) * q.x), n)


## Leuchtkopf: Hülse, Blattkelch, vier Streben um die Glaskugel, Haube mit Zackenkranz und Spitze. Vier Schrauben halten die Hülse.
static func head(k: MeshKit, v: Vector3) -> void:
	k.xf = Transform3D(Basis(), Vector3(0, -v.y * 0.5, 0))
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Hülse, quadratisch, damit die Schrauben gerade sitzen
	k.box(Vector3(0, 0.045, 0), Vector3(0.166, 0.078, 0.166), Basis(), 0.012)
	k.box(Vector3(0, 0.005, 0), Vector3(0.176, 0.010, 0.176), Basis(), 0.004)
	k.box(Vector3(0, 0.088, 0), Vector3(0.176, 0.010, 0.176), Basis(), 0.004)
	k.lathe(Vector3.ZERO, [Vector2(0.084, 0.093), Vector2(0.080, 0.104), Vector2(0.058, 0.114), Vector2(0.042, 0.126), Vector2(0.034, 0.146), Vector2(0.031, 0.166), Vector2(0.034, 0.178)], 36)
	k.tone = Craft.tone(Craft.BRASS, 3)
	_torus(k, 0.184, 0.034, 0.008)
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Kelch
	k.lathe(Vector3.ZERO, [Vector2(0.034, 0.190), Vector2(0.040, 0.200), Vector2(0.062, 0.226), Vector2(0.090, 0.248), Vector2(0.110, 0.262), Vector2(0.121, 0.268), Vector2(0.124, 0.276), Vector2(0.121, 0.285), Vector2(0.108, 0.289), Vector2(0.092, 0.285), Vector2(0.0, 0.283)], 40)
	for i in 8:
		var b := Basis(Vector3.UP, TAU * i / 8.0)
		var was := k.xf
		k.xf = was * Transform3D(b * Basis(Vector3.BACK, -0.62), Vector3(0, 0.188, 0))
		_leaf(k, Basis(), 0.034, 0.004, 0.098, 0.046, 0.020, 0.004)
		k.xf = was
	# Zahnkranz am Rand des Kelchs
	for i in 24:
		var b := Basis(Vector3.UP, TAU * i / 24.0)
		k.box(b * Vector3(0.121, 0.291, 0), Vector3(0.009, 0.010, 0.014), b, 0.0025)
	for i in 4:
		var b := Basis(Vector3.UP, PI * (0.25 + 0.5 * i))
		var bar := PackedVector3Array()
		for j in 17:
			var u := j / 16.0
			bar.append(b * Vector3(lerpf(0.112, 0.143, u) + 0.030 * sin(u * PI), 0.284 + u * 0.290, 0))
		k.tube(bar, 0.0068, 10)
		for u: float in [0.33, 0.67]:                      # Knoten auf den Streben
			k.lathe(b * Vector3(lerpf(0.112, 0.143, u) + 0.030 * sin(u * PI), 0.284 + u * 0.290 - 0.011, 0), [Vector2(0.004, 0.0), Vector2(0.011, 0.004), Vector2(0.0125, 0.011), Vector2(0.011, 0.018), Vector2(0.004, 0.022)], 12)
		var curl := PackedVector3Array()
		for j in 29:
			var u := j / 28.0
			var a := lerpf(-2.2, 4.1, u)
			var r := 0.043 * (1.0 - u * 0.66)
			curl.append(b * Vector3(0.086 + cos(a) * r, 0.186 + sin(a) * r, 0))
		k.tube(curl, 0.0052, 8)
		k.lathe(b * Vector3(0.0805, 0.186, 0) + Vector3(0, -0.006, 0), [Vector2(0.0, 0.0), Vector2(0.006, 0.002), Vector2(0.008, 0.006), Vector2(0.006, 0.010), Vector2(0.0, 0.012)], 10)
	# Reif um die Mitte der Kugel
	k.tone = Craft.tone(Craft.BRASS, 3)
	k.ring(Vector3(0, 0.430, 0), 0.157, 0.0042, 48)
	k.tone = Craft.tone(Craft.CAST, GREEN)
	# Haube
	k.lathe(Vector3.ZERO, [Vector2(0.134, 0.566), Vector2(0.168, 0.564), Vector2(0.178, 0.570), Vector2(0.181, 0.580), Vector2(0.176, 0.590), Vector2(0.160, 0.597), Vector2(0.150, 0.606), Vector2(0.142, 0.628), Vector2(0.126, 0.650), Vector2(0.102, 0.668), Vector2(0.074, 0.680), Vector2(0.058, 0.684)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.0, 0.575), Vector2(0.136, 0.567)], 40)
	for i in 12:                                             # Zacken rund um den Haubenrand
		_leaf(k, Basis(Vector3.UP, TAU * (i + 0.5) / 12.0), 0.171, 0.586, 0.034, 0.044, 0.012, 0.004)
	for i in 8:                                              # Rippen auf der Haube
		var b := Basis(Vector3.UP, TAU * i / 8.0)
		k.tube(PackedVector3Array([b * Vector3(0.151, 0.607, 0), b * Vector3(0.143, 0.629, 0), b * Vector3(0.127, 0.651, 0), b * Vector3(0.103, 0.669, 0), b * Vector3(0.074, 0.681, 0)]), 0.0042, 6)
	# Abzug und Spitze
	k.lathe(Vector3.ZERO, [Vector2(0.058, 0.682), Vector2(0.060, 0.690), Vector2(0.047, 0.694), Vector2(0.045, 0.712), Vector2(0.058, 0.716), Vector2(0.060, 0.722), Vector2(0.048, 0.732), Vector2(0.026, 0.740), Vector2(0.016, 0.746)], 32)
	for i in 10:                                             # Lüftungsschlitze
		var b := Basis(Vector3.UP, TAU * i / 10.0)
		k.box(b * Vector3(0.047, 0.703, 0), Vector3(0.006, 0.018, 0.009), b, 0.002)
	k.tone = Craft.tone(Craft.BRASS, 3)
	k.lathe(Vector3.ZERO, [Vector2(0.016, 0.744), Vector2(0.018, 0.749), Vector2(0.010, 0.755), Vector2(0.014, 0.762), Vector2(0.0165, 0.770), Vector2(0.013, 0.779), Vector2(0.006, 0.786), Vector2(0.004, 0.794), Vector2(0.0, 0.800)], 20)
	k.xf = Transform3D()
