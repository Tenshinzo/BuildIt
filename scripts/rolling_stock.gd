class_name RollingStock
extends RefCounted
## Lok und Wagen der Lieferzüge. Beide sind prozedural gebaut und liegen fertig samt Fernstufen in models/train, damit beim
## Einfahren nichts stockt. Nach einer Änderung hier: godot --headless --path . -s tools/bake_train.gd
## Die Lok schaut nach -z, y = 0 ist die Oberkante der Schienen. Material und Masken: shaders/train.gdshader, tools/train_textures.py.

const DIR := "res://models/train/"
const FLOOR := 0.80                  ## Ladefläche über den Schienen

# Material für den Shader, steht in der Eckenfarbe
const SHEET := 0
const GREEN := 1
const BLACK := 2
const RED := 3
const STEEL := 4
const BRASS := 5
const COPPER := 6
const CAST := 7
const COAL := 8
const CREAM := 9
const LENS := 10
const EMBER := 11

## Dieselbe Liste wie in tools/train_textures.py
const RECTS := {
	"cab": Rect2(0, 0, 820, 563), "tank": Rect2(840, 0, 1075, 317), "rear": Rect2(1935, 0, 1160, 512), "beam": Rect2(3110, 0, 980, 140),
	"roof": Rect2(3110, 160, 980, 735), "boiler": Rect2(0, 580, 1240, 1308), "smokebox": Rect2(1260, 580, 240, 1380), "door": Rect2(1520, 580, 640, 640),
	"backhead": Rect2(2180, 580, 560, 504), "gauge": Rect2(2760, 580, 160, 160), "plate": Rect2(2760, 760, 330, 92), "works": Rect2(2760, 872, 160, 104),
	"frame": Rect2(1520, 1240, 1560, 88), "sill": Rect2(1520, 1348, 1560, 60), "board": Rect2(1520, 1428, 1560, 124), "end": Rect2(1520, 1572, 640, 124),
	"deck": Rect2(3110, 915, 980, 1130),
}

const AXLES: Array[float] = [-1.05, 0.10, 1.25]
const BIG := 0.42                    ## Halbmesser der Räder
const SMALL := 0.32
const CRANK := 0.20
const PINS := 0.90                   ## Abstand des Gestänges von der Mitte
const LONG := 1.15                   ## Länge der Treibstange
const HEAD_Y := 0.44                 ## Höhe des Kreuzkopfs

static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/train.gdshader")
		for k: String in ["sheet_a", "sheet_n", "sheet_o", "cast", "brushed", "paint", "coal"]:
			_mat.set_shader_parameter(k, load("res://textures/train/%s.webp" % k))
	return _mat


## Nachts brennen die Laternen, an allen Zügen gleich.
static func light(night: bool) -> void:
	material().set_shader_parameter("lit", float(night))


static func _part(to: Node3D, file: String, at := Transform3D(), group := "") -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = load(DIR + file + ".res")
	i.material_override = material()
	i.transform = at
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if group:
		i.add_to_group(group)
	if group in ["rod", "main", "cross"]:      # ihr Schatten ginge in dem der Räder unter
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(i)
	return i


## Räder und Gestänge stehen in den Gruppen "big", "small", "rod", "main" und "cross", turn() bewegt sie.
static func engine(toy := false) -> Node3D:
	var n := Node3D.new()
	_part(n, "engine")
	for z in AXLES:
		_part(n, "axle", Transform3D(Basis(), Vector3(0, BIG, z)), "big")
	for s: float in [-1.0, 1.0]:
		for q: Array in [["coupling", "rod"], ["main", "main"], ["cross", "cross"]]:
			_part(n, q[0], Transform3D(Basis(), Vector3(s * PINS, 0, 0)), q[1])
	pose(n, 0.6)
	if not toy:
		var l := SpotLight3D.new()       # ein Lichtkegel reicht für beide Laternen
		l.position = Vector3(0, 0.98, -3.0)
		l.rotation.x = -0.10
		l.light_color = Color(1.0, 0.80, 0.52)
		l.light_energy = 5.0
		l.spot_range = 22.0
		l.spot_angle = 34.0
		l.light_volumetric_fog_energy = 0.6
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.add_to_group("night")
		n.add_child(l)
	return n


static func wagon() -> Node3D:
	var n := Node3D.new()
	_part(n, "wagon")
	for z: float in [-1.9, 1.9]:
		_part(n, "small", Transform3D(Basis(), Vector3(0, SMALL, z)), "small")
	return n


## Räder, Kuppelstange, Treibstange und Kreuzkopf zu dieser Drehung der großen Räder. Links läuft eine Viertelumdrehung versetzt.
static func pose(n: Node3D, turn: float) -> void:
	for c in n.get_children():
		if c.is_in_group("big"):
			c.rotation.x = turn
		elif c.is_in_group("small"):
			c.rotation.x = turn * BIG / SMALL
		elif c.is_in_group("rod") or c.is_in_group("main") or c.is_in_group("cross"):
			var a := turn + (PI * 0.5 if c.position.x < 0.0 else 0.0)
			var pin := Vector2(AXLES[1] + sin(a) * CRANK, BIG + cos(a) * CRANK)      # z, y
			var head := pin.x - sqrt(LONG * LONG - (pin.y - HEAD_Y) * (pin.y - HEAD_Y))
			if c.is_in_group("rod"):
				c.position = Vector3(c.position.x, pin.y, pin.x)
			elif c.is_in_group("cross"):
				c.position = Vector3(c.position.x, HEAD_Y, head)
			else:
				c.position = Vector3(c.position.x, pin.y, pin.x)
				c.rotation.x = asin((HEAD_Y - pin.y) / LONG)


# --- Bauen, nur für tools/bake_train.gd ---

static func meshes() -> Dictionary:
	return {"engine": _engine(), "axle": _axle(BIG, 12, true), "small": _axle(SMALL, 8, false), "coupling": _coupling(), "main": _main(), "cross": _cross(), "wagon": _wagon()}


## dirt: Staub und Ruß nach der Höhe, nur für das, was sich nicht dreht
static func _kit(dirt: float) -> MeshKit:
	var k := MeshKit.new()
	k.tone = Color(0, dirt, 0, 0.5)
	return k


static func _use(k: MeshKit, id: int, oil := 0.0) -> void:
	k.tone.r = id / 16.0
	k.tone.b = oil


## Fläche mit einem Stück des Blatts. right und up: wie man sie von vorn sieht, part: welcher Teil des Stücks
static func _sheet(k: MeshKit, what: String, at: Vector3, right: Vector3, up: Vector3, part := Rect2(0, 0, 1, 1)) -> void:
	var was := k.tone
	_use(k, SHEET)
	var r: Rect2 = RECTS[what]
	var uv := func(x: float, y: float) -> Vector2: return (r.position + r.size * (part.position + part.size * Vector2(x, y))) / Vector2(4096, 2048)
	k.quad(at - right + up, at + right + up, at + right - up, at - right - up, right.cross(up).normalized(), uv.call(0, 0), uv.call(1, 0), uv.call(1, 1), uv.call(0, 1))
	k.tone = was


## Drehteil um eine beliebige Achse. pr: Halbmesser und Weg entlang der Achse
static func _turn(k: MeshKit, at: Vector3, axis: Vector3, pr: Array, sides := 24) -> void:
	var was := k.xf
	var u := axis.normalized()
	var x := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.UP).normalized()
	k.xf = was * Transform3D(Basis(x, u, x.cross(u)), at)
	k.lathe(Vector3.ZERO, pr, sides)
	k.xf = was


## Rundstab mit geschlossenen Enden
static func _bar(k: MeshKit, a: Vector3, b: Vector3, r: float, sides := 10) -> void:
	var l := a.distance_to(b)
	_turn(k, a, b - a, [Vector2(0, 0), Vector2(r * 0.8, 0), Vector2(r, r * 0.2), Vector2(r, l - r * 0.2), Vector2(r * 0.8, l), Vector2(0, l)], sides)


## Rohr mit runden Bögen durch diese Punkte
static func _pipe(k: MeshKit, p: Array, r: float, sides := 8, bend := 0.07) -> void:
	var q := PackedVector3Array([p[0]])
	for i in range(1, p.size() - 1):
		var a: Vector3 = p[i - 1]
		var b: Vector3 = p[i]
		var c: Vector3 = p[i + 1]
		var w := minf(bend, minf(a.distance_to(b), b.distance_to(c)) * 0.45)
		var from := b.move_toward(a, w)
		var to := b.move_toward(c, w)
		for e in 5:
			q.append(from.lerp(b, e / 4.0).lerp(b.lerp(to, e / 4.0), e / 4.0))
	q.append(p[-1])
	k.tube(q, r, sides)


## Sechskantmutter auf einem Bolzen
static func _nut(k: MeshKit, at: Vector3, axis: Vector3, r := 0.014) -> void:
	_turn(k, at, axis, [Vector2(r, 0), Vector2(r, r * 0.8), Vector2(r * 0.55, r * 0.9), Vector2(r * 0.55, r * 1.3), Vector2(0, r * 1.3)], 6)


