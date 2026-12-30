class_name Fittings
extends RefCounted
## Die feinen Modelle im Empfangsgebäude: Täfelung, Schalter, Theke, Regale, Uhr, Lampen und Türen.
## Jedes Teil ist ein einziges Modell. Beize, Lack, Marmor und Messing stecken in den Ecken (MeshKit.tone),
## Rundungen und Kassetten sind Profile statt vieler Klötze. So kostet ein reiches Teil kaum mehr als ein schlichtes.

const NONE := Color(1, 1, 1, 1)


## Baut dieses Teil, wenn die Form hierher gehört
static func shape(m: MeshKit, p: Plan.Part) -> bool:
	var v := p.size
	match p.shape:
		&"wainscot": _wainscot(m, v)
		&"cornice": _cornice(m, v)
		&"timetable": _timetable(m, v)
		&"slab": _slab(m, v)
		&"counter": _counter(m, v)
		&"bar": _bar(m, v)
		&"cafeshelf", &"ticketshelf", &"luggage": _shelf(m, v, p.shape)
		&"table": _table(m, v)
		&"stool": _stool(m, v)
		&"wicket": _wicket(m, v)
		&"clockcase": _clock_case(m, v)
		&"clockpost": _clock_post(m, v)
		&"archpost": _arch_post(m, v)
		&"dial": _dial(m, v)
		&"lamp": _lamp(m, v)
		&"lantern": _lantern(m, v)
		&"tiles": _tiles(m, v)
		&"entablature": _entablature(m, v)
		&"gateleaf": _leaf(m, v)
		&"fanlight": _fanlight(m, v)
		_: return false
	m.tone = NONE
	m.xf = Transform3D()
	return true


## Metall am Teil. true, wenn die Form hierher gehört
static func trim(m: MeshKit, what: StringName, v: Vector3) -> bool:
	match what:
		&"dial": _hands(m, v)
		&"lamp": _lamp_arm(m, v)
		&"pedestal": _pedestal(m, v)
		&"plinth": _plinth(m, v)
		&"hallarms": _hall_arms(m, v)
		&"wicket": _grille(m, v)
		&"bar": _foot_rail(m, v)
		&"gateleaf": _handles(m, v)
		&"wainscot", &"cornice", &"timetable", &"slab", &"counter", &"cafeshelf", &"ticketshelf", &"luggage", &"table", &"stool", &"clockcase", &"clockpost", &"archpost", &"tiles", &"entablature", &"fanlight", &"lantern": pass
		_: return false
	m.tone = NONE
	m.xf = Transform3D()
	return true


# --- Grundformen ---

## Alles, was danach kommt, einmal um die senkrechte Achse gedreht
static func _side(m: MeshKit, angle: float, at := Vector3.ZERO) -> void:
	m.xf = Transform3D(Basis(Vector3.UP, angle), at)


## Profil als waagerechter Kranz um einen rechteckigen Körper. pr: Punkte (Höhe, Überstand über half)
static func _belt(m: MeshKit, half: Vector2, pr: Array, was := Transform3D()) -> void:
	for k in 4:
		var out := half.y if k % 2 == 0 else half.x
		var wide := half.x if k % 2 == 0 else half.y
		m.xf = was * Transform3D(Basis(Vector3.UP, PI * 0.5 * k), Vector3.ZERO)
		var run := 0.0
		for i in pr.size() - 1:
			var a: Vector2 = pr[i]
			var b: Vector2 = pr[i + 1]
			var d := b - a
			var n := Vector3(0, -d.y, d.x).normalized()
			m.quad(Vector3(-wide - a.y, a.x, out + a.y), Vector3(wide + a.y, a.x, out + a.y), Vector3(wide + b.y, b.x, out + b.y), Vector3(-wide - b.y, b.x, out + b.y), n, Vector2(run, -wide), Vector2(run, wide), Vector2(run + d.length(), wide), Vector2(run + d.length(), -wide))
			run += d.length()
	m.xf = was


## Waagerechter Deckel zu einem Kranz
static func _lid(m: MeshKit, half: Vector2, y: float, up := 1.0) -> void:
	m.quad(Vector3(-half.x, y, -half.y), Vector3(half.x, y, -half.y), Vector3(half.x, y, half.y), Vector3(-half.x, y, half.y), Vector3(0, up, 0), Vector2(-half.y, -half.x), Vector2(-half.y, half.x), Vector2(half.y, half.x), Vector2(half.y, -half.x))


## Gedrechselter Stab: Wulst, Kehle, schlanker Schaft, unten und oben gleich
static func _spindle(m: MeshKit, foot: Vector3, tall: float, r: float, sides := 12) -> void:
	var pr := [Vector2(r, 0), Vector2(r, 0.045), Vector2(r * 0.62, 0.055), Vector2(r * 0.62, 0.065), Vector2(r * 1.02, 0.085), Vector2(r * 0.60, 0.108), Vector2(r * 0.72, 0.14), Vector2(r * 0.95, 0.24), Vector2(r * 0.78, 0.55), Vector2(r * 0.56, 0.84), Vector2(r * 0.56, 0.86), Vector2(r * 0.98, 0.885), Vector2(r * 0.62, 0.91), Vector2(r * 0.62, 0.93), Vector2(r, 0.945), Vector2(r, 1.0)]
	m.lathe(foot, pr.map(func(q: Vector2) -> Vector2: return Vector2(q.x, q.y * tall)), sides)


## Säule mit Hohlkehlen, Basis und Kapitell. Nur nach vorn halb zu sehen, wenn sie in einer Fläche steckt
static func _column(m: MeshKit, foot: Vector3, tall: float, r: float) -> void:
	m.lathe(foot, [Vector2(r * 1.45, 0), Vector2(r * 1.45, 0.03), Vector2(r * 1.30, 0.045), Vector2(r * 1.08, 0.05), Vector2(r * 1.25, 0.065), Vector2(r, 0.085)], 18)
	m.lathe(foot + Vector3(0, tall, 0), [Vector2(r * 0.88, -0.10), Vector2(r * 1.08, -0.092), Vector2(r * 0.90, -0.082), Vector2(r * 0.95, -0.055), Vector2(r * 1.40, -0.03), Vector2(r * 1.50, -0.025), Vector2(r * 1.50, 0)], 18)
	var n := 24
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var ra := r * (1.0 if i % 2 == 0 else 0.86)
		var rb := r * (0.86 if i % 2 == 0 else 1.0)
		var p := Vector3(cos(a) * ra, 0, sin(a) * ra)
		var q := Vector3(cos(b) * rb, 0, sin(b) * rb)
		var no := Vector3.UP.cross(q - p).normalized()
		no = no if no.dot(p) > 0.0 else -no
		var low := foot + Vector3(0, 0.085, 0)
		var top := foot + Vector3(0, tall - 0.10, 0)
		m.quad(low + p, low + q, top + q * 0.90, top + p * 0.90, no, Vector2(i * 0.01, 0), Vector2(i * 0.01 + 0.01, 0), Vector2(i * 0.01 + 0.01, tall), Vector2(i * 0.01, tall))


## Zahnschnitt: Reihe kleiner Klötzchen unter einem Gesims
static func _dentils(m: MeshKit, from: float, to: float, y: float, z: float, s: Vector3, gap := 1.9) -> void:
	var n := maxi(1, roundi((to - from) / (s.x * gap)))
	for i in n:
		var c := Vector3(lerpf(from, to, (i + 0.5) / n), y, z)
		var h := s * 0.5
		m.quad(c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), Vector3.BACK)
		m.quad(c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), Vector3.DOWN)
		for e: float in [-1.0, 1.0]:
			m.quad(c + Vector3(e * h.x, -h.y, -h.z), c + Vector3(e * h.x, -h.y, h.z), c + Vector3(e * h.x, h.y, h.z), c + Vector3(e * h.x, h.y, -h.z), Vector3(e, 0, 0))


## Vier Hölzer rundum und Kassetten darin. rows: je Reihe (unten, oben), cols: Spalten je Reihe
static func _panelled(m: MeshKit, r: Rect2, z: float, back: float, stile: float, rows: Array, cols: Array, rim: Color, field: Color) -> void:
	var holes := []
	for i in rows.size():
		var wide: float = (r.size.x - stile * (cols[i] + 1)) / cols[i]
		for k: int in cols[i]:
			holes.append(Rect2(r.position.x + stile + k * (wide + stile), rows[i].x, wide, rows[i].y - rows[i].x))
	# Die Fläche um die Kassetten: durchgehende Querhölzer, dazwischen kurze senkrechte
	var y := r.position.y
	for i in rows.size() + 1:
		var to: float = rows[i].x if i < rows.size() else r.end.y
		m.face(Rect2(r.position.x, y, r.size.x, to - y), z, false)
		if i < rows.size():
			var x := r.position.x
			for q: Rect2 in holes.filter(func(h: Rect2) -> bool: return is_equal_approx(h.position.y, rows[i].x)):
				m.face(Rect2(x, rows[i].x, q.position.x - x, q.size.y), z)
				x = q.end.x
			m.face(Rect2(x, rows[i].x, r.end.x - x, rows[i].y - rows[i].x), z)
			y = rows[i].y
	for q: Rect2 in holes:
		m.coffer(q, z, minf(0.022, (z - back) * 0.5), rim, field)
	# Kanten und Rückseite
	m.frame(r, [Vector2(0, back), Vector2(0, z)])
	m.xf = m.xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	m.face(Rect2(-r.end.x, r.position.y, r.size.x, r.size.y), -back)
	m.xf = m.xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


# --- Säle ---