## Handrad mit Speichen
static func _hand_wheel(k: MeshKit, at: Vector3, axis: Vector3, r: float) -> void:
	var u := axis.normalized()
	var x := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := u.cross(x)
	var rim := PackedVector3Array()
	for i in 18:
		rim.append(at + (x * cos(TAU * i / 18.0) + y * sin(TAU * i / 18.0)) * r)
	k.tube(rim, r * 0.13, 6, true)
	for i in 4:
		var d := x * cos(TAU * i / 4.0) + y * sin(TAU * i / 4.0)
		k.tube(PackedVector3Array([at, at + d * r]), r * 0.08, 6)
	_turn(k, at - u * r * 0.18, u, [Vector2(0, 0), Vector2(r * 0.24, 0), Vector2(r * 0.24, r * 0.36), Vector2(0, r * 0.36)], 10)


## Handstange auf Stützen mit Kugeln
static func _rail(k: MeshKit, a: Vector3, b: Vector3, out: Vector3, posts: int) -> void:
	_use(k, STEEL)
	_bar(k, a, b, 0.013)
	_use(k, BRASS)
	for i in posts:
		var at := a.lerp(b, (i + 0.5) / posts)
		_turn(k, at - out * 0.075, out, [Vector2(0.022, 0), Vector2(0.022, 0.008), Vector2(0.010, 0.014), Vector2(0.010, 0.048), Vector2(0.022, 0.060), Vector2(0.025, 0.075), Vector2(0.018, 0.092), Vector2(0, 0.098)], 10)


## Zug- und Stoßvorrichtung an einem Ende: Puffer, Haken mit Kette, Bremsschlauch. e zeigt nach außen
static func _coupler(k: MeshKit, z: float, e: float) -> void:
	var out := Vector3(0, 0, e)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 0.62, 0.66, z)
		_use(k, CAST)
		_turn(k, at, out, [Vector2(0.135, 0), Vector2(0.135, 0.018), Vector2(0.092, 0.024), Vector2(0.080, 0.050), Vector2(0.080, 0.105), Vector2(0.088, 0.110), Vector2(0.088, 0.130), Vector2(0.056, 0.132)], 24)
		for i in 4:
			_nut(k, at + Vector3(cos(PI * (0.25 + 0.5 * i)) * 0.112, sin(PI * (0.25 + 0.5 * i)) * 0.112, 0) + out * 0.018, out, 0.013)
		_use(k, STEEL, 0.7)
		_turn(k, at, out, [Vector2(0.052, 0.12), Vector2(0.052, 0.20)], 18)
		_use(k, STEEL, 0.25)
		_turn(k, at, out, [Vector2(0.050, 0.196), Vector2(0.165, 0.204), Vector2(0.172, 0.212), Vector2(0.168, 0.224), Vector2(0.11, 0.236), Vector2(0, 0.242)], 28)
	_use(k, CAST)
	_turn(k, Vector3(0, 0.66, z), out, [Vector2(0.075, 0), Vector2(0.075, 0.020), Vector2(0.045, 0.030), Vector2(0.035, 0.060)], 14)
	_use(k, STEEL, 0.5)
	_pipe(k, [Vector3(0, 0.66, z), Vector3(0, 0.66, z + e * 0.15), Vector3(0, 0.62, z + e * 0.21), Vector3(0, 0.67, z + e * 0.25), Vector3(0, 0.73, z + e * 0.20)], 0.021, 8, 0.06)
	for i in 3:                          # Kettenglieder hängen vom Haken
		var c := Vector3(0, 0.575 - i * 0.082, z + e * (0.17 - i * 0.012))
		var ring := PackedVector3Array()
		for a in 14:
			var q := Vector2(cos(TAU * a / 14.0) * 0.027, sin(TAU * a / 14.0) * 0.055)
			ring.append(c + (Vector3(q.x, q.y, 0) if i % 2 else Vector3(0, q.y, q.x)))
		k.tube(ring, 0.0095, 6, true)
	_use(k, CAST)                        # Bremsschlauch
	_pipe(k, [Vector3(0.27, 0.50, z - e * 0.05), Vector3(0.27, 0.50, z + e * 0.09), Vector3(0.27, 0.72, z + e * 0.11), Vector3(0.27, 0.74, z + e * 0.19), Vector3(0.24, 0.44, z + e * 0.20), Vector3(0.19, 0.36, z + e * 0.12)], 0.021, 8, 0.09)
	_use(k, BRASS)
	_turn(k, Vector3(0.19, 0.36, z + e * 0.12), Vector3(-0.5, -0.8, -0.8 * e), [Vector2(0.024, -0.01), Vector2(0.030, 0.0), Vector2(0.030, 0.03), Vector2(0, 0.034)], 12)


## Laterne mit Gehäuse, Messingring, gewölbtem Glas, Kamin und Bügel
static func _lamp(k: MeshKit, at: Vector3, e: float, r := 0.10) -> void:
	var out := Vector3(0, 0, e)
	_use(k, BLACK)
	_turn(k, at, out, [Vector2(0, -r * 1.05), Vector2(r * 0.72, -r * 1.02), Vector2(r * 0.95, -r * 0.8), Vector2(r * 0.95, r * 0.42)], 26)
	k.lathe(at, [Vector2(r * 0.42, r * 0.80), Vector2(r * 0.40, r * 1.22), Vector2(r * 0.62, r * 1.24), Vector2(r * 0.62, r * 1.36), Vector2(r * 0.25, r * 1.56), Vector2(0, r * 1.60)], 18)
	k.box(at - Vector3(0, r * 1.10, 0), Vector3(r * 1.1, r * 0.5, r * 1.2), Basis(), 0.006)
	_use(k, BRASS)
	_turn(k, at, out, [Vector2(r * 0.94, r * 0.34), Vector2(r * 1.10, r * 0.38), Vector2(r * 1.12, r * 0.52), Vector2(r * 1.02, r * 0.66), Vector2(r * 0.84, r * 0.64), Vector2(r * 0.82, r * 0.50)], 28)
	_pipe(k, [at + Vector3(-r * 0.55, r * 0.8, 0), at + Vector3(-r * 0.55, r * 1.95, 0), at + Vector3(r * 0.55, r * 1.95, 0), at + Vector3(r * 0.55, r * 0.8, 0)], 0.006, 6, 0.05)
	_use(k, LENS)
	_turn(k, at, out, [Vector2(r * 0.84, r * 0.50), Vector2(r * 0.70, r * 0.62), Vector2(r * 0.40, r * 0.72), Vector2(0, r * 0.76)], 24)


## Achse mit zwei Rädern. big: die rechte Kurbel steht oben, die linke eine Viertelumdrehung weiter
static func _axle(r: float, spokes: int, big: bool) -> MeshKit:
	var k := _kit(0.0)
	_use(k, CAST, 0.4)
	_bar(k, Vector3(-0.72, 0, 0), Vector3(0.72, 0, 0), 0.055, 16)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.755, 0, 0)
		var out := Vector3(s, 0, 0)
		# Radreifen: Lauffläche blank, innen der Spurkranz
		_use(k, STEEL, 0.15)
		_turn(k, c, out, [Vector2(r - 0.045, -0.052), Vector2(r + 0.020, -0.052), Vector2(r + 0.026, -0.044), Vector2(r + 0.020, -0.030), Vector2(r + 0.002, -0.022), Vector2(r - 0.003, 0.050), Vector2(r - 0.010, 0.056), Vector2(r - 0.045, 0.056)], 48)
		_use(k, RED if big else BLACK, 0.15)
		_turn(k, c, out, [Vector2(r - 0.088, -0.036), Vector2(r - 0.040, -0.040), Vector2(r - 0.040, 0.044), Vector2(r - 0.082, 0.040), Vector2(r - 0.090, 0.030), Vector2(r - 0.088, -0.036)], 48)
		for i in spokes:
			var a := TAU * (i + 0.5) / spokes
			var d := Vector3(0, cos(a), sin(a))
			var side := out.cross(d)
			var from := 0.055 if big else 0.045
			var ring := []
			for q: Array in [[from, 0.028, 0.032], [lerpf(from, r - 0.08, 0.55), 0.017, 0.023], [r - 0.082, 0.024, 0.024]]:
				var l := []
				for e in 8:
					var w := TAU * e / 8.0
					l.append([c + d * q[0] + side * cos(w) * q[1] + out * sin(w) * q[2], (side * cos(w) / q[1] + out * sin(w) / q[2]).normalized()])
				ring.append(l)
			for q in 2:
				for e in 8:
					var f := (e + 1) % 8
					k.quads(ring[q][e][0], ring[q][f][0], ring[q + 1][f][0], ring[q + 1][e][0], ring[q][e][1], ring[q][f][1], ring[q + 1][f][1], ring[q + 1][e][1])
		_turn(k, c, out, [Vector2(0.105 if big else 0.08, -0.045), Vector2(0.105 if big else 0.08, 0.040), Vector2(0.092 if big else 0.07, 0.054), Vector2(0.050, 0.056)], 24)
		_use(k, STEEL, 0.6)
		_turn(k, c, out, [Vector2(0.050, 0.050), Vector2(0.050, 0.070), Vector2(0.040, 0.078), Vector2(0, 0.078)], 18)
		if not big:
			continue
		var up := Vector3(0, 1, 0) if s > 0.0 else Vector3(0, cos(PI * 0.5), sin(PI * 0.5))
		var ahead := out.cross(up)
		# Gegengewicht gegenüber der Kurbel
		_use(k, RED, 0.15)
		var arc := 9
		for i in arc:
			var a0 := lerpf(-0.80, 0.80, i / float(arc))
			var a1 := lerpf(-0.80, 0.80, (i + 1) / float(arc))
			var at := func(a: float, far: float, x: float) -> Vector3: return c + (-up * cos(a) + ahead * sin(a)) * far + out * x
			var inner := func(a: float) -> float: return 0.205 / maxf(cos(a), 0.70)
			k.quad(at.call(a0, inner.call(a0), 0.047), at.call(a1, inner.call(a1), 0.047), at.call(a1, r - 0.06, 0.047), at.call(a0, r - 0.06, 0.047), out)
			var n0: Vector3 = up
			k.quad(at.call(a0, inner.call(a0), 0.047), at.call(a1, inner.call(a1), 0.047), at.call(a1, inner.call(a1), -0.030), at.call(a0, inner.call(a0), -0.030), n0)
		# Kurbelauge und Zapfen
		k.box(c + up * CRANK * 0.5 + out * 0.036, Vector3(0.05, 0.27, 0.12), Basis(out, up, out.cross(up)), 0.02)
		_turn(k, c + up * CRANK, out, [Vector2(0.075, 0.0), Vector2(0.075, 0.056), Vector2(0.066, 0.066), Vector2(0, 0.066)], 20)
		_use(k, STEEL, 0.9)
		_turn(k, c + up * CRANK, out, [Vector2(0.032, 0.06), Vector2(0.032, 0.235), Vector2(0.026, 0.245), Vector2(0, 0.246)], 16)
	return k


## Stange mit I-Profil zwischen zwei Punkten auf z
static func _beam(k: MeshKit, a: float, b: float, high: float, wide: float) -> void:
	k.box(Vector3(0, 0, (a + b) * 0.5), Vector3(wide * 0.45, high * 0.55, absf(b - a)), Basis(), 0.002)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, s * high * 0.38, (a + b) * 0.5), Vector3(wide, high * 0.24, absf(b - a)), Basis(), 0.004)


## Lagerkopf mit Bronzebuchse, Keil, Muttern und Öler
static func _bearing(k: MeshKit, z: float, r: float, wide: float) -> void:
	var out := Vector3.RIGHT
	_use(k, STEEL, 0.55)
	_turn(k, Vector3(-wide * 0.5, 0, z), out, [Vector2(r * 0.55, 0), Vector2(r - 0.004, 0), Vector2(r, 0.004), Vector2(r, wide - 0.004), Vector2(r - 0.004, wide), Vector2(r * 0.62, wide)], 24)
	_use(k, BRASS, 0.8)
	for s: float in [-1.0, 1.0]:
		_turn(k, Vector3(s * wide * 0.5, 0, z), out * s, [Vector2(r * 0.64, -0.002), Vector2(r * 0.64, 0.005), Vector2(r * 0.42, 0.005), Vector2(r * 0.42, -0.02)], 20)
	k.lathe(Vector3(0, r, z), [Vector2(0.018, -0.006), Vector2(0.018, 0.022), Vector2(0.024, 0.026), Vector2(0.024, 0.040), Vector2(0.010, 0.048), Vector2(0, 0.050)], 12)


## Kuppelstange über alle drei Zapfen, Nullpunkt am mittleren
static func _coupling() -> MeshKit:
	var k := _kit(0.0)
	var a := AXLES[0] - AXLES[1]
	var b := AXLES[2] - AXLES[1]
	_use(k, STEEL, 0.5)
	_beam(k, a, 0.0, 0.074, 0.034)
	_beam(k, 0.0, b, 0.074, 0.034)
	for z: float in [a, 0.0, b]:
		_bearing(k, z, 0.066, 0.052)
	return k


## Treibstange, Nullpunkt am Zapfen, nach vorn zum Kreuzkopf. Sie läuft außen vor der Kuppelstange.
static func _main() -> MeshKit:
	var k := _kit(0.0)
	_use(k, STEEL, 0.5)
	_beam(k, -LONG, 0.0, 0.082, 0.036)
	_bearing(k, 0.0, 0.074, 0.056)
	_bearing(k, -LONG, 0.052, 0.050)
	return k


## Kreuzkopf mit Kolbenstange
static func _cross() -> MeshKit:
	var k := _kit(0.0)
	_use(k, CAST, 0.8)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, s * 0.072, 0), Vector3(0.085, 0.030, 0.23), Basis(), 0.006)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.040, 0, 0), Vector3(0.014, 0.125, 0.12), Basis(), 0.006)
	_use(k, STEEL, 0.6)
	_bar(k, Vector3(-0.056, 0, 0), Vector3(0.060, 0, 0), 0.022, 14)
	_turn(k, Vector3(0, 0, -0.05), Vector3(0, 0, -1), [Vector2(0.038, 0), Vector2(0.038, 0.05), Vector2(0.021, 0.06), Vector2(0.021, 0.62), Vector2(0, 0.62)], 16)
	return k


static func _engine() -> MeshKit:
	var k := _kit(1.0)
	_chassis(k)
	_cylinders(k)
	_boiler(k)
	_fittings(k)
	_tanks(k)
	_cab(k)
	_footplate(k)
	return k


static func _chassis(k: MeshKit) -> void:
	# Umlaufblech, Seitenblende, innere Rahmenplatten
	_use(k, BLACK)
	k.box(Vector3(0, 0.795, 0), Vector3(2.12, 0.022, 5.34), Basis(), 0.005)
	k.box(Vector3(0, 0.70, 0), Vector3(2.02, 0.17, 5.30), Basis(), 0.004)
	for s: float in [-1.0, 1.0]:
		_sheet(k, "frame", Vector3(s * 1.0135, 0.695, 0), Vector3(0, 0, -s * 2.65), Vector3(0, 0.09, 0))
		_use(k, BLACK, 0.4)
		k.box(Vector3(s * 0.56, 0.48, 0), Vector3(0.035, 0.42, 5.0), Basis(), 0.004)
		for z in AXLES:                  # Achslager, Blattfeder mit Gehänge, Bremsklotz und Sandrohr
			_use(k, CAST, 0.8)
			k.box(Vector3(s * 0.605, BIG, z), Vector3(0.09, 0.20, 0.22), Basis(), 0.012)
			_use(k, CAST, 0.4)
			for e in 6:
				k.box(Vector3(s * 0.63, 0.700 - e * 0.016, z), Vector3(0.062, 0.013, 0.78 - e * 0.115), Basis(), 0.003)
			k.box(Vector3(s * 0.63, 0.655, z), Vector3(0.078, 0.115, 0.055), Basis(), 0.006)
			for e: float in [-0.37, 0.37]:
				_bar(k, Vector3(s * 0.63, 0.52, z + e), Vector3(s * 0.63, 0.72, z + e), 0.012, 8)
			_use(k, CAST)
			var brake := z + 0.475
			k.box(Vector3(s * 0.755, 0.42, brake), Vector3(0.075, 0.25, 0.045), Basis(Vector3.RIGHT, 0.05), 0.012)
			k.box(Vector3(s * 0.755, 0.52, brake + 0.030), Vector3(0.030, 0.40, 0.024), Basis(Vector3.RIGHT, 0.05), 0.004)
			_bar(k, Vector3(s * 0.86, 0.42, brake + 0.03), Vector3(s * 0.45, 0.42, brake + 0.03), 0.016, 8)
		for q: Array in [[-1.62, -1.44], [0.62, 0.50]]:
			_use(k, COPPER)
			_pipe(k, [Vector3(s * 0.70, 0.80, q[0]), Vector3(s * 0.755, 0.45, q[0]), Vector3(s * 0.755, 0.10, q[1])], 0.014, 8, 0.10)
	_use(k, CAST)
	for z: float in [-1.55, -0.40, 0.75, 1.75]:
		k.box(Vector3(0, 0.46, z), Vector3(1.10, 0.10, 0.05), Basis(), 0.008)
	k.box(Vector3(0, 0.34, 0.65), Vector3(0.72, 0.26, 0.85), Basis(), 0.03)        # Aschkasten
	_bar(k, Vector3(0, 0.42, -0.60), Vector3(0, 0.42, 1.75), 0.018, 8)
	# Pufferbohlen
	_use(k, RED)
	for e: float in [-1.0, 1.0]:
		k.box(Vector3(0, 0.66, e * 2.68), Vector3(2.12, 0.32, 0.055), Basis(), 0.006)
		_sheet(k, "beam", Vector3(0, 0.66, e * 2.7085), Vector3(e * 1.05, 0, 0), Vector3(0, 0.152, 0))
		_coupler(k, e * 2.709, e)
	_lamp(k, Vector3(0.72, 0.965, -2.60), -1.0)
	_lamp(k, Vector3(-0.72, 0.965, -2.60), -1.0)
	_lamp(k, Vector3(0.78, 0.965, 2.66), 1.0, 0.075)
	_use(k, CAST)                        # Schienenräumer
	for s: float in [-1.0, 1.0]:
		_pipe(k, [Vector3(s * 0.86, 0.56, -2.62), Vector3(s * 0.80, 0.30, -2.62), Vector3(s * 0.755, 0.05, -2.56)], 0.022, 8, 0.1)
		_bar(k, Vector3(s * 0.79, 0.26, -2.61), Vector3(s * 0.62, 0.52, -2.30), 0.014, 8)
	# Werkzeugkasten und Schraubstock auf dem Umlauf
	_use(k, GREEN)
	k.box(Vector3(-0.80, 0.885, -1.62), Vector3(0.36, 0.16, 0.52), Basis(), 0.012)
	k.box(Vector3(-0.80, 0.972, -1.62), Vector3(0.39, 0.022, 0.55), Basis(), 0.008)
	_use(k, BRASS)
	k.box(Vector3(-0.992, 0.915, -1.62), Vector3(0.012, 0.06, 0.045), Basis(), 0.003)