## Täfelung: Sockelleiste, hohe Kassette, Messingstab, Reihe kleiner Kassetten, Deckleiste
static func _wainscot(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var z := h.z - 0.012
	var many := 2 if v.x > 0.62 else 1
	_panelled(m, Rect2(-h.x, -h.y, v.x, v.y), z, -h.z, 0.075, [Vector2(-h.y + 0.24, 0.34), Vector2(0.50, 0.82)], [1, many], Mats.MAHOGANY, Mats.MAHOGANY)
	m.tone = Mats.EBONY
	m.run(-h.x, h.x, [Vector2(-h.y, h.z + 0.010), Vector2(-h.y + 0.13, h.z + 0.010), Vector2(-h.y + 0.145, h.z + 0.002), Vector2(-h.y + 0.165, h.z + 0.004), Vector2(-h.y + 0.18, z)])
	m.tone = Mats.BRASS
	m.run(-h.x, h.x, [Vector2(0.412, z), Vector2(0.414, z + 0.006), Vector2(0.420, z + 0.009), Vector2(0.426, z + 0.006), Vector2(0.428, z)])
	m.tone = NONE
	m.run(-h.x, h.x, [Vector2(0.875, z), Vector2(0.890, z + 0.010), Vector2(0.915, z + 0.014), Vector2(0.935, z + 0.034), Vector2(0.955, z + 0.040), Vector2(h.y - 0.028, z + 0.046), Vector2(h.y - 0.006, z + 0.046), Vector2(h.y, z + 0.038), Vector2(h.y, -h.z)], -h.z)


## Gebälk auf den Zwischenwänden: Balken mit Streifen, Zahnschnitt und Kranz nach beiden Seiten
static func _cornice(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for f in 2:
		_side(m, PI * f)
		m.tone = NONE
		m.run(-h.x, h.x, [Vector2(-h.y, h.z - 0.030), Vector2(-h.y + 0.045, h.z - 0.030), Vector2(-h.y + 0.045, h.z - 0.024), Vector2(-h.y + 0.092, h.z - 0.024), Vector2(-h.y + 0.100, h.z - 0.012), Vector2(-h.y + 0.112, h.z - 0.012), Vector2(-h.y + 0.112, h.z - 0.030), Vector2(h.y - 0.085, h.z - 0.030), Vector2(h.y - 0.080, h.z + 0.012), Vector2(h.y - 0.050, h.z + 0.016), Vector2(h.y - 0.030, h.z + 0.040), Vector2(h.y - 0.008, h.z + 0.046), Vector2(h.y, h.z + 0.040), Vector2(h.y, 0)])
		m.tone = Mats.HONEY
		_dentils(m, -h.x + 0.01, h.x - 0.01, h.y - 0.108, h.z - 0.014, Vector3(0.034, 0.044, 0.034))
		m.tone = Mats.BRASS
		m.run(-h.x, h.x, [Vector2(-h.y + 0.103, h.z - 0.012), Vector2(-h.y + 0.106, h.z - 0.006), Vector2(-h.y + 0.109, h.z - 0.012)])


## Fahrplan: profilierter Rahmen mit Giebel, dunkle Tafel, helle Schienen für die Zeilen
static func _timetable(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var r := Rect2(-h.x, -h.y, v.x, v.y)
	m.frame(r, [Vector2(0, -h.z), Vector2(0, h.z - 0.025), Vector2(0.012, h.z - 0.010), Vector2(0.030, h.z), Vector2(0.050, h.z), Vector2(0.058, h.z - 0.014), Vector2(0.085, h.z - 0.014), Vector2(0.100, h.z - 0.045)])
	m.tone = Mats.BRASS
	m.frame(r.grow(-0.058), [Vector2(0, h.z - 0.014), Vector2(0.003, h.z - 0.009), Vector2(0.007, h.z - 0.009), Vector2(0.010, h.z - 0.014)])
	m.tone = Mats.GREEN
	m.face(r.grow(-0.10), h.z - 0.045)
	m.tone = Mats.SOOT
	for i in 8:                  # Schienen, in denen die Schilder stecken
		var y := 0.375 - i * 0.135
		m.run(-h.x + 0.14, h.x - 0.14, [Vector2(y - 0.058, h.z - 0.045), Vector2(y - 0.058, h.z - 0.032), Vector2(y + 0.058, h.z - 0.032), Vector2(y + 0.058, h.z - 0.045)], h.z - 0.045)
	m.tone = NONE
	m.run(-h.x - 0.03, h.x + 0.03, [Vector2(h.y, -h.z), Vector2(h.y, h.z + 0.005), Vector2(h.y + 0.018, h.z + 0.020), Vector2(h.y + 0.030, h.z + 0.042), Vector2(h.y + 0.052, h.z + 0.046), Vector2(h.y + 0.056, -h.z)], -h.z)
	var top := PackedVector2Array()          # flacher Giebel
	for i in 17:
		var u := i / 8.0 - 1.0
		top.append(Vector2(u * (h.x - 0.25), h.y + 0.055 + 0.17 * (1.0 - u * u)))
	_gable(m, top, h.y + 0.055, -h.z, 0.0)
	m.tone = Mats.BRASS
	for i in top.size() - 1:
		m.tube(PackedVector3Array([Vector3(top[i].x, top[i].y, 0.0), Vector3(top[i + 1].x, top[i + 1].y, 0.0)]), 0.009, 8)
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h.y + 0.125, 0.0))
	m.lathe(Vector3.ZERO, [Vector2(0.050, 0), Vector2(0.046, 0.010), Vector2(0.034, 0.006), Vector2(0.024, 0.016), Vector2(0, 0.020)], 20)


## Fläche unter einem Bogen, vorn und hinten, mit Oberkante
static func _gable(m: MeshKit, top: PackedVector2Array, base: float, back: float, front: float) -> void:
	for i in top.size() - 1:
		var a := top[i]
		var b := top[i + 1]
		for z: float in [back, front]:
			m.quad(Vector3(a.x, base, z), Vector3(b.x, base, z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(0, 0, 1.0 if z == front else -1.0), Vector2(base, a.x), Vector2(base, b.x), Vector2(b.y, b.x), Vector2(a.y, a.x))
		var up := Vector3(a.y - b.y, b.x - a.x, 0).normalized()
		m.quad(Vector3(a.x, a.y, back), Vector3(b.x, b.y, back), Vector3(b.x, b.y, front), Vector3(a.x, a.y, front), up, Vector2(back, a.x), Vector2(back, b.x), Vector2(front, b.x), Vector2(front, a.x))


## Marmorplatte mit runder Kante
static func _slab(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.tone = Mats.WHITE_MARBLE
	_belt(m, Vector2(h.x - 0.022, h.z - 0.022) if v.x < 1.3 and v.z > 0.75 else Vector2(h.x, h.z - 0.022), [Vector2(-h.y, 0.0), Vector2(-h.y + 0.006, 0.008), Vector2(-h.y + 0.012, 0.008), Vector2(-h.y + 0.018, 0.018), Vector2(h.y - 0.012, 0.022), Vector2(h.y - 0.003, 0.016), Vector2(h.y, 0.008)] if v.x < 1.3 and v.z > 0.75 else [Vector2(-h.y, 0.0), Vector2(h.y, 0.0)])
	if v.x >= 1.3 or v.z <= 0.75:          # die Platten einer Theke stoßen aneinander
		for f in 2:
			_side(m, PI * f)
			m.run(-h.x, h.x, [Vector2(-h.y, h.z - 0.022), Vector2(-h.y + 0.006, h.z - 0.014), Vector2(-h.y + 0.014, h.z - 0.014), Vector2(-h.y + 0.020, h.z - 0.004), Vector2(h.y - 0.012, h.z), Vector2(h.y - 0.003, h.z - 0.006), Vector2(h.y, h.z - 0.014)], h.z - 0.03)
		m.xf = Transform3D()
	_lid(m, Vector2(h.x, h.z - 0.012), h.y)
	_lid(m, Vector2(h.x, h.z - 0.022), -h.y, -1.0)


## Schalter: grün lackierte Kassetten zwischen gedrechselten Halbsäulen, dunkler Sockel, Gesims
static func _counter(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var z := h.z - 0.045
	_panelled(m, Rect2(-h.x + 0.09, -h.y, v.x - 0.18, v.y), z, z - 0.05, 0.07, [Vector2(-h.y + 0.22, 0.13), Vector2(0.205, 0.375)], [2, 1], Mats.BRASS, Mats.GREEN)
	for e: float in [-1.0, 1.0]:
		m.box(Vector3(e * (h.x - 0.045), 0, z - 0.03), Vector3(0.09, v.y, 0.06), Basis(), 0.004, Vector2(e, 0.3))
		m.tone = Mats.WALNUT
		_column(m, Vector3(e * (h.x - 0.047), -h.y + 0.15, z + 0.008), v.y - 0.24, 0.029)
		m.tone = NONE
		m.box(Vector3(e * (h.x - 0.015), 0, -0.05), Vector3(0.03, v.y, v.z - 0.10), Basis(), 0.004, Vector2(e, 0.2))
	m.tone = Mats.EBONY
	m.run(-h.x, h.x, [Vector2(-h.y, h.z), Vector2(-h.y + 0.11, h.z), Vector2(-h.y + 0.125, h.z - 0.012), Vector2(-h.y + 0.14, h.z - 0.010), Vector2(-h.y + 0.155, z)], z)
	m.tone = NONE
	m.run(-h.x, h.x, [Vector2(h.y - 0.095, z), Vector2(h.y - 0.080, z + 0.022), Vector2(h.y - 0.055, z + 0.026), Vector2(h.y - 0.030, h.z), Vector2(h.y, h.z)], z)
	for y: float in [-h.y + 0.10, -0.08, h.y - 0.012]:       # innen offen, mit Fächern
		m.box(Vector3(0, y, -0.06), Vector3(v.x - 0.06, 0.022, v.z - 0.13), Basis(), 0.003, Vector2(0.1, y))
	m.box(Vector3(0, 0.18, -0.06), Vector3(0.022, 0.50, v.z - 0.15), Basis(), 0.003)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:                  # Fahrkartenrollen und Bücher
		m.tone = [Mats.CREAM, Mats.OXBLOOD, Mats.GREEN, Mats.LEATHER][i % 4]
		var tall := rng.randf_range(0.16, 0.26)
		m.box(Vector3(-h.x + 0.12 + i * 0.055, -0.069 + tall * 0.5, -h.z + 0.20), Vector3(0.040, tall, 0.17), Basis(), 0.004)
	m.tone = Mats.CREAM
	for i in 4:
		m.lathe(Vector3(0.14 + i * 0.11, -0.069, -h.z + 0.18), [Vector2(0.045, 0), Vector2(0.045, 0.05), Vector2(0.012, 0.05)], 14)


## Theke im Café: cremefarbene Bretter mit Nuten, gedrechselte Stützen unter der Platte, Messingstange für die Füße
static func _bar(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var z := h.z - 0.10
	m.tone = Mats.CREAM
	var n := 12
	var w := (v.x - 0.14) / n
	for i in n:
		var x := -h.x + 0.07 + i * w
		m.quad(Vector3(x + 0.006, -h.y, z), Vector3(x + w - 0.006, -h.y, z), Vector3(x + w - 0.006, h.y, z), Vector3(x + 0.006, h.y, z), Vector3.BACK)
		for e: Array in [[x, x + 0.006, -1.0], [x + w - 0.006, x + w, 1.0]]:
			var a: float = z - 0.006 if e[2] < 0.0 else z
			var b: float = z if e[2] < 0.0 else z - 0.006
			m.quad(Vector3(e[0], -h.y, a), Vector3(e[1], -h.y, b), Vector3(e[1], h.y, b), Vector3(e[0], h.y, a), Vector3(e[2], 0, 1).normalized())
	m.tone = NONE
	for e: float in [-1.0, 1.0]:
		m.box(Vector3(e * (h.x - 0.035), 0, z - 0.02), Vector3(0.07, v.y, 0.05), Basis(), 0.004, Vector2(e, 0.3))
		m.box(Vector3(e * (h.x - 0.015), 0, -0.06), Vector3(0.03, v.y, v.z - 0.22), Basis(), 0.004, Vector2(e, 0.2))
		_spindle(m, Vector3(e * (h.x - 0.045), -h.y + 0.13, h.z - 0.050), v.y - 0.20, 0.036)
	m.box(Vector3(0, -h.y + 0.40, z), Vector3(v.x - 0.14, 0.05, 0.022), Basis(), 0.006)
	m.run(-h.x, h.x, [Vector2(h.y - 0.075, z), Vector2(h.y - 0.070, h.z - 0.030), Vector2(h.y - 0.045, h.z - 0.014), Vector2(h.y - 0.020, h.z), Vector2(h.y, h.z)], z)
	m.tone = Mats.GREEN_MARBLE
	m.run(-h.x, h.x, [Vector2(-h.y, h.z), Vector2(-h.y + 0.12, h.z), Vector2(-h.y + 0.13, h.z - 0.010), Vector2(-h.y + 0.13, z)], z)
	m.tone = NONE
	for y: float in [-h.y + 0.10, -0.05, h.y - 0.012]:
		m.box(Vector3(0, y, -0.08), Vector3(v.x - 0.06, 0.022, v.z - 0.24), Basis(), 0.003, Vector2(0.1, y))
	m.tone = Mats.CREAM
	for i in 7:                  # Tassenstapel und Teller
		var at := Vector3(-h.x + 0.14 + i * 0.18, -0.039, -0.14)
		if i % 2 == 0:
			for k in 3:
				_cup(m, at + Vector3(0, k * 0.048, 0))
		else:
			m.lathe(at, [Vector2(0.03, 0), Vector2(0.075, 0.012), Vector2(0.075, 0.075), Vector2(0.03, 0.068), Vector2(0, 0.068)], 14)


static func _cup(m: MeshKit, at: Vector3) -> void:
	m.lathe(at, [Vector2(0.020, 0), Vector2(0.024, 0.006), Vector2(0.036, 0.030), Vector2(0.040, 0.060), Vector2(0.036, 0.060), Vector2(0.030, 0.030), Vector2(0, 0.012)], 12)


## Regal mit Säulen, Gesims und allem, was darin steht
static func _shelf(m: MeshKit, v: Vector3, what: StringName) -> void:
	var h := v * 0.5
	var luggage := what == &"luggage"
	m.tone = Mats.GREEN if what == &"cafeshelf" else NONE
	m.face(Rect2(-h.x + 0.05, -h.y + 0.10, v.x - 0.10, v.y - 0.16), -h.z + 0.02)
	m.tone = NONE
	for x: float in ([-1.0, 1.0] if luggage else [-1.0, 0.0, 1.0]):
		m.box(Vector3(x * (h.x - 0.025), 0, -0.015), Vector3(0.05, v.y, v.z - 0.03), Basis(), 0.005, Vector2(x, 0.3))
		m.tone = Mats.WALNUT
		_column(m, Vector3(x * (h.x - 0.030), -h.y + 0.12, h.z - 0.028), v.y - 0.20, 0.021)
		m.tone = NONE
	var levels: Array = [-h.y + 0.12, -0.12, 0.56] if luggage else [-h.y + 0.12, -0.44, 0.0, 0.42]
	for y: float in levels:
		m.run(-h.x + 0.05, h.x - 0.05, [Vector2(y - 0.030, -h.z + 0.02), Vector2(y - 0.030, h.z - 0.055), Vector2(y - 0.018, h.z - 0.045), Vector2(y - 0.006, h.z - 0.045), Vector2(y, h.z - 0.052), Vector2(y, -h.z + 0.02)], -h.z + 0.02)
	m.tone = Mats.EBONY
	m.run(-h.x, h.x, [Vector2(-h.y, h.z), Vector2(-h.y + 0.08, h.z), Vector2(-h.y + 0.10, h.z - 0.014), Vector2(-h.y + 0.12, h.z - 0.016), Vector2(-h.y + 0.12, -h.z)], -h.z)
	m.tone = NONE
	m.run(-h.x - 0.02, h.x + 0.02, [Vector2(h.y - 0.10, -h.z), Vector2(h.y - 0.10, h.z - 0.02), Vector2(h.y - 0.045, h.z - 0.015), Vector2(h.y - 0.035, h.z + 0.005), Vector2(h.y - 0.012, h.z + 0.022), Vector2(h.y, h.z + 0.024), Vector2(h.y, -h.z)], -h.z)
	m.tone = Mats.HONEY
	_dentils(m, -h.x + 0.02, h.x - 0.02, h.y - 0.062, h.z - 0.012, Vector3(0.022, 0.024, 0.024))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	match what:
		&"cafeshelf": _bottles(m, h, levels, rng)
		&"ticketshelf": _papers(m, h, levels, rng)
		_: _suitcases(m, h, levels, rng)


static func _bottles(m: MeshKit, h: Vector3, levels: Array, rng: RandomNumberGenerator) -> void:
	var glass := [Color(0.14, 0.30, 0.16, Mats.LACQUER), Color(0.50, 0.27, 0.08, Mats.LACQUER), Color(0.16, 0.24, 0.34, Mats.LACQUER), Color(0.62, 0.60, 0.50, Mats.LACQUER)]
	for k in levels.size():
		for half: float in [-1.0, 1.0]:
			var kind := (k + int(half > 0.0)) % 3
			var n: int = [9, 5, 7][kind]
			for i in n:
				var at := Vector3(half * (h.x * 0.5 - 0.01) + (i - (n - 1) * 0.5) * 0.80 / n, levels[k], -0.02 + rng.randf_range(-0.03, 0.03))
				match kind:
					0:                   # Flaschen mit Etikett
						var t := rng.randf_range(0.9, 1.15)
						m.tone = glass[rng.randi() % 4]
						m.lathe(at, [Vector2(0.034, 0), Vector2(0.036, 0.004), Vector2(0.036, 0.17 * t), Vector2(0.028, 0.20 * t), Vector2(0.013, 0.23 * t), Vector2(0.012, 0.28 * t), Vector2(0.015, 0.285 * t), Vector2(0.015, 0.30 * t), Vector2(0, 0.30 * t)], 10)
						m.tone = Mats.CREAM
						m.lathe(at, [Vector2(0.0368, 0.05 * t), Vector2(0.0368, 0.13 * t)], 10)
					1:                   # Dosen für Kaffee und Tee
						m.tone = [Mats.OXBLOOD, Mats.CREAM, Mats.SOOT][i % 3]
						m.lathe(at, [Vector2(0.060, 0), Vector2(0.060, 0.17), Vector2(0.050, 0.18)], 14)
						m.tone = Mats.BRASS
						m.lathe(at, [Vector2(0.062, 0.165), Vector2(0.062, 0.180), Vector2(0.045, 0.200), Vector2(0.012, 0.205), Vector2(0.012, 0.222), Vector2(0, 0.225)], 14)
					2:
						m.tone = Mats.CREAM
						_cup(m, at)
						_cup(m, at + Vector3(0, 0.050, 0))


static func _papers(m: MeshKit, h: Vector3, levels: Array, rng: RandomNumberGenerator) -> void:
	for k in levels.size():
		for half: float in [-1.0, 1.0]:
			if (k + int(half > 0.0)) % 2 == 0:           # Akten und Kursbücher
				var x := -0.40
				while x < 0.36:
					var w := rng.randf_range(0.024, 0.052)
					var tall := rng.randf_range(0.22, 0.32)
					m.tone = [Mats.OXBLOOD, Mats.GREEN, Mats.LEATHER, Mats.SOOT, Color(0.20, 0.27, 0.36, Mats.LACQUER)][rng.randi() % 5]
					var at := Vector3(half * (h.x * 0.5 - 0.01) + x + w * 0.5, levels[k] + tall * 0.5, 0.01)
					m.box(at, Vector3(w - 0.003, tall, 0.22), Basis(), 0.004)
					m.tone = Mats.BRASS
					for y: float in [-0.30, 0.32]:
						m.quad(at + Vector3(-w * 0.42, y * tall - 0.004, 0.1105), at + Vector3(w * 0.42, y * tall - 0.004, 0.1105), at + Vector3(w * 0.42, y * tall + 0.004, 0.1105), at + Vector3(-w * 0.42, y * tall + 0.004, 0.1105), Vector3.BACK)
					x += w
			else:                                        # Fächer für Fahrkarten
				var c := Vector3(half * (h.x * 0.5 - 0.01), levels[k], 0)
				for i in 5:
					for j in 3:
						var at := c + Vector3((i - 2) * 0.16, 0.055 + j * 0.115, 0.075)
						m.tone = NONE
						m.box(at, Vector3(0.152, 0.106, 0.16), Basis(), 0.004, Vector2(i * 0.3, j * 0.7))
						m.tone = Mats.CREAM
						m.box(at + Vector3(0, 0.012, 0.081), Vector3(0.070, 0.028, 0.004), Basis(), 0.001)
						m.tone = Mats.BRASS
						m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, -0.026, 0.080))
						m.lathe(Vector3.ZERO, [Vector2(0.006, 0), Vector2(0.005, 0.008), Vector2(0.011, 0.014), Vector2(0, 0.020)], 8)
						m.xf = Transform3D()


static func _suitcases(m: MeshKit, h: Vector3, levels: Array, rng: RandomNumberGenerator) -> void:
	for k in levels.size():
		var x := -h.x + 0.10
		while x < h.x - 0.34:
			var s := Vector3(rng.randf_range(0.34, 0.52), rng.randf_range(0.24, 0.36), 0.20)
			if x + s.x > h.x - 0.07:
				break
			var at := Vector3(x + s.x * 0.5, levels[k] + s.y * 0.5, 0.02)
			m.tone = [Mats.LEATHER, Mats.OXBLOOD, Mats.GREEN, Color(0.66, 0.50, 0.32, Mats.LACQUER)][rng.randi() % 4]
			m.box(at, s, Basis(), 0.020)
			m.tone = Color(0.30, 0.18, 0.11, Mats.LACQUER)
			for e: float in [-0.28, 0.28]:               # Riemen und Griff
				m.box(at + Vector3(e * s.x, 0, 0), Vector3(0.026, s.y + 0.008, s.z + 0.010), Basis(), 0.004)
			m.tube(PackedVector3Array([at + Vector3(-0.055, s.y * 0.5, 0), at + Vector3(-0.050, s.y * 0.5 + 0.030, 0), at + Vector3(0.050, s.y * 0.5 + 0.030, 0), at + Vector3(0.055, s.y * 0.5, 0)]), 0.009, 8)
			m.tone = Mats.BRASS
			for e: float in [-1.0, 1.0]:
				for y: float in [-1.0, 1.0]:
					m.box(at + Vector3(e * (s.x * 0.5 - 0.016), y * (s.y * 0.5 - 0.016), 0), Vector3(0.038, 0.038, s.z + 0.006), Basis(), 0.008)
				m.box(at + Vector3(e * 0.28 * s.x, s.y * 0.22, s.z * 0.5 + 0.006), Vector3(0.034, 0.028, 0.006), Basis(), 0.002)
			x += s.x + 0.04


## Cafétisch: gedrechselte Beine und geschwungene Zarge
static func _table(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_spindle(m, Vector3(x * (h.x - 0.05), -h.y, z * (h.z - 0.05)), v.y - 0.10, 0.036, 14)
			m.box(Vector3(x * (h.x - 0.05), h.y - 0.055, z * (h.z - 0.05)), Vector3(0.078, 0.11, 0.078), Basis(), 0.006, Vector2(x, z))
	for k in 4:
		var wide := (h.x if k % 2 == 0 else h.z) - 0.085
		var out := (h.z if k % 2 == 0 else h.x) - 0.018
		_side(m, PI * 0.5 * k)
		var low := PackedVector2Array()
		for i in 13:
			var u := i / 6.0 - 1.0
			low.append(Vector2(u * wide, h.y - 0.10 + 0.045 * (1.0 - pow(absf(u), 2.5))))
		for i in 12:
			var a := low[i]
			var b := low[i + 1]
			for z: float in [out, out - 0.024]:
				m.quad(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, h.y, z), Vector3(a.x, h.y, z), Vector3(0, 0, 1.0 if z == out else -1.0), Vector2(a.y, a.x), Vector2(b.y, b.x), Vector2(h.y, b.x), Vector2(h.y, a.x))
			m.quad(Vector3(a.x, a.y, out - 0.024), Vector3(b.x, b.y, out - 0.024), Vector3(b.x, b.y, out), Vector3(a.x, a.y, out), Vector3.DOWN)
		m.tone = Mats.BRASS
		m.run(-wide, wide, [Vector2(h.y - 0.030, out), Vector2(h.y - 0.027, out + 0.005), Vector2(h.y - 0.021, out + 0.005), Vector2(h.y - 0.018, out)], out)
		m.tone = NONE
	m.xf = Transform3D()


## Hocker: runde Beine, Ring für die Füße und ein Lederpolster mit Messingrand
static func _stool(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_spindle(m, Vector3(x * (h.x - 0.04), -h.y, z * (h.z - 0.04)), v.y - 0.075, 0.023, 10)
	var at := h.x - 0.04
	for k in 4:
		_side(m, PI * 0.5 * k)
		m.tube(PackedVector3Array([Vector3(-at, -h.y + 0.13, at), Vector3(at, -h.y + 0.13, at)]), 0.011, 8)
	m.xf = Transform3D()
	_belt(m, Vector2(h.x - 0.015, h.z - 0.015), [Vector2(h.y - 0.095, -0.02), Vector2(h.y - 0.090, 0.0), Vector2(h.y - 0.055, 0.006), Vector2(h.y - 0.045, 0.015)])
	m.tone = Mats.OXBLOOD
	_belt(m, Vector2(h.x - 0.06, h.z - 0.06), [Vector2(h.y - 0.045, 0.055), Vector2(h.y - 0.028, 0.060), Vector2(h.y - 0.010, 0.048), Vector2(h.y - 0.002, 0.020), Vector2(h.y, 0.0)])
	_lid(m, Vector2(h.x - 0.06, h.z - 0.06), h.y)
	m.tone = Mats.BRASS
	_belt(m, Vector2(h.x, h.z), [Vector2(h.y - 0.050, -0.001), Vector2(h.y - 0.047, 0.003), Vector2(h.y - 0.042, 0.003), Vector2(h.y - 0.039, -0.001)])
	m.tone = NONE


## Fenster am Schalter: Pfosten mit Säulen, Rundung über der Scheibe, Krone
static func _wicket(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var q := Interior.wicket(v)
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * (h.x - 0.045), 0, 0), Vector3(0.09, v.y, v.z), Basis(), 0.006, Vector2(x, 0.1))
		m.tone = Mats.MAHOGANY
		for f in 2:
			m.xf = Transform3D(Basis(Vector3.UP, PI * f), Vector3.ZERO)
			_column(m, Vector3(x * (h.x - 0.028), -h.y, h.z - 0.004), v.y - 0.10, 0.018)
		m.xf = Transform3D()
		m.tone = NONE
	m.box(Vector3(0, h.y - 0.045, 0), Vector3(v.x - 0.18, 0.09, v.z), Basis(), 0.006)
	m.box(Vector3(0, q.position.y - 0.03, 0), Vector3(v.x - 0.18, 0.06, v.z), Basis(), 0.006)
	Shapes._groove(m, q.position, q.end)
	for f in 2:
		_side(m, PI * f)
		m.run(-h.x, h.x, [Vector2(h.y - 0.050, h.z), Vector2(h.y - 0.040, h.z + 0.012), Vector2(h.y - 0.022, h.z + 0.016), Vector2(h.y - 0.004, h.z + 0.038), Vector2(h.y + 0.018, h.z + 0.042), Vector2(h.y + 0.022, 0)])
	m.xf = Transform3D()
	var top := PackedVector2Array()              # geschwungene Krone mit Nummernschild
	for i in 25:
		var u := i / 12.0 - 1.0
		top.append(Vector2(u * 0.46, h.y + 0.022 + 0.15 * pow(cos(u * PI * 0.5), 1.4)))
	m.tone = Mats.MAHOGANY
	_gable(m, top, h.y + 0.020, -0.022, 0.022)
	m.tone = Mats.BRASS
	for f in 2:
		m.xf = Transform3D(Basis(Vector3.UP, PI * f) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h.y + 0.095, 0.022 * (1.0 - 2.0 * f)))
		m.lathe(Vector3.ZERO, [Vector2(0.058, 0), Vector2(0.056, 0.007), Vector2(0.050, 0.008), Vector2(0.047, 0.004)], 24)
		m.tone = Mats.CREAM
		m.lathe(Vector3.ZERO, [Vector2(0.047, 0.004), Vector2(0, 0.0045)], 24)
		m.tone = Mats.BRASS


## Messinggitter: Stäbe mit Kugeln vor der Scheibe, unten bleibt der Schlitz für die Hände frei
static func _grille(m: MeshKit, v: Vector3) -> void:
	var q := Interior.wicket(v)
	var z := v.z * 0.5 - 0.006
	m.tone = Mats.BRASS
	var a := q.position + Vector2(0.0, 0.0)
	for y: float in [a.y + 0.02, a.y + q.size.y * 0.40]:
		m.tube(PackedVector3Array([Vector3(a.x, y, z), Vector3(q.end.x, y, z)]), 0.007, 8)
	var n := 9
	for i in n:
		var x := lerpf(a.x, q.end.x, (i + 0.5) / n)
		var top := a.y + q.size.y * 0.40
		m.tube(PackedVector3Array([Vector3(x, a.y + 0.02, z), Vector3(x, top, z)]), 0.005, 6)
		m.lathe(Vector3(x, top, z), [Vector2(0.004, 0.0), Vector2(0.011, 0.012), Vector2(0.007, 0.022), Vector2(0.003, 0.050), Vector2(0, 0.056)], 8)


static func _foot_rail(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.tone = Mats.BRASS
	var y := -h.y + 0.20
	m.tube(PackedVector3Array([Vector3(-h.x, y, h.z + 0.09), Vector3(h.x, y, h.z + 0.09)]), 0.019, 12)
	for x: float in [-h.x + 0.20, h.x - 0.20]:
		m.tube(PackedVector3Array([Vector3(x, y, h.z + 0.09), Vector3(x, y - 0.02, h.z + 0.04), Vector3(x, y - 0.06, h.z - 0.10)]), 0.011, 8)
		m.lathe(Vector3(x, y - 0.026, h.z + 0.09), [Vector2(0.019, 0), Vector2(0.026, 0.010), Vector2(0.026, 0.042), Vector2(0.019, 0.052)], 12)


# --- Halle ---

## Gehäuse der Uhr: Ecksäulen, gerahmte Felder, Zahnschnitt, geschweiftes Dach mit Knauf
static func _clock_case(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for k in 4:
		_side(m, PI * 0.5 * k)
		m.tone = NONE
		m.frame(Rect2(-h.x + 0.02, -h.y, v.x - 0.04, v.y), [Vector2(0, h.z - 0.02), Vector2(0.05, h.z - 0.02), Vector2(0.058, h.z - 0.028)])
		m.tone = Mats.MAHOGANY
		m.face(Rect2(-h.x + 0.078, -h.y + 0.058, v.x - 0.156, v.y - 0.116), h.z - 0.028)
		m.tone = Mats.BRASS
		for x: float in [-1.0, 1.0]:             # Rosetten in den Zwickeln
			for y: float in [-1.0, 1.0]:
				m.xf = Transform3D(Basis(Vector3.UP, PI * 0.5 * k), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x * 0.325, y * 0.335, h.z - 0.028))
				m.lathe(Vector3.ZERO, [Vector2(0.034, 0), Vector2(0.032, 0.008), Vector2(0.022, 0.005), Vector2(0.014, 0.013), Vector2(0, 0.016)], 14)
	m.xf = Transform3D()
	m.tone = Mats.WALNUT
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_column(m, Vector3(x * (h.x - 0.025), -h.y + 0.04, z * (h.z - 0.025)), v.y - 0.10, 0.036)
	m.tone = NONE
	_lid(m, Vector2(h.x - 0.06, h.z - 0.06), -h.y - 0.10, -1.0)
	_belt(m, Vector2(h.x - 0.06, h.z - 0.06), [Vector2(-h.y - 0.10, 0), Vector2(-h.y - 0.085, 0.02), Vector2(-h.y - 0.05, 0.03), Vector2(-h.y - 0.03, 0.08), Vector2(-h.y - 0.005, 0.10), Vector2(-h.y + 0.030, 0.10), Vector2(-h.y + 0.040, 0.075), Vector2(-h.y + 0.040, 0.0)])
	_belt(m, Vector2(h.x, h.z), [Vector2(h.y - 0.065, -0.04), Vector2(h.y - 0.060, 0.025), Vector2(h.y - 0.020, 0.030), Vector2(h.y - 0.005, 0.070), Vector2(h.y + 0.030, 0.085), Vector2(h.y + 0.040, 0.075)])
	m.tone = Mats.HONEY
	for k in 4:
		_side(m, PI * 0.5 * k)
		_dentils(m, -h.x, h.x, h.y - 0.040, h.z + 0.038, Vector3(0.026, 0.030, 0.026))
	m.xf = Transform3D()
	m.tone = Mats.GREEN                          # Haube wie aus patiniertem Kupfer
	_belt(m, Vector2(0.02, 0.02), [Vector2(h.y + 0.040, h.x + 0.055), Vector2(h.y + 0.070, h.x - 0.02), Vector2(h.y + 0.115, h.x - 0.13), Vector2(h.y + 0.18, h.x - 0.22), Vector2(h.y + 0.26, h.x - 0.28), Vector2(h.y + 0.34, h.x - 0.38), Vector2(h.y + 0.38, 0.03)])
	m.tone = Mats.BRASS
	m.lathe(Vector3(0, h.y + 0.37, 0), [Vector2(0.060, 0), Vector2(0.060, 0.012), Vector2(0.022, 0.030), Vector2(0.020, 0.050), Vector2(0.050, 0.075), Vector2(0.058, 0.105), Vector2(0.046, 0.137), Vector2(0.016, 0.155), Vector2(0.010, 0.185), Vector2(0, 0.26)], 20)


## Schaft der Uhr: achteckig wirkend durch breite Fasen, mit Kassetten, Basis und Kapitell
static func _clock_post(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var w := h.x - 0.03
	for k in 4:
		_side(m, PI * 0.5 * k)
		_panelled(m, Rect2(-w, -h.y, w * 2.0, v.y), w, w - 0.05, 0.055, [Vector2(-0.42, 0.62)], [1], Mats.BRASS, Mats.MAHOGANY)
	m.xf = Transform3D()
	_belt(m, Vector2(w, w), [Vector2(-h.y, 0.05), Vector2(-h.y + 0.34, 0.05), Vector2(-h.y + 0.36, 0.035), Vector2(-h.y + 0.40, 0.038), Vector2(-h.y + 0.43, 0.006), Vector2(-h.y + 0.45, 0.0)])
	_belt(m, Vector2(w, w), [Vector2(h.y - 0.24, 0.0), Vector2(h.y - 0.23, 0.016), Vector2(h.y - 0.21, 0.016), Vector2(h.y - 0.20, 0.004), Vector2(h.y - 0.13, 0.006), Vector2(h.y - 0.05, 0.075), Vector2(h.y - 0.03, 0.09), Vector2(h.y, 0.09)])
	m.tone = Mats.BRASS
	_belt(m, Vector2(w, w), [Vector2(-h.y + 0.452, 0.001), Vector2(-h.y + 0.458, 0.008), Vector2(-h.y + 0.468, 0.008), Vector2(-h.y + 0.474, 0.001)])


## Pfosten im Durchgang: Sockel, Kassette mit Kanneluren, Kapitell
static func _arch_post(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var half := Vector2(h.x - 0.025, h.z - 0.025)
	for k in 4:
		var wide := half.x if k % 2 == 0 else half.y
		var out := half.y if k % 2 == 0 else half.x
		_side(m, PI * 0.5 * k)
		if k % 2 == 0:           # schmale Seite: drei Hohlkehlen
			m.face(Rect2(-wide, -h.y, wide * 2.0, 0.80), out)
			m.face(Rect2(-wide, h.y - 0.52, wide * 2.0, 0.52), out)
			var a := -h.y + 0.80
			var b := h.y - 0.52
			var pr := [Vector2(-wide, 0)]
			for i in 3:
				var c := (i - 1) * 0.055
				pr.append_array([Vector2(c - 0.021, 0), Vector2(c - 0.014, -0.012), Vector2(c, -0.017), Vector2(c + 0.014, -0.012), Vector2(c + 0.021, 0)])
			pr.append(Vector2(wide, 0))
			for i in pr.size() - 1:
				var p: Vector2 = pr[i]
				var q: Vector2 = pr[i + 1]
				var d := q - p
				if d.length() > 0.0001:
					m.quad(Vector3(p.x, a, out + p.y), Vector3(q.x, a, out + q.y), Vector3(q.x, b, out + q.y), Vector3(p.x, b, out + p.y), Vector3(-d.y, 0, d.x).normalized(), Vector2(p.x, a), Vector2(q.x, a), Vector2(q.x, b), Vector2(p.x, b))
		else:                    # Laibung: Kassetten übereinander
			_panelled(m, Rect2(-wide, -h.y, wide * 2.0, v.y), out, out - 0.04, 0.07, [Vector2(-h.y + 0.50, -0.25), Vector2(-0.13, h.y - 0.36)], [1, 1], Mats.BRASS, Mats.MAHOGANY)
	m.xf = Transform3D()
	m.tone = Mats.EBONY
	_belt(m, half, [Vector2(-h.y, 0.022), Vector2(-h.y + 0.085, 0.022), Vector2(-h.y + 0.10, 0.012), Vector2(-h.y + 0.115, 0.0)])
	m.tone = NONE
	_belt(m, half, [Vector2(h.y - 0.24, 0.0), Vector2(h.y - 0.23, 0.014), Vector2(h.y - 0.215, 0.014), Vector2(h.y - 0.205, 0.004), Vector2(h.y - 0.15, 0.004), Vector2(h.y - 0.08, 0.035), Vector2(h.y - 0.06, 0.050), Vector2(h.y, 0.050)])
	m.tone = Mats.BRASS
	_belt(m, half, [Vector2(h.y - 0.262, 0.001), Vector2(h.y - 0.257, 0.007), Vector2(h.y - 0.249, 0.007), Vector2(h.y - 0.244, 0.001)])


## Emailliertes Zifferblatt, in der Mitte leicht vertieft
static func _dial(m: MeshKit, v: Vector3) -> void:
	var r := v.x * 0.5 - 0.02
	m.tone = Color(0.95, 0.94, 0.89, Mats.LACQUER)
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var z := v.z * 0.5
	m.lathe(Vector3.ZERO, [Vector2(r, -z), Vector2(r, z), Vector2(r * 0.62, z), Vector2(r * 0.60, z - 0.004), Vector2(0, z - 0.004)], 48)


const NUMERALS: Array[String] = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

## Messingring, Minutenstriche, römische Ziffern und durchbrochene Zeiger
static func _hands(m: MeshKit, v: Vector3) -> void:
	var r := v.x * 0.5 - 0.02
	var z := v.z * 0.5
	m.tone = Mats.BRASS
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	m.lathe(Vector3.ZERO, [Vector2(r + 0.030, -z), Vector2(r + 0.030, z + 0.008), Vector2(r + 0.020, z + 0.020), Vector2(r + 0.006, z + 0.020), Vector2(r - 0.004, z + 0.010), Vector2(r - 0.010, z)], 48)
	m.xf = Transform3D()
	m.tone = Mats.SOOT
	var strip := func(turn: Basis, x: float, y: float, w: float, tall: float, lean: float) -> void:
		var up := Vector3(sin(lean), cos(lean), 0) * tall * 0.5
		var side := Vector3(w * 0.5, 0, 0)
		var c := Vector3(x, y, z + 0.0015)
		m.quad(turn * (c - up - side), turn * (c - up + side), turn * (c + up + side), turn * (c + up - side), Vector3.BACK)
	for i in 60:
		strip.call(Basis(Vector3.BACK, -TAU * i / 60.0), 0.0, r - 0.022, 0.008 if i % 5 == 0 else 0.003, 0.018, 0.0)
	for i in 12:
		var turn := Basis(Vector3.BACK, -TAU * i / 12.0)
		var text := NUMERALS[i]
		var wide := 0.0
		for c in text:
			wide += 0.016 if c == "I" else 0.032
		var x := -wide * 0.5
		for c in text:
			match c:
				"I":
					strip.call(turn, x + 0.008, r - 0.072, 0.008, 0.062, 0.0)
					x += 0.016
				"V":
					strip.call(turn, x + 0.010, r - 0.072, 0.009, 0.062, -0.22)
					strip.call(turn, x + 0.022, r - 0.072, 0.005, 0.062, 0.22)
					x += 0.032
				"X":
					strip.call(turn, x + 0.016, r - 0.072, 0.009, 0.062, -0.34)
					strip.call(turn, x + 0.016, r - 0.072, 0.005, 0.062, 0.34)
					x += 0.032
	for q: Array in [[PI / 3.0, 0.155, 0.017, 0.010], [-PI / 3.0, 0.245, 0.011, 0.016]]:          # zehn nach zehn
		m.xf = Transform3D(Basis(Vector3.BACK, q[0]), Vector3(0, 0, z + q[3]))
		m.box(Vector3(0, q[1] * 0.28, 0), Vector3(q[2], q[1] * 0.72, 0.004), Basis(), 0.0)
		var ring := PackedVector3Array()
		for i in 18:
			ring.append(Vector3(cos(TAU * i / 18.0) * 0.019, q[1] * 0.72 + sin(TAU * i / 18.0) * 0.019, 0))
		m.tube(ring, 0.0035, 6, true)
		m.tri(Vector3(-0.009, q[1] * 0.78, 0.002), Vector3(0.009, q[1] * 0.78, 0.002), Vector3(0, q[1] * 1.12, 0.002), Vector3.BACK, Vector3.BACK, Vector3.BACK)
	m.tone = Mats.BRASS
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, z))
	m.lathe(Vector3.ZERO, [Vector2(0.018, 0), Vector2(0.018, 0.018), Vector2(0.010, 0.024), Vector2(0, 0.025)], 16)


## Holzschild hinter der Wandlampe
static func _lamp(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.frame(Rect2(-h.x, -h.y, v.x, v.y), [Vector2(0, -h.z), Vector2(0, h.z - 0.016), Vector2(0.010, h.z - 0.010), Vector2(0.018, h.z), Vector2(0.024, h.z)])
	m.face(Rect2(-h.x, -h.y, v.x, v.y).grow(-0.024), h.z)


## Straßenlaterne: Hülse über dem Pfahl, Kelch, vier geschwungene Streben um die Glaskugel, Haube mit Spitze
static func _lantern(m: MeshKit, v: Vector3) -> void:
	var y := -v.y * 0.5
	m.box(Vector3(0, y + 0.045, 0), Vector3(0.17, 0.09, 0.17), Basis(), 0.012)
	m.lathe(Vector3(0, y, 0), [Vector2(0.095, 0.085), Vector2(0.098, 0.100), Vector2(0.060, 0.118), Vector2(0.040, 0.150), Vector2(0.036, 0.190), Vector2(0.052, 0.200), Vector2(0.052, 0.214), Vector2(0.040, 0.224), Vector2(0.070, 0.250), Vector2(0.112, 0.272), Vector2(0.118, 0.290), Vector2(0.0, 0.292)], 28)
	for i in 4:
		var b := Basis(Vector3.UP, PI * (0.25 + 0.5 * i))
		var bar := PackedVector3Array()
		for k in 9:
			var u := k / 8.0
			bar.append(b * Vector3(lerpf(0.108, 0.140, u) + 0.028 * sin(u * PI), y + 0.285 + u * 0.290, 0))
		m.tube(bar, 0.0075, 8)
		var curl := PackedVector3Array()
		for k in 14:                 # Ranke unter dem Kelch
			var a := k / 13.0 * TAU * 0.80
			var r := 0.040 * (1.0 - k / 13.0 * 0.65)
			curl.append(b * Vector3(0.078 + cos(a + 2.4) * r, y + 0.190 + sin(a + 2.4) * r, 0))
		m.tube(curl, 0.0050, 6)
	m.lathe(Vector3(0, y, 0), [Vector2(0.130, 0.568), Vector2(0.172, 0.570), Vector2(0.178, 0.582), Vector2(0.170, 0.594), Vector2(0.148, 0.604), Vector2(0.136, 0.634), Vector2(0.096, 0.672), Vector2(0.050, 0.692), Vector2(0.032, 0.700), Vector2(0.034, 0.716), Vector2(0.018, 0.728), Vector2(0.014, 0.744), Vector2(0.022, 0.758), Vector2(0.014, 0.776), Vector2(0.0, 0.800)], 32)
	m.lathe(Vector3(0, y, 0), [Vector2(0.0, 0.575), Vector2(0.135, 0.569)], 32)


## Glas und Licht der fertigen Laterne. Was in der Gruppe "night" ist, schaltet gear.gd am Abend ein.
static func lantern_light(v: Vector3, night: bool) -> Node3D:
	var n := Node3D.new()
	n.position.y = -v.y * 0.5 + 0.425
	for on: bool in [false, true]:
		var g := MeshInstance3D.new()
		g.mesh = _opal(0.108 if not on else 0.1085)
		g.material_override = Mats.glowing(Color(1.0, 0.80, 0.50), 2.4) if on else Mats.paint(Color(0.90, 0.89, 0.84), 0.18)
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(g)
		if on:
			g.add_to_group("night")
			g.visible = night
			var l := _soft_light(9.5, 6.0)
			l.distance_fade_begin = 38.0
			g.add_child(l)
	return n


static func _opal(r: float) -> Mesh:
	var k := MeshKit.new()
	var pr := []
	for i in 13:
		var a := PI * i / 12.0
		pr.append(Vector2(sin(a) * r, -cos(a) * r * 1.18))
	k.lathe(Vector3.ZERO, pr, 24)
	return k.mesh()


## Licht ohne Schatten und ohne Schein im Nebel, das in der Ferne ausgeht
static func _soft_light(reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.50)
	l.light_energy = energy
	l.omni_range = reach
	l.light_volumetric_fog_energy = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 10.0
	return l


const PENDANTS: Array[Vector2] = [Vector2(-10.2, 5.2), Vector2(-3.8, 5.2), Vector2(-10.2, 14.65), Vector2(-3.8, 14.65), Vector2(-10.2, 19.35), Vector2(-3.8, 19.35), Vector2(-10.2, 28.8), Vector2(-3.8, 28.8)]
const BEAMS := 9.0                   ## Unterkante der Deckenbalken

## Hängelampen unter den Deckenbalken. Sie sind da, sobald Mauern und Dach stehen. Echtes Licht kommt nur aus dreien, der Rest leuchtet selbst.
static func pendants() -> Node3D:
	var n := Node3D.new()
	n.transform = Station.TO
	var metal := MeshKit.new()
	var glass := MeshKit.new()
	for q in PENDANTS:
		var c := Vector3(q.x, 5.30, q.y)
		metal.tube(PackedVector3Array([c + Vector3(0, 0.40, 0), Vector3(q.x, BEAMS, q.y)]), 0.011, 8)
		metal.lathe(Vector3(q.x, BEAMS, q.y), [Vector2(0, -0.075), Vector2(0.022, -0.070), Vector2(0.034, -0.040), Vector2(0.075, -0.018), Vector2(0.080, 0.0)], 20)
		metal.lathe(c, [Vector2(0.30, 0.055), Vector2(0.312, 0.060), Vector2(0.305, 0.075), Vector2(0.25, 0.150), Vector2(0.16, 0.215), Vector2(0.085, 0.250), Vector2(0.060, 0.270), Vector2(0.060, 0.330), Vector2(0.036, 0.350), Vector2(0.030, 0.400), Vector2(0, 0.420)], 32)
		metal.lathe(c, [Vector2(0.07, 0.235), Vector2(0.15, 0.205), Vector2(0.24, 0.142), Vector2(0.30, 0.055)], 32)
		metal.lathe(c, [Vector2(0, -0.185), Vector2(0.014, -0.175), Vector2(0.018, -0.158), Vector2(0.010, -0.148), Vector2(0.020, -0.135), Vector2(0.0, -0.130)], 14)
		var pr := []
		for i in 11:
			var a := PI * i / 10.0
			pr.append(Vector2(sin(a) * 0.15, -cos(a) * 0.14 + 0.02))
		glass.lathe(c, pr, 20)
	for k: Array in [[metal, Mats.brass()], [glass, Mats.glowing(Color(1.0, 0.80, 0.52), 1.9)]]:
		var g := MeshInstance3D.new()
		g.mesh = Decor.lods(k[0].mesh())
		g.material_override = k[1]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.add_child(g)
	for z: float in [5.2, 17.0, 28.8]:
		var l := _soft_light(8.5, 1.5)
		l.position = Vector3(-7.0, 4.9, z)
		n.add_child(l)
	return n


## Wandlampe: Rosette, geschwungener Arm mit Ranke, Kelch und Krone aus Messing
static func _lamp_arm(m: MeshKit, v: Vector3) -> void:
	var z := v.z * 0.5
	m.tone = Mats.BRASS
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.07, z))
	m.lathe(Vector3.ZERO, [Vector2(0.050, 0), Vector2(0.048, 0.006), Vector2(0.036, 0.010), Vector2(0.030, 0.007), Vector2(0.018, 0.018), Vector2(0, 0.024)], 20)
	m.xf = Transform3D()
	var arm := PackedVector3Array()
	for i in 13:
		var u := i / 12.0
		arm.append(Vector3(0, -0.07 - 0.065 * sin(u * PI) + 0.045 * u, lerpf(z, 0.16, u)))
	m.tube(arm, 0.0075, 8)
	var curl := PackedVector3Array()
	for i in 16:
		var a := i / 15.0 * TAU * 0.85
		var r := 0.030 * (1.0 - i / 15.0 * 0.70)
		curl.append(Vector3(0, -0.055 + cos(a + 2.6) * r, z + 0.052 + sin(a + 2.6) * r))
	m.tube(curl, 0.0045, 6)
	m.lathe(Vector3(0, 0, 0.16), [Vector2(0.0, -0.045), Vector2(0.010, -0.040), Vector2(0.014, -0.028), Vector2(0.008, -0.018), Vector2(0.018, -0.008), Vector2(0.046, 0.006), Vector2(0.050, 0.018), Vector2(0.042, 0.024), Vector2(0, 0.022)], 20)
	m.lathe(Vector3(0, 0, 0.16), [Vector2(0.055, 0.188), Vector2(0.056, 0.196), Vector2(0.040, 0.212), Vector2(0.016, 0.222), Vector2(0.010, 0.234), Vector2(0.015, 0.244), Vector2(0, 0.262)], 20)


## Sockel für Statuen und Vasen: Fußplatte mit Kehle und ein Schild aus Messing
static func _pedestal(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.tone = Mats.GREEN_MARBLE
	_belt(m, Vector2(h.x, h.z), [Vector2(-h.y, 0.05), Vector2(-h.y + 0.12, 0.05), Vector2(-h.y + 0.135, 0.035), Vector2(-h.y + 0.150, 0.038), Vector2(-h.y + 0.175, 0.010), Vector2(-h.y + 0.190, 0.001)])
	_belt(m, Vector2(h.x, h.z), [Vector2(h.y - 0.205, 0.001), Vector2(h.y - 0.195, 0.012), Vector2(h.y - 0.180, 0.016), Vector2(h.y - 0.165, 0.012), Vector2(h.y - 0.155, 0.001)])
	m.tone = Mats.BRASS
	m.frame(Rect2(-0.17, -0.02, 0.34, 0.15), [Vector2(0, h.z), Vector2(0.004, h.z + 0.010), Vector2(0.012, h.z + 0.010), Vector2(0.015, h.z + 0.006)])
	m.tone = Mats.SOOT
	m.face(Rect2(-0.155, -0.005, 0.31, 0.12), h.z + 0.006)


## Unterbau der Uhr: Fußleiste, Kante und ein vertieftes Feld, an drei Seiten. Die vierte stößt an die andere Hälfte.
static func _plinth(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.tone = Mats.GREEN_MARBLE
	for q: Array in [[0.0, h.x, h.z], [PI * 0.5, h.z, h.x], [-PI * 0.5, h.z, h.x]]:
		_side(m, q[0])
		var a: float = -q[1] - (0.04 if q[0] <= 0.0 else 0.0)
		var b: float = q[1] + (0.04 if q[0] >= 0.0 else 0.0)
		m.run(a, b, [Vector2(-h.y, q[2] + 0.04), Vector2(-h.y + 0.09, q[2] + 0.04), Vector2(-h.y + 0.105, q[2] + 0.024), Vector2(-h.y + 0.12, q[2] + 0.026), Vector2(-h.y + 0.14, q[2] + 0.001)], q[2])
		m.run(a, b, [Vector2(h.y - 0.075, q[2] + 0.001), Vector2(h.y - 0.060, q[2] + 0.022), Vector2(h.y - 0.040, q[2] + 0.034), Vector2(h.y - 0.006, q[2] + 0.040), Vector2(h.y + 0.002, q[2] + 0.034), Vector2(h.y + 0.002, q[2] - 0.05)], q[2] - 0.05)


## Seiten der Wartesaalbänke: gegossene Ranken in Grün mit Messingknauf, statt der glatten Bügel am Bahnsteig
static func _hall_arms(m: MeshKit, s: Vector3) -> void:
	var lean := Basis(Vector3.RIGHT, -0.20)
	var y := -s.y * 0.5
	for x: float in [-0.70, 0.70]:
		m.box(Shapes.slat(4)[0] + lean * Vector3(x, 0.0, -0.024), Vector3(0.06, 0.50, 0.012), lean, 0.003)
		m.box(Vector3(x, y - 0.004, 0.02), Vector3(0.06, 0.010, 0.46), Basis(), 0.002)
	for x: float in [-0.965, 0.965]:
		m.tone = Mats.GREEN
		m.tube(PackedVector3Array([Vector3(x, y + 0.29, -0.20), Vector3(x, y + 0.305, -0.08), Vector3(x, y + 0.30, 0.10), Vector3(x, y + 0.27, 0.20), Vector3(x, y + 0.22, 0.235), Vector3(x, y + 0.12, 0.215), Vector3(x, y + 0.02, 0.20)]), 0.013, 8)
		for q: Array in [[Vector2(0.10, 0.16), 0.085, 0.4, 1.0], [Vector2(-0.07, 0.13), 0.085, 2.4, -1.0]]:
			var curl := PackedVector3Array()
			for i in 22:
				var u := i / 21.0
				var a: float = q[2] + q[3] * u * TAU * 1.35
				var r: float = q[1] * (1.0 - 0.80 * u)
				curl.append(Vector3(x, y + q[0].y + sin(a) * r, q[0].x + cos(a) * r))
			m.tube(curl, 0.0075, 6)
		m.tone = Mats.BRASS
		m.lathe(Vector3(x, y + 0.295, 0.13), [Vector2(0.012, 0), Vector2(0.020, 0.012), Vector2(0.024, 0.026), Vector2(0.016, 0.040), Vector2(0, 0.046)], 12)


## Hallenboden: helle Platten mit dunklen Rauten an den Ecken und einem dunklen Band
static func _tiles(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	m.box(Vector3(0, -0.012, 0), v - Vector3(0, 0.024, 0), Basis(), 0.004)
	var nx := 4
	var nz := 4
	var s := Vector2(v.x / nx, v.z / nz)
	for i in nx:
		for k in nz:
			var c := Vector3((i - 1.5) * s.x, h.y, (k - 1.5) * s.y)
			m.tone = Color(0.80, 0.75, 0.66, Mats.VEINED) if (i + k) % 2 == 0 else Color(0.74, 0.69, 0.60, Mats.VEINED)
			m.box(c - Vector3(0, 0.03, 0), Vector3(s.x - 0.008, 0.06, s.y - 0.008), Basis(), 0.004)
	m.tone = Mats.GREEN_MARBLE
	for i in nx + 1:
		for k in nz + 1:                         # Rauten, am Rand nur die Hälfte
			var c := Vector2((i - 2) * s.x, (k - 2) * s.y)
			var p: Array[Vector2] = []
			for a in 4:
				p.append((c + Vector2.from_angle(PI * 0.5 * a) * 0.115).clamp(Vector2(-h.x + 0.004, -h.z + 0.004), Vector2(h.x - 0.004, h.z - 0.004)))
			var y := h.y + 0.0015
			m.quad(Vector3(p[0].x, y, p[0].y), Vector3(p[1].x, y, p[1].y), Vector3(p[2].x, y, p[2].y), Vector3(p[3].x, y, p[3].y), Vector3.UP)


# --- Tore ---

## Torbalken mit Gesims und Schriftfeld nach außen, innen schlichter
static func _entablature(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for f in 2:
		_side(m, PI * f)
		m.tone = NONE
		m.run(-h.x, h.x, [Vector2(-h.y, 0.0), Vector2(-h.y, h.z - 0.02), Vector2(-h.y + 0.06, h.z - 0.02), Vector2(-h.y + 0.06, h.z - 0.008), Vector2(-h.y + 0.11, h.z - 0.008), Vector2(-h.y + 0.125, h.z + 0.008), Vector2(-h.y + 0.14, h.z + 0.008), Vector2(-h.y + 0.14, h.z - 0.02), Vector2(h.y - 0.13, h.z - 0.02), Vector2(h.y - 0.12, h.z + 0.01), Vector2(h.y - 0.075, h.z + 0.02), Vector2(h.y - 0.045, h.z + 0.055), Vector2(h.y - 0.01, h.z + 0.065), Vector2(h.y, h.z + 0.055), Vector2(h.y, 0.0)])
		m.tone = Mats.HONEY
		_dentils(m, -h.x + 0.02, h.x - 0.02, h.y - 0.100, h.z + 0.016, Vector3(0.05, 0.045, 0.04))
		m.tone = Mats.GREEN
		m.quad(Vector3(-1.62, -h.y + 0.15, h.z - 0.016), Vector3(1.62, -h.y + 0.15, h.z - 0.016), Vector3(1.62, h.y - 0.14, h.z - 0.016), Vector3(-1.62, h.y - 0.14, h.z - 0.016), Vector3.BACK)
		m.tone = Mats.BRASS
		m.frame(Rect2(-1.64, -h.y + 0.142, 3.28, v.y - 0.274), [Vector2(0, h.z - 0.02), Vector2(0.003, h.z - 0.006), Vector2(0.012, h.z - 0.006), Vector2(0.016, h.z - 0.016)])


## Zierat auf den Bögen über dem Tor: Wulst am Rand, vertieft wirkendes Feld, Rosette
static func pediment(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	var top := PackedVector3Array()
	var inner := PackedVector2Array()
	for i in 29:
		var x := lerpf(-1.0, 1.0, i / 28.0)
		top.append(Vector3(x * h.x, h.y * (1.0 - x * x), h.z))
		inner.append(Vector2(x * (h.x - 0.10), -h.y + 0.06 + (h.y * (2.0 - x * x) - 0.13) * 1.0))
	m.tube(top, 0.024, 8)
	m.tone = Mats.GREEN
	for i in 28:
		var a := inner[i]
		var b := inner[i + 1]
		m.quad(Vector3(a.x, -h.y + 0.06, h.z + 0.003), Vector3(b.x, -h.y + 0.06, h.z + 0.003), Vector3(b.x, b.y, h.z + 0.003), Vector3(a.x, a.y, h.z + 0.003), Vector3.BACK)
	m.tone = Mats.BRASS
	var line := PackedVector3Array([Vector3(inner[0].x, -h.y + 0.06, h.z + 0.004)])
	for q in inner:
		line.append(Vector3(q.x, q.y, h.z + 0.004))
	line.append(Vector3(inner[28].x, -h.y + 0.06, h.z + 0.004))
	m.tube(line, 0.008, 6, true)
	var r := minf(0.24, h.y * 0.58)
	m.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h.y * 0.06, h.z))
	m.lathe(Vector3.ZERO, [Vector2(r, 0.0), Vector2(r, 0.018), Vector2(r * 0.90, 0.028), Vector2(r * 0.82, 0.018), Vector2(r * 0.78, 0.004)], 32)
	m.lathe(Vector3.ZERO, [Vector2(r * 0.26, 0.004), Vector2(r * 0.24, 0.026), Vector2(r * 0.12, 0.034), Vector2(0, 0.036)], 20)
	m.xf = Transform3D()
	for i in 8:                  # Speichen, wie ein Rad
		var d := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
		m.tube(PackedVector3Array([Vector3(d.x * r * 0.2, h.y * 0.06 + d.y * r * 0.2, h.z + 0.014), Vector3(d.x * r * 0.84, h.y * 0.06 + d.y * r * 0.84, h.z + 0.014)]), r * 0.045, 6)
	m.tone = NONE


## Füllungen eines Türflügels: unten eine, in der Mitte zwei hohe, oben zwei kleine
const ROWS: Array[Vector2] = [Vector2(0.36, 0.98), Vector2(1.10, 2.42), Vector2(2.54, 3.12)]

static func _leaf(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for f in 2:
		_side(m, PI * f)
		_panelled(m, Rect2(-h.x, -h.y, v.x, v.y), h.z, 0.0, 0.125, ROWS.map(func(r: Vector2) -> Vector2: return r - Vector2.ONE * h.y), [1, 2, 2], Mats.BRASS, Mats.GREEN)
	# Anschlagleiste an der freien Kante: Beide Leisten treffen sich in der Mitte, sonst schaut man durch den Spalt
	m.xf = Transform3D()
	m.tone = NONE
	m.box(Vector3(h.x + 0.0008, 0, 0), Vector3(0.008, v.y - 0.01, 0.040))


## Beschläge: Trittblech, Griffstange mit Kugeln, Schlossplatte und Türbänder
static func _handles(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for f in 2:
		_side(m, PI * f)
		var s := 1.0 - 2.0 * f
		var x := s * (h.x - 0.065)
		m.tone = Mats.BRASS
		m.box(Vector3(0, -h.y + 0.15, h.z + 0.002), Vector3(v.x - 0.08, 0.24, 0.006), Basis(), 0.002)
		m.box(Vector3(x, -h.y + 1.28, h.z + 0.002), Vector3(0.075, 0.66, 0.008), Basis(), 0.003)
		m.tube(PackedVector3Array([Vector3(x, -h.y + 1.04, h.z + 0.055), Vector3(x, -h.y + 1.52, h.z + 0.055)]), 0.013, 12)
		for y: float in [1.03, 1.53]:
			m.tube(PackedVector3Array([Vector3(x, -h.y + y, h.z), Vector3(x, -h.y + y, h.z + 0.055)]), 0.009, 8)
			m.lathe(Vector3(x, -h.y + y, h.z + 0.055), [Vector2(0, -0.022), Vector2(0.016, -0.015), Vector2(0.022, 0), Vector2(0.016, 0.015), Vector2(0, 0.022)], 14)
	m.xf = Transform3D()
	for y: float in [-1.30, 0.0, 1.30]:
		m.lathe(Vector3(-h.x, y, 0), [Vector2(0, -0.10), Vector2(0.012, -0.085), Vector2(0.016, -0.07), Vector2(0.016, 0.07), Vector2(0.012, 0.085), Vector2(0, 0.10)], 12)


## Oberlicht: Rahmen mit Nut und Sprossen wie Sonnenstrahlen
static func _fanlight(m: MeshKit, v: Vector3) -> void:
	var h := v * 0.5
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * (h.x - 0.045), 0, 0), Vector3(0.09, v.y, v.z), Basis(), 0.006, Vector2(x, 0.1))
	for y: float in [-1.0, 1.0]:
		m.box(Vector3(0, y * (h.y - 0.045), 0), Vector3(v.x - 0.18, 0.09, v.z), Basis(), 0.006, Vector2(0.2, y))
	Shapes._groove(m, Vector2(-h.x + 0.09, -h.y + 0.09), Vector2(h.x - 0.09, h.y - 0.09))
	var foot := Vector2(0, -h.y + 0.14)
	var reach := Vector2(h.x - 0.12, v.y - 0.26)
	for f: float in [-1.0, 1.0]:
		var z := f * 0.030
		for i in range(1, 8):                    # Strahlen bis an den Rahmen
			var d := Vector2.from_angle(PI * i / 8.0)
			var far := minf(reach.x / maxf(absf(d.x), 0.001), reach.y / maxf(d.y, 0.001))
			var a := foot + d * 0.20
			var b := foot + d * far
			m.box(Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z), Vector3(a.distance_to(b), 0.030, 0.030), Basis(Vector3.BACK, d.angle()), 0.006)
		m.tone = Mats.BRASS
		for r: float in [0.20, 0.52]:
			var ring := PackedVector3Array()
			for i in 25:
				ring.append(Vector3(foot.x + cos(PI * i / 24.0) * r, foot.y + sin(PI * i / 24.0) * r, z + f * 0.010))
			m.tube(ring, 0.012, 8)
		m.tone = NONE


# --- Schrift ---

const TRAINS := [["08:05", "Walnut Hill", "1"], ["08:40", "Oakridge", "2"], ["09:15", "Stonebridge", "1"], ["10:10", "Lakeside", "2"], ["11:25", "Copper Falls", "1"], ["12:50", "Pinewood", "2"], ["14:30", "Harbour Town", "1"], ["16:45", "Maple Junction", "2"]]

static func _text(what: String, size: float, at: Vector3, color: Color, far := 22.0) -> Label3D:
	var l := Label3D.new()
	l.text = what
	l.font = UiKit.SIGN
	l.font_size = 64
	l.pixel_size = size / 64.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.position = at
	l.visibility_range_end = far
	return l


## Beschriftung eines fertigen Teils, null ohne
static func writing(p: Plan.Part) -> Node3D:
	var h := p.size * 0.5
	var gold := Color(0.93, 0.76, 0.42)
	match p.shape:
		&"timetable":
			var n := Node3D.new()
			n.add_child(_text("DEPARTURES", 0.12, Vector3(0, 0.525, h.z - 0.042), gold))
			for k in 3:                  # je Spalte ein Text
				var rows := TRAINS.map(func(q: Array) -> String: return q[k])
				var l := _text("\n".join(rows), 0.082, Vector3([-h.x + 0.18, -h.x + 0.62, h.x - 0.20][k], -0.0975, h.z - 0.029), Color(0.93, 0.90, 0.80), 14.0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if k == 2 else HORIZONTAL_ALIGNMENT_LEFT
				l.line_spacing = 0.135 / l.pixel_size - l.font.get_height(64)
				n.add_child(l)
			return n
		&"wicket":
			var x := (Station.TO.affine_inverse() * p.xform.origin).x
			return _text(str(1 + roundi((x + 12.55) / 1.5)), 0.07, Vector3(0, h.y + 0.095, 0.030), Color(0.12, 0.12, 0.12), 14.0)
		&"entablature":
			return _text("CENTRAL STATION", 0.19, Vector3(0, 0.0, h.z + 0.004), gold, 70.0)
	return null