static func _cylinders(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * PINS, HEAD_Y, -1.95)
		var ahead := Vector3(0, 0, -1)
		_use(k, GREEN)
		_turn(k, c, ahead, [Vector2(0.205, -0.275), Vector2(0.205, 0.275)], 36)
		_use(k, BRASS)
		for z: float in [-0.255, 0.0, 0.255]:
			_turn(k, c, ahead, [Vector2(0.204, z - 0.016), Vector2(0.211, z - 0.012), Vector2(0.211, z + 0.012), Vector2(0.204, z + 0.016)], 36)
		for e: float in [-1.0, 1.0]:     # Deckel mit Muttern
			_use(k, CAST)
			_turn(k, c, ahead * e, [Vector2(0.20, 0.270), Vector2(0.222, 0.272), Vector2(0.222, 0.300), Vector2(0.165, 0.302)], 32)
			_use(k, STEEL, 0.3)
			_turn(k, c, ahead * e, [Vector2(0.168, 0.300), Vector2(0.165, 0.318), Vector2(0.090, 0.330), Vector2(0.080, 0.350), Vector2(0.030, 0.356), Vector2(0, 0.356)], 28)
			for i in 10:
				var a := TAU * (i + 0.5) / 10.0
				_nut(k, c + Vector3(cos(a) * 0.192, sin(a) * 0.192, 0) + ahead * e * 0.300, ahead * e, 0.013)
		_use(k, BLACK)                   # Schieberkasten mit Dampfrohr zur Rauchkammer
		k.box(c + Vector3(-s * 0.02, 0.235, 0), Vector3(0.30, 0.17, 0.46), Basis(), 0.012)
		_use(k, CAST)
		for z: float in [-0.19, -0.06, 0.06, 0.19]:
			_nut(k, c + Vector3(s * 0.130, 0.20, z), Vector3(s, 0, 0), 0.013)
			_nut(k, c + Vector3(s * 0.130, 0.275, z), Vector3(s, 0, 0), 0.013)
		_use(k, BLACK)
		_pipe(k, [Vector3(s * 0.80, 0.78, -2.05), Vector3(s * 0.74, 1.02, -2.10), Vector3(s * 0.46, 1.32, -2.18)], 0.068, 16, 0.2)
		_use(k, BRASS)                   # Entwässerungshähne
		for z: float in [-0.22, 0.22]:
			_bar(k, c + Vector3(0, -0.20, z), c + Vector3(0, -0.27, z), 0.016, 8)
			_bar(k, c + Vector3(-0.04, -0.245, z), c + Vector3(0.04, -0.245, z), 0.009, 6)
		_use(k, COPPER)
		_pipe(k, [c + Vector3(0, -0.26, -0.22), c + Vector3(0, -0.30, -0.36), c + Vector3(0, -0.31, -0.62)], 0.011, 6)
		# Gleitbahnen und ihr Träger
		_use(k, STEEL, 0.75)
		for y: float in [-0.103, 0.103]:
			k.box(Vector3(c.x, HEAD_Y + y, -1.12), Vector3(0.080, 0.032, 1.06), Basis(), 0.004)
		_use(k, BLACK, 0.4)
		k.box(Vector3(s * 0.80, 0.55, -0.585), Vector3(0.30, 0.34, 0.035), Basis(), 0.006)
		# Schieberstange
		_use(k, STEEL, 0.6)
		_bar(k, c + Vector3(0, 0.235, 0.20), Vector3(c.x, HEAD_Y + 0.235, -0.62), 0.014, 10)


## Mantel des Kessels oder der Rauchkammer mit dem Blatt. u läuft von vorn nach hinten, v einmal herum, oben beginnend.
static func _wrap(k: MeshKit, what: String, r: float, from: float, to: float, sides := 48) -> void:
	_use(k, SHEET)
	var t: Rect2 = RECTS[what]
	var uv := func(x: float, y: float) -> Vector2: return (t.position + t.size * Vector2(x, y)) / Vector2(4096, 2048)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var d := Vector3(sin(a), cos(a), 0)
		var e := Vector3(sin(b), cos(b), 0)
		var c := Vector3(0, 1.42, 0)
		k.quads(c + d * r + Vector3(0, 0, from), c + d * r + Vector3(0, 0, to), c + e * r + Vector3(0, 0, to), c + e * r + Vector3(0, 0, from), d, d, e, e, uv.call(0, i / float(sides)), uv.call(1, i / float(sides)), uv.call(1, (i + 1) / float(sides)), uv.call(0, (i + 1) / float(sides)))


static func _boiler(k: MeshKit) -> void:
	_wrap(k, "boiler", 0.52, -1.95, 1.02)
	_wrap(k, "smokebox", 0.55, -2.53, -1.93)
	_use(k, BRASS)                       # erhabene Kesselbänder über denen im Blatt
	for u: float in [0.10, 0.82, 1.62, 2.42, 3.02]:
		_turn(k, Vector3(0, 1.42, -1.95 + u / 3.10 * 2.97), Vector3.BACK, [Vector2(0.518, -0.026), Vector2(0.527, -0.022), Vector2(0.527, 0.022), Vector2(0.518, 0.026)], 48)
	_use(k, CAST)
	_turn(k, Vector3(0, 1.42, -1.93), Vector3.BACK, [Vector2(0.55, 0), Vector2(0.555, 0.004), Vector2(0.52, 0.016)], 48)
	_turn(k, Vector3(0, 1.42, -2.53), Vector3.FORWARD, [Vector2(0.545, -0.03), Vector2(0.562, -0.026), Vector2(0.562, 0.0), Vector2(0.548, 0.010)], 48)
	k.box(Vector3(0, 0.95, -2.20), Vector3(0.78, 0.30, 0.56), Basis(), 0.02)       # Rauchkammerträger
	k.box(Vector3(0, 0.95, 0.35), Vector3(0.70, 0.30, 1.25), Basis(), 0.02)        # Stehkessel zwischen den Rahmen
	# Tür: gewölbt, mit dem runden Bild
	_use(k, SHEET)
	var t: Rect2 = RECTS.door
	var rings: Array[Vector2] = [Vector2(0.0, 0.050), Vector2(0.20, 0.044), Vector2(0.34, 0.028), Vector2(0.425, 0.010), Vector2(0.44, 0.002), Vector2(0.548, 0.0)]
	for i in rings.size() - 1:
		for s in 40:
			var q := []
			for e: Array in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
				var a: float = TAU * e[1] / 40.0
				var g: Vector2 = rings[e[0]]
				var p := Vector2(cos(a), sin(a)) * g.x
				var lean := 0.22 * g.x / 0.425 if g.x < 0.43 else 0.0
				q.append([Vector3(p.x, 1.42 + p.y, -2.538 - g.y), Vector3(cos(a) * lean, sin(a) * lean, -1).normalized(), (t.position + t.size * Vector2(0.5 - p.x / 1.1, 0.5 - p.y / 1.1)) / Vector2(4096, 2048)])
			k.quads(q[0][0], q[1][0], q[2][0], q[3][0], q[0][1], q[1][1], q[2][1], q[3][1], q[0][2], q[1][2], q[2][2], q[3][2])
	_use(k, STEEL, 0.2)                  # Verschluss: Handrad und Knebel
	_hand_wheel(k, Vector3(0, 1.42, -2.635), Vector3.FORWARD, 0.085)
	_bar(k, Vector3(0, 1.42, -2.58), Vector3(0, 1.42, -2.69), 0.020, 12)
	_bar(k, Vector3(0, 1.42, -2.68), Vector3(0.09, 1.24, -2.69), 0.012, 8)
	_use(k, CAST)
	for y: float in [1.23, 1.61]:        # Scharniere rechts außen, vor dem Betrachter links
		k.box(Vector3(0.45, y, -2.565), Vector3(0.10, 0.055, 0.035), Basis(), 0.006)
		_bar(k, Vector3(0.475, y - 0.045, -2.575), Vector3(0.475, y + 0.045, -2.575), 0.016, 10)
	for i in 8:                          # Vorreiber am Rand
		var a := TAU * (i + 0.5) / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		k.box(Vector3(0, 1.42, -2.560) + d * 0.445, Vector3(0.028, 0.080, 0.022), Basis(d.cross(Vector3.BACK), d, Vector3.BACK), 0.005)
		_nut(k, Vector3(0, 1.42, -2.571) + d * 0.460, Vector3.FORWARD, 0.013)


static func _fittings(k: MeshKit) -> void:
	# Schornstein mit Sattel, Bändern und Kupferkranz
	_use(k, CAST)
	k.lathe(Vector3(0, 1.93, -2.20), [Vector2(0.285, -0.06), Vector2(0.250, 0.015), Vector2(0.190, 0.060), Vector2(0.160, 0.120), Vector2(0.148, 0.200), Vector2(0.140, 0.560), Vector2(0.150, 0.640)], 36)
	k.lathe(Vector3(0, 1.93, -2.20), [Vector2(0.160, 0.225), Vector2(0.164, 0.235), Vector2(0.164, 0.262), Vector2(0.146, 0.270)], 36)
	k.lathe(Vector3(0, 1.93, -2.20), [Vector2(0.155, 0.775), Vector2(0.125, 0.70), Vector2(0.115, 0.25), Vector2(0, 0.24)], 24)
	_use(k, COPPER)
	k.lathe(Vector3(0, 1.93, -2.20), [Vector2(0.150, 0.625), Vector2(0.165, 0.640), Vector2(0.190, 0.690), Vector2(0.222, 0.730), Vector2(0.232, 0.755), Vector2(0.226, 0.785), Vector2(0.200, 0.800), Vector2(0.165, 0.796), Vector2(0.150, 0.770)], 40)
	# Dampfdom aus Messing auf gewölbtem Fuß
	_use(k, BRASS)
	k.lathe(Vector3(0, 1.91, -0.55), [Vector2(0.300, -0.075), Vector2(0.285, -0.020), Vector2(0.240, 0.025), Vector2(0.212, 0.070), Vector2(0.206, 0.110), Vector2(0.206, 0.265), Vector2(0.196, 0.325), Vector2(0.165, 0.378), Vector2(0.110, 0.412), Vector2(0.040, 0.425), Vector2(0.030, 0.440), Vector2(0, 0.445)], 40)
	k.lathe(Vector3(0, 1.91, -0.55), [Vector2(0.205, 0.255), Vector2(0.214, 0.262), Vector2(0.214, 0.278), Vector2(0.202, 0.290)], 40)
	# Sandkasten, grün, mit Deckel und Rohren
	_use(k, GREEN)
	k.lathe(Vector3(0, 1.91, -1.42), [Vector2(0.265, -0.065), Vector2(0.245, 0.0), Vector2(0.205, 0.040), Vector2(0.190, 0.075), Vector2(0.190, 0.220), Vector2(0.170, 0.270), Vector2(0.110, 0.300)], 36)
	_use(k, BRASS)
	for y: float in [0.075, 0.215]:
		k.lathe(Vector3(0, 1.91, -1.42), [Vector2(0.189, y - 0.010), Vector2(0.197, y - 0.006), Vector2(0.197, y + 0.006), Vector2(0.189, y + 0.010)], 36)
	k.lathe(Vector3(0, 1.91, -1.42), [Vector2(0.118, 0.292), Vector2(0.118, 0.312), Vector2(0.060, 0.330), Vector2(0.018, 0.336), Vector2(0.018, 0.352), Vector2(0.026, 0.366), Vector2(0.018, 0.382), Vector2(0, 0.386)], 28)
	_use(k, COPPER)
	for s: float in [-1.0, 1.0]:
		_pipe(k, [Vector3(s * 0.17, 1.96, -1.42), Vector3(s * 0.40, 1.86, -1.50), Vector3(s * 0.57, 1.42, -1.58), Vector3(s * 0.68, 0.98, -1.62), Vector3(s * 0.70, 0.80, -1.62)], 0.016, 8, 0.16)
	# Zwei Sicherheitsventile mit Federwaage, dahinter die Pfeife
	_use(k, BRASS)
	k.box(Vector3(0, 1.955, 0.32), Vector3(0.30, 0.05, 0.16), Basis(), 0.012)
	for s: float in [-1.0, 1.0]:
		k.lathe(Vector3(s * 0.085, 1.975, 0.32), [Vector2(0.052, 0), Vector2(0.052, 0.014), Vector2(0.034, 0.022), Vector2(0.031, 0.130), Vector2(0.046, 0.140), Vector2(0.050, 0.165), Vector2(0.040, 0.190), Vector2(0.018, 0.196), Vector2(0.012, 0.235), Vector2(0, 0.238)], 20)
	_use(k, STEEL)
	_bar(k, Vector3(-0.15, 2.19, 0.32), Vector3(0.15, 2.19, 0.32), 0.010, 8)
	_pipe(k, [Vector3(0, 2.19, 0.32), Vector3(0, 2.17, 0.60), Vector3(0, 2.12, 0.98)], 0.009, 6)
	_use(k, BRASS)
	k.lathe(Vector3(0.26, 1.87, 0.72), [Vector2(0.036, -0.02), Vector2(0.036, 0.015), Vector2(0.016, 0.026), Vector2(0.016, 0.105), Vector2(0.046, 0.122), Vector2(0.050, 0.140), Vector2(0.012, 0.142), Vector2(0.012, 0.155), Vector2(0.042, 0.158), Vector2(0.044, 0.270), Vector2(0.034, 0.292), Vector2(0.012, 0.300), Vector2(0.012, 0.318), Vector2(0, 0.320)], 20)
	# Handstangen, Dampf- und Speiseleitungen, Rückschlagventile, Waschluken
	for s: float in [-1.0, 1.0]:
		_rail(k, Vector3(s * 0.585, 1.71, -2.46), Vector3(s * 0.585, 1.71, 0.96), Vector3(s * 0.86, 0.50, 0), 5)
		_use(k, COPPER)
		_pipe(k, [Vector3(s * 0.38, 1.86, 0.98), Vector3(s * 0.38, 1.86, 0.10), Vector3(s * 0.52, 1.64, -0.20), Vector3(s * 0.565, 1.52, -1.02)], 0.019, 10, 0.12)
		_use(k, BRASS)
		_turn(k, Vector3(s * 0.505, 1.49, -1.10), Vector3(s, 0.10, 0), [Vector2(0.058, 0), Vector2(0.058, 0.016), Vector2(0.036, 0.022), Vector2(0.036, 0.075), Vector2(0.046, 0.082), Vector2(0.046, 0.104), Vector2(0.020, 0.112), Vector2(0, 0.114)], 16)
		k.lathe(Vector3(s * 0.565, 1.50, -1.10), [Vector2(0.026, 0), Vector2(0.026, 0.070), Vector2(0.034, 0.075), Vector2(0.034, 0.092), Vector2(0, 0.100)], 14)
		for z: float in [-1.75, -0.02]:
			_turn(k, Vector3(s * 0.44, 1.70, z), Vector3(s * 0.86, 0.52, 0), [Vector2(0.034, -0.02), Vector2(0.034, 0.012), Vector2(0.018, 0.016), Vector2(0.016, 0.034), Vector2(0, 0.034)], 6)
	_use(k, STEEL)                       # Reglerzug auf dem Kessel
	_bar(k, Vector3(-0.12, 1.965, -0.42), Vector3(-0.12, 1.965, 0.98), 0.011, 8)
	_lamp(k, Vector3(0, 2.03, -2.62), -1.0, 0.085)
	_use(k, BLACK)
	k.box(Vector3(0, 1.925, -2.56), Vector3(0.10, 0.03, 0.20), Basis(), 0.006)


static func _tanks(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		_use(k, GREEN)
		k.box(Vector3(s * 0.845, 1.11, -0.10), Vector3(0.555, 0.62, 2.12), Basis(), 0.022)
		_sheet(k, "tank", Vector3(s * 1.1240, 1.11, -0.10), Vector3(0, 0, -s * 1.036), Vector3(0, 0.292, 0))
		_use(k, BLACK)
		k.box(Vector3(s * 0.845, 1.428, -0.10), Vector3(0.575, 0.018, 2.14), Basis(), 0.005)
		_use(k, BRASS)                   # Halbrundleiste an der Oberkante
		k.tube(PackedVector3Array([Vector3(s * 1.128, 1.430, -1.17), Vector3(s * 1.128, 1.430, 0.97)]), 0.011, 8)
		_use(k, CAST)                    # Einfülldeckel mit Scharnier und Griff
		k.lathe(Vector3(s * 0.86, 1.436, -0.62), [Vector2(0.135, 0), Vector2(0.135, 0.050), Vector2(0.150, 0.054), Vector2(0.150, 0.072), Vector2(0.110, 0.090), Vector2(0, 0.096)], 28)
		k.box(Vector3(s * 0.86, 1.500, -0.455), Vector3(0.09, 0.035, 0.07), Basis(), 0.006)
		_use(k, STEEL)
		_pipe(k, [Vector3(s * 0.86 - 0.05, 1.525, -0.68), Vector3(s * 0.86 - 0.05, 1.565, -0.68), Vector3(s * 0.86 + 0.05, 1.565, -0.68), Vector3(s * 0.86 + 0.05, 1.525, -0.68)], 0.009, 6, 0.02)
		_use(k, CAST)
		for z: float in [-0.15, 0.55]:   # Hebeösen
			_pipe(k, [Vector3(s * 0.86, 1.43, z - 0.035), Vector3(s * 0.86, 1.50, z - 0.030), Vector3(s * 0.86, 1.50, z + 0.030), Vector3(s * 0.86, 1.43, z + 0.035)], 0.011, 6, 0.03)
		_use(k, STEEL)                   # Tritt an der Stirnseite
		_pipe(k, [Vector3(s * 0.98, 1.36, -1.16), Vector3(s * 0.98, 1.36, -1.23), Vector3(s * 0.74, 1.36, -1.23), Vector3(s * 0.74, 1.36, -1.16)], 0.011, 8, 0.03)
		_use(k, COPPER)                  # Speiseleitung mit Injektor unter dem Umlauf
		_pipe(k, [Vector3(s * 0.99, 0.84, 0.86), Vector3(s * 1.045, 0.60, 0.90), Vector3(s * 1.045, 0.58, 1.10), Vector3(s * 0.95, 0.56, 1.45)], 0.022, 10)
		_use(k, BRASS)
		_turn(k, Vector3(s * 1.045, 0.585, 0.93), Vector3(0, 0, 1), [Vector2(0.024, 0), Vector2(0.040, 0.012), Vector2(0.040, 0.040), Vector2(0.026, 0.055), Vector2(0.026, 0.115), Vector2(0.040, 0.125), Vector2(0.040, 0.150), Vector2(0.022, 0.160)], 14)


## Rechteckiger Rahmen um ein Fenster, out zeigt aus der Fläche
static func _frame(k: MeshKit, at: Vector3, right: Vector3, up: Vector3, out: Vector3, wide: float, deep: float) -> void:
	var b := Basis(right.normalized(), up.normalized(), out.normalized())
	for s: float in [-1.0, 1.0]:
		k.box(at + up * s, Vector3(right.length() * 2.0 + wide, wide, deep), b, 0.005)
		k.box(at + right * s, Vector3(wide, up.length() * 2.0 - wide, deep), b, 0.005)


static func _cab(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		_use(k, GREEN)
		k.box(Vector3(s * 1.13, 1.355, 1.76), Vector3(0.045, 1.10, 1.60), Basis(), 0.008)
		_sheet(k, "cab", Vector3(s * 1.1535, 1.355, 1.76), Vector3(0, 0, 0.792), Vector3(0, 0.542, 0)) if s < 0.0 else _sheet(k, "cab", Vector3(s * 1.1535, 1.355, 1.76), Vector3(0, 0, -0.792), Vector3(0, 0.542, 0), Rect2(1, 0, -1, 1))
		k.box(Vector3(s * 1.13, 2.485, 1.76), Vector3(0.045, 0.19, 1.60), Basis(), 0.008)
		for q: Array in [[1.02, 0.12], [1.79, 0.09], [2.50, 0.12]]:
			k.box(Vector3(s * 1.13, 2.15, q[0]), Vector3(0.045, 0.52, q[1]), Basis(), 0.008)
		_use(k, CREAM)
		k.box(Vector3(s * 1.104, 1.42, 1.76), Vector3(0.010, 0.96, 1.52), Basis(), 0.002)
		_use(k, BRASS)
		_frame(k, Vector3(s * 1.155, 2.145, 1.4125), Vector3(0, 0, 0.345), Vector3(0, 0.240, 0), out, 0.030, 0.018)
		_frame(k, Vector3(s * 1.155, 2.145, 2.1375), Vector3(0, 0, 0.315), Vector3(0, 0.240, 0), out, 0.030, 0.018)
		# Schilder: Name auf dem vorderen Feld, Fabrikschild darunter
		k.box(Vector3(s * 1.157, 1.50, 1.40), Vector3(0.014, 0.180, 0.630), Basis(), 0.004)
		_sheet(k, "plate", Vector3(s * 1.1648, 1.50, 1.40), Vector3(0, 0, -s * 0.310), Vector3(0, 0.085, 0))
		k.box(Vector3(s * 1.157, 1.13, 1.40), Vector3(0.012, 0.175, 0.265), Basis(), 0.004)
		_sheet(k, "works", Vector3(s * 1.1638, 1.13, 1.40), Vector3(0, 0, -s * 0.130), Vector3(0, 0.085, 0))
		# Tür: Griff, Scharniere. Griffstangen daneben, darunter Trittstufen
		_turn(k, Vector3(s * 1.155, 1.42, 1.905), out, [Vector2(0.026, 0), Vector2(0.026, 0.008), Vector2(0.010, 0.014), Vector2(0.010, 0.040)], 14)
		_bar(k, Vector3(s * 1.195, 1.42, 1.895), Vector3(s * 1.195, 1.42, 2.005), 0.011, 8)
		_use(k, CAST)
		for y: float in [1.03, 1.70]:
			_bar(k, Vector3(s * 1.166, y - 0.045, 1.845), Vector3(s * 1.166, y + 0.045, 1.845), 0.014, 8)
			k.box(Vector3(s * 1.158, y, 1.905), Vector3(0.012, 0.040, 0.13), Basis(), 0.004)
		_use(k, STEEL)
		for z: float in [1.755, 2.535]:
			_pipe(k, [Vector3(s * 1.15, 1.00, z), Vector3(s * 1.205, 1.00, z), Vector3(s * 1.205, 1.86, z), Vector3(s * 1.15, 1.86, z)], 0.014, 10, 0.03)
		_use(k, BLACK)
		for y: float in [0.27, 0.52]:
			k.box(Vector3(s * 1.03, y, 2.17), Vector3(0.24, 0.020, 0.42), Basis(), 0.005)
			k.box(Vector3(s * 0.915, y + 0.05, 2.17), Vector3(0.012, 0.10, 0.42), Basis(), 0.003)
			for i in 7:                  # Riffelung gegen Rutschen
				k.box(Vector3(s * 1.03, y + 0.012, 2.00 + i * 0.056), Vector3(0.20, 0.008, 0.014), Basis(), 0.002)
		for z: float in [1.97, 2.37]:
			k.box(Vector3(s * 0.925, 0.52, z), Vector3(0.030, 0.54, 0.022), Basis(), 0.004)
		# Vorderwand mit rundem Fenster
		_use(k, GREEN)
		k.box(Vector3(s * 0.835, 1.32, 0.985), Vector3(0.60, 1.06, 0.045), Basis(), 0.006)
		var eye := Vector3(s * 0.78, 2.11, 0.985)
		for i in 20:                     # Blech um das Fenster: außen eckig, innen rund
			var a0 := TAU * i / 20.0
			var a1 := TAU * (i + 1) / 20.0
			var at := func(a: float, z: float, r: float) -> Vector3:
				var d := Vector2(cos(a), sin(a))
				if r > 0.0:
					return eye + Vector3(d.x * r, d.y * r, z)
				var f := minf(0.36 / maxf(absf(d.x), 0.001), 0.47 / maxf(absf(d.y), 0.001))
				return Vector3(clampf(eye.x + d.x * f, -1.15, 1.15), minf(eye.y + d.y * f, 2.56), eye.z + z)
			for z: float in [-0.022, 0.022]:
				k.quad(at.call(a0, z, 0.0), at.call(a1, z, 0.0), at.call(a1, z, 0.185), at.call(a0, z, 0.185), Vector3(0, 0, signf(z)))
		_use(k, BRASS)
		_turn(k, eye, Vector3.FORWARD, [Vector2(0.182, -0.026), Vector2(0.182, 0.034), Vector2(0.214, 0.034), Vector2(0.218, 0.022)], 32)
		_turn(k, eye, Vector3.BACK, [Vector2(0.182, -0.026), Vector2(0.182, 0.034), Vector2(0.214, 0.034), Vector2(0.218, 0.022)], 32)
		_use(k, GREEN)                   # Eckpfosten hinten, Fenster zum Tender offen
		k.box(Vector3(s * 1.05, 2.18, 2.53), Vector3(0.16, 0.80, 0.045), Basis(), 0.008)
	k.box(Vector3(0, 2.34, 0.985), Vector3(0.84, 0.42, 0.045), Basis(), 0.006)
	# Rückwand
	k.box(Vector3(0, 1.31, 2.535), Vector3(2.28, 1.00, 0.045), Basis(), 0.008)
	_sheet(k, "rear", Vector3(0, 1.31, 2.5585), Vector3(1.128, 0, 0), Vector3(0, 0.492, 0))
	_use(k, BRASS)
	k.tube(PackedVector3Array([Vector3(-1.14, 1.815, 2.535), Vector3(1.14, 1.815, 2.535)]), 0.024, 8)
	_use(k, STEEL)                       # Griffe und Sprossen an der Rückwand
	for s: float in [-1.0, 1.0]:
		_pipe(k, [Vector3(s * 1.02, 0.92, 2.55), Vector3(s * 1.02, 0.92, 2.615), Vector3(s * 1.02, 1.70, 2.615), Vector3(s * 1.02, 1.70, 2.55)], 0.013, 8, 0.03)
	for i in 3:
		_pipe(k, [Vector3(-0.90, 1.02 + i * 0.26, 2.55), Vector3(-0.90, 1.02 + i * 0.26, 2.62), Vector3(-0.66, 1.02 + i * 0.26, 2.62), Vector3(-0.66, 1.02 + i * 0.26, 2.55)], 0.012, 8, 0.03)
	for i in 5:                          # Gitter vor der Kohle
		_bar(k, Vector3(-0.96, 1.92 + i * 0.085, 2.535), Vector3(0.96, 1.92 + i * 0.085, 2.535), 0.010, 8)
	# Dach: gewölbt, außen mit Blatt, innen creme, Regenrinne, Lüfter
	var r := 2.75
	var c := Vector3(0, 2.735 - r, 1.76)
	var half := 0.4625
	_use(k, SHEET)
	var t: Rect2 = RECTS.roof
	for i in 14:
		var a0 := lerpf(-half, half, i / 14.0)
		var a1 := lerpf(-half, half, (i + 1) / 14.0)
		var d := Vector3(sin(a0), cos(a0), 0)
		var e := Vector3(sin(a1), cos(a1), 0)
		var uv := func(x: float, y: float) -> Vector2: return (t.position + t.size * Vector2(x, y)) / Vector2(4096, 2048)
		_use(k, SHEET)
		k.quads(c + d * r + Vector3(0, 0, -0.98), c + e * r + Vector3(0, 0, -0.98), c + e * r + Vector3(0, 0, 0.98), c + d * r + Vector3(0, 0, 0.98), d, e, e, d, uv.call(i / 14.0, 0), uv.call((i + 1) / 14.0, 0), uv.call((i + 1) / 14.0, 1), uv.call(i / 14.0, 1))
		_use(k, CREAM)
		k.quads(c + d * (r - 0.030) + Vector3(0, 0, -0.98), c + e * (r - 0.030) + Vector3(0, 0, -0.98), c + e * (r - 0.030) + Vector3(0, 0, 0.98), c + d * (r - 0.030) + Vector3(0, 0, 0.98), -d, -e, -e, -d)
		_use(k, BLACK)
		for z: float in [-0.98, 0.98]:
			k.quad(c + d * r + Vector3(0, 0, z), c + e * r + Vector3(0, 0, z), c + e * (r - 0.030) + Vector3(0, 0, z), c + d * (r - 0.030) + Vector3(0, 0, z), Vector3(0, 0, signf(z)))
			for q: float in [r - 0.05]:  # Schürze unter dem Dachrand
				k.quad(c + d * r + Vector3(0, 0, z * 0.99), c + e * r + Vector3(0, 0, z * 0.99), Vector3((c + e * r).x, minf((c + e * r).y - 0.06, 2.60), c.z + z * 0.99), Vector3((c + d * r).x, minf((c + d * r).y - 0.06, 2.60), c.z + z * 0.99), Vector3(0, 0, signf(z)))
	_use(k, BLACK)
	for s: float in [-1.0, 1.0]:
		var edge := c + Vector3(sin(half) * s, cos(half), 0) * r
		_bar(k, edge + Vector3(0, -0.012, -0.985), edge + Vector3(0, -0.012, 0.985), 0.020, 8)
		var rain := PackedVector3Array()
		for i in 7:                      # Regenleiste über der Tür
			var u := i / 6.0
			rain.append(c + Vector3(sin(0.36 - 0.05 * sin(u * PI)) * s, cos(0.36 - 0.05 * sin(u * PI)), 0) * (r + 0.006) + Vector3(0, 0, lerpf(-0.80, 0.80, u)))
		k.tube(rain, 0.011, 6)
	k.box(Vector3(0, 2.775, 1.80), Vector3(0.62, 0.055, 0.70), Basis(), 0.012)
	k.box(Vector3(0, 2.812, 1.80), Vector3(0.70, 0.018, 0.78), Basis(), 0.006)


## Führerstand: Stehkesselrückwand mit Hebeln und Druckmessern, Holzboden, Sitze und der Kohlenkasten dahinter
static func _footplate(k: MeshKit) -> void:
	_use(k, BLACK)
	k.box(Vector3(0, 1.35, 1.03), Vector3(1.02, 0.94, 0.09), Basis(), 0.03)
	_sheet(k, "backhead", Vector3(0, 1.35, 1.0765), Vector3(0.49, 0, 0), Vector3(0, 0.445, 0))
	_use(k, EMBER)
	k.box(Vector3(0, 1.165, 1.0745), Vector3(0.010, 0.21, 0.006), Basis(), 0.001)
	_sheet(k, "deck", Vector3(0, 0.852, 1.60), Vector3(1.10, 0, 0), Vector3(0, 0, -0.52), Rect2(0, 0, 0.92, 0.38))
	_use(k, BRASS)
	for q: Array in [[-0.27, 1.95, 0.090], [0.0, 1.99, 0.105], [0.27, 1.95, 0.090]]:      # Druckmesser
		var at := Vector3(q[0], q[1], 1.085)
		var g: float = q[2]
		_use(k, BRASS)
		_turn(k, at, Vector3.BACK, [Vector2(0, -0.03), Vector2(g * 0.95, -0.03), Vector2(g, 0.0), Vector2(g, 0.034), Vector2(g * 0.88, 0.040), Vector2(g * 0.85, 0.030)], 24)
		_sheet(k, "gauge", at + Vector3(0, 0, 0.031), Vector3(g * 0.62, 0, 0), Vector3(0, g * 0.62, 0), Rect2(0.13, 0.13, 0.74, 0.74))
		_use(k, COPPER)
		_pipe(k, [at + Vector3(0, -g, 0), at + Vector3(0, -g - 0.05, 0), Vector3(q[0] * 0.6, 1.76, 1.07)], 0.007, 6, 0.03)
	_use(k, STEEL)                       # Regler
	_turn(k, Vector3(0, 1.66, 1.08), Vector3.BACK, [Vector2(0.045, 0), Vector2(0.045, 0.02), Vector2(0.022, 0.03), Vector2(0.022, 0.07), Vector2(0, 0.07)], 16)
	_bar(k, Vector3(0.02, 1.65, 1.135), Vector3(-0.30, 1.78, 1.150), 0.012, 8)
	_use(k, RED)
	_bar(k, Vector3(-0.23, 1.752, 1.146), Vector3(-0.34, 1.797, 1.152), 0.019, 10)
	for q: Array in [[Vector3(-0.38, 1.60, 1.10), 0.045], [Vector3(0.38, 1.60, 1.10), 0.045], [Vector3(0.24, 1.74, 1.10), 0.034], [Vector3(-0.16, 1.80, 1.10), 0.034], [Vector3(0.42, 1.38, 1.10), 0.038]]:
		_use(k, BRASS)
		_bar(k, q[0] - Vector3(0, 0, 0.03), q[0] + Vector3(0, 0, 0.05), 0.013, 8)
		_use(k, RED)
		_hand_wheel(k, q[0] + Vector3(0, 0, 0.055), Vector3.BACK, q[1])
	for s: float in [-1.0, 1.0]:         # Wasserstandsgläser
		_use(k, BRASS)
		for y: float in [1.36, 1.55]:
			k.box(Vector3(s * 0.22, y, 1.105), Vector3(0.036, 0.030, 0.06), Basis(), 0.006)
		_use(k, LENS)
		_bar(k, Vector3(s * 0.22, 1.37, 1.118), Vector3(s * 0.22, 1.54, 1.118), 0.009, 8)
		_use(k, COPPER)
		_pipe(k, [Vector3(s * 0.44, 1.78, 1.07), Vector3(s * 0.44, 1.78, 1.13), Vector3(s * 0.47, 1.30, 1.13), Vector3(s * 0.60, 0.88, 1.10)], 0.015, 8)
	_use(k, STEEL, 0.3)                  # Steuerungshebel mit Raste
	k.box(Vector3(0.72, 1.12, 1.36), Vector3(0.020, 0.05, 0.34), Basis(), 0.004)
	_bar(k, Vector3(0.75, 0.86, 1.36), Vector3(0.75, 1.52, 1.26), 0.015, 8)
	_use(k, BRASS)
	_bar(k, Vector3(0.75, 1.50, 1.263), Vector3(0.75, 1.62, 1.245), 0.020, 10)
	for s: float in [-1.0, 1.0]:         # Sitzkästen
		_use(k, GREEN)
		k.box(Vector3(s * 0.90, 1.08, 1.82), Vector3(0.36, 0.44, 0.40), Basis(), 0.010)
		_use(k, RED)
		k.box(Vector3(s * 0.90, 1.325, 1.82), Vector3(0.38, 0.055, 0.42), Basis(), 0.020)
	# Kohlenkasten mit Schütte
	_use(k, BLACK)
	k.box(Vector3(0, 1.24, 2.10), Vector3(2.18, 0.82, 0.030), Basis(), 0.006)
	k.box(Vector3(0, 1.00, 2.085), Vector3(0.52, 0.34, 0.020), Basis(), 0.006)
	_use(k, COAL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var high := func(i: int, j: int) -> Vector3:
		var u := i / 26.0
		var v := j / 7.0
		var y := 1.58 + 0.36 * sin(PI * clampf(u, 0.02, 0.98)) * (0.55 + 0.45 * sin(v * PI)) + 0.035 * sin(i * 12.9 + j * 78.2) + 0.03 * sin(i * 3.1 - j * 5.3)
		return Vector3(lerpf(-1.09, 1.09, u), y, lerpf(2.11, 2.515, v))
	for i in 26:
		for j in 7:
			var a: Vector3 = high.call(i, j)
			var b: Vector3 = high.call(i + 1, j)
			var c: Vector3 = high.call(i + 1, j + 1)
			var d: Vector3 = high.call(i, j + 1)
			var n := (d - a).cross(b - a).normalized()
			k.tri(a, b, c, n, n, n)
			n = (d - a).cross(c - a).normalized()
			k.tri(a, c, d, n, n, n)
	for i in 34:                         # einzelne Brocken obenauf
		var at: Vector3 = high.call(rng.randi_range(2, 24), rng.randi_range(1, 6))
		var s := rng.randf_range(0.05, 0.10)
		k.box(at + Vector3(0, 0.01, 0), Vector3(s, s * 0.7, s * 0.85), Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU), s * 0.22)
	_use(k, STEEL)                       # Schaufel im Haufen
	k.box(Vector3(0.40, 1.985, 2.28), Vector3(0.24, 0.012, 0.22), Basis(Vector3.RIGHT, 0.45), 0.004)
	_bar(k, Vector3(0.40, 2.03, 2.19), Vector3(0.44, 2.30, 1.78), 0.014, 8)


static func _wagon() -> MeshKit:
	var k := _kit(1.0)
	# Ladefläche: drei Stücke des Blatts, darunter die Bohlen als Stirnholz
	_use(k, BLACK)
	k.box(Vector3(0, FLOOR - 0.032, 0), Vector3(2.38, 0.060, 5.94), Basis(), 0.006)
	for q: Array in [[-2.95, -0.19, 0.0, 1.0], [-0.19, 2.57, 0.0, 1.0], [2.57, 2.95, 0.25, 0.1377]]:
		_sheet(k, "deck", Vector3(0, FLOOR, (q[0] + q[1]) * 0.5), Vector3(1.19, 0, 0), Vector3(0, 0, (q[0] - q[1]) * 0.5), Rect2(0, q[2], 1, q[3]))
	for s: float in [-1.0, 1.0]:         # Kante der Bohlen zum Bahnsteig
		_sheet(k, "deck", Vector3(s * 1.1925, FLOOR - 0.031, 0), Vector3(0, 0, -s * 2.97), Vector3(0, 0.030, 0), Rect2(0.1, 0.0, 0.8, 0.025))
	# Bordwände: hinten lang, an den Enden kurz, zum Bahnsteig hin offen
	_use(k, BLACK)
	k.box(Vector3(-1.170, FLOOR + 0.215, 0), Vector3(0.044, 0.41, 5.90), Basis(), 0.008)
	_sheet(k, "board", Vector3(-1.1935, FLOOR + 0.215, 0), Vector3(0, 0, 2.94), Vector3(0, 0.200, 0))
	_sheet(k, "board", Vector3(-1.1465, FLOOR + 0.215, 0), Vector3(0, 0, -2.94), Vector3(0, 0.200, 0), Rect2(0.46, 0, 0.30, 1))
	for e: float in [-1.0, 1.0]:
		k.box(Vector3(0, FLOOR + 0.215, e * 2.945), Vector3(2.32, 0.41, 0.044), Basis(), 0.008)
		_sheet(k, "end", Vector3(0, FLOOR + 0.215, e * 2.9685), Vector3(e * 1.150, 0, 0), Vector3(0, 0.200, 0))
		_sheet(k, "end", Vector3(0, FLOOR + 0.215, e * 2.9215), Vector3(-e * 1.150, 0, 0), Vector3(0, 0.200, 0), Rect2(1, 0, -1, 1))
	_use(k, CAST)                        # Beschläge: Rungen, Eckwinkel, obere Schiene
	for z: float in [-2.90, -1.90, -0.95, 0.0, 0.95, 1.90, 2.90]:
		k.box(Vector3(-1.206, FLOOR + 0.17, z), Vector3(0.024, 0.60, 0.065), Basis(), 0.005)
		for y: float in [-0.06, 0.10, 0.32]:
			_nut(k, Vector3(-1.218, FLOOR + y, z), Vector3.LEFT, 0.013)
	for e: float in [-1.0, 1.0]:
		for x: float in [-0.75, 0.0, 0.75]:
			k.box(Vector3(x, FLOOR + 0.17, e * 2.981), Vector3(0.065, 0.60, 0.024), Basis(), 0.005)
			for y: float in [0.10, 0.32]:
				_nut(k, Vector3(x, FLOOR + y, e * 2.993), Vector3(0, 0, e), 0.013)
		k.box(Vector3(0, FLOOR + 0.428, e * 2.945), Vector3(2.36, 0.012, 0.060), Basis(), 0.003)
		k.box(Vector3(1.150, FLOOR + 0.21, e * 2.945), Vector3(0.050, 0.44, 0.062), Basis(), 0.006)
	k.box(Vector3(-1.170, FLOOR + 0.428, 0), Vector3(0.060, 0.012, 5.92), Basis(), 0.003)
	_use(k, STEEL)                       # Zurrringe auf der Ladefläche
	for z: float in [-2.2, -0.75, 0.75, 2.2]:
		for x: float in [-0.95, 0.95]:
			var ring := PackedVector3Array()
			for i in 14:
				ring.append(Vector3(x + cos(TAU * i / 14.0) * 0.042, FLOOR + 0.011, z + sin(TAU * i / 14.0) * 0.042))
			k.tube(ring, 0.0075, 6, true)
			k.box(Vector3(x, FLOOR + 0.006, z + 0.044), Vector3(0.05, 0.014, 0.022), Basis(), 0.003)
	# Untergestell
	for s: float in [-1.0, 1.0]:
		_use(k, BLACK)
		k.box(Vector3(s * 1.140, FLOOR - 0.180, 0), Vector3(0.060, 0.235, 5.98), Basis(), 0.006)
		_sheet(k, "sill", Vector3(s * 1.1715, FLOOR - 0.180, 0), Vector3(0, 0, -s * 2.98), Vector3(0, 0.112, 0))
		k.box(Vector3(s * 0.50, FLOOR - 0.170, 0), Vector3(0.08, 0.20, 5.90), Basis(), 0.006)
		_use(k, CAST)                    # Sprengwerk mit Spannschloss
		_bar(k, Vector3(s * 1.10, 0.52, -2.55), Vector3(s * 1.10, 0.27, -0.85), 0.017, 10)
		_bar(k, Vector3(s * 1.10, 0.27, -0.85), Vector3(s * 1.10, 0.27, 0.85), 0.017, 10)
		_bar(k, Vector3(s * 1.10, 0.27, 0.85), Vector3(s * 1.10, 0.52, 2.55), 0.017, 10)
		_turn(k, Vector3(s * 1.10, 0.27, -0.14), Vector3.BACK, [Vector2(0.018, 0), Vector2(0.032, 0.015), Vector2(0.032, 0.265), Vector2(0.018, 0.28)], 6)
		for z: float in [-0.85, 0.85]:
			k.box(Vector3(s * 1.10, 0.39, z), Vector3(0.045, 0.27, 0.055), Basis(), 0.006)
		for z: float in [-1.9, 1.9]:     # Achshalter, Lager mit Deckel, Blattfedern
			for e: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.900, 0.46, z + e * 0.150), Vector3(0.022, 0.40, 0.055), Basis(Vector3.RIGHT, -e * 0.10), 0.004)
				_bar(k, Vector3(s * 0.900, 0.27, z + e * 0.13), Vector3(s * 0.900, 0.56, z + e * 0.52), 0.013, 8)
				_bar(k, Vector3(s * 0.965, 0.52, z + e * 0.47), Vector3(s * 0.965, 0.60, z + e * 0.49), 0.013, 8)
			k.box(Vector3(s * 0.900, 0.225, z), Vector3(0.026, 0.045, 0.34), Basis(), 0.004)
			k.box(Vector3(s * 0.945, SMALL, z), Vector3(0.150, 0.165, 0.190), Basis(), 0.020)
			_turn(k, Vector3(s * 1.018, SMALL, z), Vector3(s, 0, 0), [Vector2(0.070, 0), Vector2(0.066, 0.016), Vector2(0.030, 0.024), Vector2(0, 0.025)], 20)
			for e: float in [-1.0, 1.0]:
				_nut(k, Vector3(s * 1.020, SMALL + e * 0.055, z + e * 0.068), Vector3(s, 0, 0), 0.012)
			for e in 7:
				k.box(Vector3(s * 0.965, 0.425 + e * 0.015, z), Vector3(0.066, 0.012, 0.28 + e * 0.112), Basis(), 0.003)
			k.box(Vector3(s * 0.965, 0.470, z), Vector3(0.080, 0.130, 0.060), Basis(), 0.006)
			k.box(Vector3(s * 0.755, 0.33, z - signf(z) * 0.375), Vector3(0.070, 0.22, 0.045), Basis(), 0.012)      # Bremsklotz
			k.box(Vector3(s * 0.755, 0.45, z - signf(z) * 0.405), Vector3(0.028, 0.36, 0.022), Basis(), 0.004)
	for z: float in [-2.2, -1.0, 0.0, 1.0, 2.2]:
		k.box(Vector3(0, FLOOR - 0.16, z), Vector3(2.20, 0.16, 0.07), Basis(), 0.006)
	_bar(k, Vector3(0, 0.36, -1.50), Vector3(0, 0.36, 1.50), 0.018, 8)
	_turn(k, Vector3(-0.30, 0.42, 0.25), Vector3.BACK, [Vector2(0, 0), Vector2(0.10, 0.004), Vector2(0.115, 0.03), Vector2(0.115, 0.42), Vector2(0.10, 0.446), Vector2(0, 0.45)], 24)      # Bremszylinder
	_use(k, STEEL)                       # Bremshebel an der Bahnsteigseite, weißer Griff
	k.box(Vector3(1.185, 0.42, 0.62), Vector3(0.016, 0.045, 1.05), Basis(Vector3.RIGHT, 0.06), 0.004)
	_use(k, CREAM)
	_bar(k, Vector3(1.185, 0.388, 1.10), Vector3(1.185, 0.378, 1.28), 0.021, 10)
	for e: float in [-1.0, 1.0]:
		_use(k, RED)
		k.box(Vector3(0, 0.66, e * 3.005), Vector3(2.30, 0.26, 0.05), Basis(), 0.006)
		_coupler(k, e * 3.031, e)
	_lamp(k, Vector3(0.86, 0.90, 3.06), 1.0, 0.070)
	return k
