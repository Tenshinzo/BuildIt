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
const RUST := 12                     ## heiß gewordenes, rostiges Blech
const PIPE := 13                     ## alte, graue Rohre
const GLASS := 14                    ## Scheiben und Scheinwerfer, dunkel und spiegelnd
const HOSE := 15

## Dieselbe Liste wie in tools/train_textures.py
const RECTS := {
	"cab": Rect2(0, 0, 820, 563), "rear": Rect2(840, 0, 1160, 512), "backhead": Rect2(2020, 0, 560, 504), "number": Rect2(2600, 0, 512, 512),
	"deck": Rect2(3116, 0, 980, 1130), "sill": Rect2(0, 600, 1560, 60), "board": Rect2(0, 680, 1560, 124), "end": Rect2(0, 824, 640, 124),
	"gauge": Rect2(660, 824, 160, 160), "works": Rect2(840, 824, 160, 104),
}
const PIXELS := Vector2(4096, 1152)

const AXLES: Array[float] = [-1.05, 0.15, 1.35]
const RUNNERS: Array[float] = [-3.10, 2.55]      ## kleine Achsen vorn und hinten
const BIG := 0.56                    ## Halbmesser der Räder
const LEAD := 0.36
const SMALL := 0.32                  ## die des Wagens
const CRANK := 0.23
const LONG := 1.75                   ## Länge der Treibstange
const HEAD_Y := 0.62                 ## Höhe des Kreuzkopfs
const AXIS := 2.02                   ## Mitte des Kessels
const STACK := Vector3(0, 4.52, -2.80)           ## Mündung des Schornsteins
const LINK := Vector2(-0.62, 1.16)   ## Drehpunkt der Schwinge, z und y
const LAMP := Vector3(0, 3.09, -3.72)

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


static func _part(to: Node3D, file: String, at := Transform3D(), moves := "") -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = load(DIR + file + ".res")
	i.material_override = material()
	i.transform = at
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	i.lod_bias = 0.6                   # auf vier Gleisen stehen vier Züge, aus der Ferne reichen gröbere Stufen
	if moves:
		i.set_meta("moves", moves)
	to.add_child(i)
	return i


static func engine(toy := false) -> Node3D:
	var n := Node3D.new()
	_part(n, "engine")
	for z in AXLES:
		_part(n, "driver" if z == AXLES[1] else "axle", Transform3D(Basis(), Vector3(0, BIG, z)), "big")
	for z in RUNNERS:
		_part(n, "lead", Transform3D(Basis(), Vector3(0, LEAD, z)), "lead")
	for s: float in [-1.0, 1.0]:
		for q: Array in [["coupling", 0.90], ["main", 0.99], ["cross", 0.99], ["eccentric", 1.13], ["link", 1.13], ["lever", 1.13]]:
			var i := _part(n, q[0], Transform3D(Basis(), Vector3(s * q[1], 0, 0)), q[0])
			if q[1] > 1.0 and not toy:         # die Steuerung ist aus der Ferne nicht zu sehen
				i.visibility_range_end = 70.0
	pose(n, 0.6)
	if not toy:
		var l := SpotLight3D.new()
		l.position = LAMP - Vector3(0, 0, 0.25)
		l.rotation.x = -0.12
		l.light_color = Color(1.0, 0.80, 0.52)
		l.light_energy = 7.0
		l.spot_range = 26.0
		l.spot_angle = 30.0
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


## Räder und Steuerung zu dieser Drehung der großen Räder. Links läuft alles eine Viertelumdrehung versetzt.
## Heusinger-Steuerung: Eine Gegenkurbel schwingt über ihre Stange die Schwinge, der Voreilhebel hängt am Kreuzkopf.
static func pose(n: Node3D, turn: float) -> void:
	for c in n.get_children():
		var a := turn + (PI * 0.5 if c.position.x < 0.0 else 0.0)
		var pin := Vector2(AXLES[1] + sin(a) * CRANK, BIG + cos(a) * CRANK)      # z, y
		var head := pin.x - sqrt(LONG * LONG - (pin.y - HEAD_Y) * (pin.y - HEAD_Y))
		var back := Vector2(AXLES[1] + sin(a - 1.45) * 0.12, BIG + cos(a - 1.45) * 0.12)
		var swing := (back.x - AXLES[1]) / 0.36 * 0.95
		var foot := LINK + Vector2(sin(swing), -cos(swing)) * 0.36
		match c.get_meta("moves", ""):
			"big": c.rotation.x = turn
			"lead": c.rotation.x = turn * BIG / LEAD
			"small": c.rotation.x = turn * BIG / SMALL
			"coupling": c.position = Vector3(c.position.x, pin.y, pin.x)
			"cross": c.position = Vector3(c.position.x, HEAD_Y, head)
			"main":
				c.position = Vector3(c.position.x, pin.y, pin.x)
				c.rotation.x = asin((HEAD_Y - pin.y) / LONG)
			"eccentric":
				c.position = Vector3(c.position.x, back.y, back.x)
				c.rotation.x = atan2(foot.y - back.y, back.x - foot.x)
			"link":
				c.position = Vector3(c.position.x, LINK.y, LINK.x)
				c.rotation.x = -swing
			"lever":                 # oberes Ende an der Schieberstange, unteres am Kreuzkopf
				var top := AXLES[1] - LONG - 0.02 + (head - AXLES[1] + LONG) * 0.12
				c.position = Vector3(c.position.x, 1.17, top)
				c.rotation.x = -atan2(head - top, 0.60)


# --- Bauen, nur für tools/bake_train.gd ---

static func meshes() -> Dictionary:
	return {"engine": _engine(), "axle": _axle(BIG, 14, true), "driver": _axle(BIG, 14, true, true), "lead": _axle(LEAD, 9, false), "small": _axle(SMALL, 8, false), "coupling": _coupling(), "main": _main(),
		"cross": _cross(), "eccentric": _eccentric(), "link": _link(), "lever": _lever(), "wagon": _wagon()}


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
	var uv := func(x: float, y: float) -> Vector2: return (r.position + r.size * (part.position + part.size * Vector2(x, y))) / PIXELS
	k.quad(at - right + up, at + right + up, at + right - up, at - right - up, right.cross(up).normalized(), uv.call(0, 0), uv.call(1, 0), uv.call(1, 1), uv.call(0, 1))
	k.tone = was


## Drehteil um die Senkrechte. Stützpunkte nahe an jeder Kante halten lange Flächen glatt, sonst zöge sich die Rundung der Kante darüber.
static func _lathe(k: MeshKit, at: Vector3, pr: Array, sides := 24) -> void:
	var out := [pr[0]]
	for i in pr.size() - 1:
		var a: Vector2 = pr[i]
		var b: Vector2 = pr[i + 1]
		var l := a.distance_to(b)
		if l > 0.08:
			out.append(a.move_toward(b, 0.012))
			out.append(b.move_toward(a, 0.012))
		out.append(b)
	k.lathe(at, out, sides)


## Drehteil um eine beliebige Achse. pr: Halbmesser und Weg entlang der Achse
static func _turn(k: MeshKit, at: Vector3, axis: Vector3, pr: Array, sides := 24) -> void:
	var was := k.xf
	var u := axis.normalized()
	var x := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.UP).normalized()
	k.xf = was * Transform3D(Basis(x, u, x.cross(u)), at)
	_lathe(k, Vector3.ZERO, pr, sides)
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


## Klauenkupplung mit Kette, Entkuppelstange und Bremsschlauch. e zeigt nach außen
static func _coupler(k: MeshKit, z: float, e: float, y := 0.80) -> void:
	var out := Vector3(0, 0, e)
	_use(k, CAST)
	k.box(Vector3(0, y, z + e * 0.02), Vector3(0.46, 0.34, 0.05), Basis(), 0.012)
	for p: Vector2 in [Vector2(-0.18, -0.12), Vector2(0.18, -0.12), Vector2(-0.18, 0.12), Vector2(0.18, 0.12)]:
		_nut(k, Vector3(p.x, y + p.y, z + e * 0.045), out, 0.022)
	k.box(Vector3(0, y, z + e * 0.09), Vector3(0.24, 0.22, 0.14), Basis(), 0.02)
	k.box(Vector3(0, y, z + e * 0.16), Vector3(0.17, 0.16, 0.10), Basis(), 0.02)
	k.box(Vector3(-0.085 * e, y, z + e * 0.225), Vector3(0.10, 0.25, 0.13), Basis(Vector3.UP, 0.30 * e), 0.022)      # Kopf
	k.box(Vector3(0.090 * e, y, z + e * 0.200), Vector3(0.085, 0.20, 0.11), Basis(Vector3.UP, -0.45 * e), 0.022)
	_use(k, STEEL, 0.4)
	k.box(Vector3(0.050 * e, y, z + e * 0.275), Vector3(0.135, 0.22, 0.060), Basis(Vector3.UP, 0.25 * e), 0.026)     # Klaue
	_bar(k, Vector3(0.105 * e, y - 0.17, z + e * 0.235), Vector3(0.105 * e, y + 0.17, z + e * 0.235), 0.019, 14)
	_use(k, PIPE)                        # Entkuppelstange quer über die Bohle
	_pipe(k, [Vector3(-0.98, y - 0.08, z + e * 0.13), Vector3(-0.98, y + 0.16, z + e * 0.10), Vector3(0.0, y + 0.19, z + e * 0.10), Vector3(0.06, y + 0.15, z + e * 0.22)], 0.013, 10, 0.05)
	for i in 5:
		var c := Vector3(0.06, y + 0.135 - i * 0.030, z + e * 0.225)
		var ring := PackedVector3Array()
		for a in 10:
			var q := Vector2(cos(TAU * a / 10.0) * 0.012, sin(TAU * a / 10.0) * 0.022)
			ring.append(c + (Vector3(q.x, q.y, 0) if i % 2 else Vector3(0, q.y, q.x)))
		k.tube(ring, 0.004, 5, true)
	_use(k, HOSE)
	_pipe(k, [Vector3(0.42, y - 0.10, z - e * 0.05), Vector3(0.42, y - 0.08, z + e * 0.10), Vector3(0.42, y + 0.10, z + e * 0.16), Vector3(0.40, y - 0.10, z + e * 0.26), Vector3(0.36, y - 0.40, z + e * 0.22)], 0.027, 14, 0.12)
	_use(k, BRASS)
	_turn(k, Vector3(0.36, y - 0.40, z + e * 0.22), Vector3(-0.2, -1.0, -0.1 * e), [Vector2(0.029, -0.02), Vector2(0.036, 0.0), Vector2(0.036, 0.03), Vector2(0.026, 0.04), Vector2(0.040, 0.05), Vector2(0.040, 0.07), Vector2(0, 0.074)], 16)


## Halbrunder Nietkopf
static func _rivet(k: MeshKit, at: Vector3, out: Vector3, r := 0.012) -> void:
	_turn(k, at, out, [Vector2(r, 0), Vector2(r * 0.80, r * 0.42), Vector2(r * 0.40, r * 0.66), Vector2(0, r * 0.72)], 8)


static func _rivets(k: MeshKit, a: Vector3, b: Vector3, out: Vector3, gap := 0.07, r := 0.011) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / gap))
	for i in n + 1:
		_rivet(k, a.lerp(b, float(i) / n), out, r)


## Flansch mit Muttern im Kreis
static func _flange(k: MeshKit, at: Vector3, out: Vector3, r: float, thick := 0.025, nuts := 6) -> void:
	_turn(k, at, out, [Vector2(0, 0), Vector2(r, 0), Vector2(r, thick * 0.85), Vector2(r - 0.004, thick), Vector2(0, thick)], 24)
	var u := out.normalized()
	var x := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in nuts:
		var a := TAU * (i + 0.5) / nuts
		_nut(k, at + u * thick + (x * cos(a) + u.cross(x) * sin(a)) * (r - 0.022), out, 0.012)


## Ventil auf einem Rohr: Gehäuse mit Muttern, Spindel und Handrad
static func _valve(k: MeshKit, at: Vector3, along: Vector3, up: Vector3, s := 1.0) -> void:
	_use(k, BRASS)
	_turn(k, at - along.normalized() * 0.075 * s, along, [Vector2(0.020, 0), Vector2(0.034, 0.004), Vector2(0.034, 0.030), Vector2(0.024, 0.036), Vector2(0.036, 0.060), Vector2(0.036, 0.090), Vector2(0.024, 0.114), Vector2(0.034, 0.120), Vector2(0.034, 0.146), Vector2(0.020, 0.150)].map(func(q: Vector2) -> Vector2: return q * s), 12)
	_turn(k, at, up, [Vector2(0.024, 0), Vector2(0.024, 0.045), Vector2(0.033, 0.048), Vector2(0.033, 0.066), Vector2(0.012, 0.072), Vector2(0.010, 0.13), Vector2(0, 0.13)].map(func(q: Vector2) -> Vector2: return q * s), 12)
	_use(k, CAST)
	_hand_wheel(k, at + up.normalized() * 0.125 * s, up, 0.055 * s)


## Achse mit zwei Rädern. big: Treibrad, die rechte Kurbel steht oben, die linke eine Viertelumdrehung weiter. gear: mit Gegenkurbel
static func _axle(r: float, spokes: int, big: bool, gear := false) -> MeshKit:
	var k := _kit(0.0)
	_use(k, CAST, 0.4)
	_bar(k, Vector3(-0.72, 0, 0), Vector3(0.72, 0, 0), 0.075 if big else 0.055, 20)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.755, 0, 0)
		var out := Vector3(s, 0, 0)
		_use(k, STEEL, 0.15)             # Radreifen: Lauffläche blank, innen der Spurkranz
		_turn(k, c, out, [Vector2(r - 0.050, -0.056), Vector2(r + 0.020, -0.056), Vector2(r + 0.027, -0.046), Vector2(r + 0.020, -0.032), Vector2(r + 0.002, -0.022), Vector2(r - 0.004, 0.054), Vector2(r - 0.010, 0.060), Vector2(r - 0.050, 0.060)], 72)
		_use(k, BLACK, 0.25)
		_turn(k, c, out, [Vector2(r - 0.100, -0.036), Vector2(r - 0.044, -0.042), Vector2(r - 0.044, 0.050), Vector2(r - 0.054, 0.052), Vector2(r - 0.092, 0.044), Vector2(r - 0.102, 0.030), Vector2(r - 0.100, -0.036)], 72)
		for i in spokes:
			var a := TAU * (i + 0.5) / spokes
			var d := Vector3(0, cos(a), sin(a))
			var side := out.cross(d)
			var from := 0.075 if big else 0.045
			var ring := []
			for q: Array in [[from, 0.034, 0.038], [lerpf(from, r - 0.09, 0.25), 0.024, 0.031], [lerpf(from, r - 0.09, 0.65), 0.019, 0.025], [r - 0.115, 0.022, 0.025], [r - 0.090, 0.036, 0.027]]:
				var l := []
				for e in 12:
					var w := TAU * e / 12.0
					l.append([c + d * q[0] + side * cos(w) * q[1] + out * sin(w) * q[2], (side * cos(w) / q[1] + out * sin(w) / q[2]).normalized()])
				ring.append(l)
			for q in ring.size() - 1:
				for e in 12:
					var f := (e + 1) % 12
					k.quads(ring[q][e][0], ring[q][f][0], ring[q + 1][f][0], ring[q + 1][e][0], ring[q][e][1], ring[q][f][1], ring[q + 1][f][1], ring[q + 1][e][1])
		var hub := 0.135 if big else 0.085
		_turn(k, c, out, [Vector2(hub, -0.045), Vector2(hub, 0.044), Vector2(hub - 0.008, 0.052), Vector2(hub * 0.62, 0.060), Vector2(0.050, 0.060)], 32)
		_use(k, STEEL, 0.6)
		_turn(k, c, out, [Vector2(0.060, 0.054), Vector2(0.060, 0.070), Vector2(0.050, 0.078), Vector2(0.016, 0.078), Vector2(0.012, 0.070), Vector2(0, 0.070)], 24)
		if not big:
			_use(k, CAST, 0.3)
			for i in 6:
				var a := TAU * i / 6.0
				_nut(k, c + out * 0.056 + Vector3(0, cos(a), sin(a)) * (hub - 0.020), out, 0.011)
			continue
		var up := Vector3(0, 1, 0) if s > 0.0 else Vector3(0, 0, 1)
		var ahead := Vector3(0, 0, 1) if s > 0.0 else Vector3(0, -1, 0)
		_use(k, BLACK, 0.25)             # Gegengewicht gegenüber der Kurbel
		var at := func(a: float, far: float, x: float) -> Vector3: return c + (-up * cos(a) + ahead * sin(a)) * far + out * x
		var inner := func(a: float) -> float: return minf(0.285 / maxf(cos(a), 0.3), r - 0.07)
		for i in 18:
			var a0 := lerpf(-0.90, 0.90, i / 18.0)
			var a1 := lerpf(-0.90, 0.90, (i + 1) / 18.0)
			k.quad(at.call(a0, inner.call(a0), 0.052), at.call(a1, inner.call(a1), 0.052), at.call(a1, r - 0.06, 0.052), at.call(a0, r - 0.06, 0.052), out)
			k.quad(at.call(a0, inner.call(a0), 0.052), at.call(a1, inner.call(a1), 0.052), at.call(a1, inner.call(a1), -0.036), at.call(a0, inner.call(a0), -0.036), up)
		k.box(c + up * CRANK * 0.5 + out * 0.036, Vector3(0.056, CRANK + 0.03, 0.150), Basis(out, up, out.cross(up)), 0.02)
		_turn(k, c + up * CRANK, out, [Vector2(0.098, -0.04), Vector2(0.098, 0.060), Vector2(0.088, 0.072), Vector2(0, 0.072)], 28)
		_use(k, STEEL, 0.9)
		var end := 0.345 if gear else 0.185
		_turn(k, c + up * CRANK, out, [Vector2(0.042, 0.06), Vector2(0.042, end), Vector2(0.034, end + 0.010), Vector2(0, end + 0.011)], 20)
		if gear:
			var a := cos(1.45) * 0.12
			var back := up * a - ahead * sin(1.45) * 0.12
			var arm := back - up * CRANK
			var u := arm.normalized()
			_use(k, STEEL, 0.5)
			k.box(c + up * CRANK + arm * 0.5 + out * 0.335, Vector3(0.034, arm.length(), 0.075), Basis(out, u, out.cross(u)), 0.010)
			for q: Vector3 in [up * CRANK, back]:
				_turn(k, c + q, out, [Vector2(0.052, 0.317), Vector2(0.056, 0.321), Vector2(0.056, 0.351), Vector2(0.052, 0.355), Vector2(0, 0.355)], 22)
			_turn(k, c + back, out, [Vector2(0.024, 0.35), Vector2(0.024, 0.42), Vector2(0.018, 0.425), Vector2(0, 0.425)], 14)
			_nut(k, c + back + out * 0.42, out, 0.020)
	return k


## Stange mit Doppel-T-Profil zwischen zwei Punkten auf z, zu den Enden hin kräftiger
static func _beam(k: MeshKit, a: float, b: float, high: float, wide: float) -> void:
	k.box(Vector3(0, 0, (a + b) * 0.5), Vector3(wide * 0.42, high * 0.62, absf(b - a)), Basis(), 0.002)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, s * high * 0.39, (a + b) * 0.5), Vector3(wide, high * 0.22, absf(b - a)), Basis(), 0.004)
	for q: Array in [[a, signf(b - a)], [b, signf(a - b)]]:
		k.box(Vector3(0, 0, q[0] + q[1] * 0.075), Vector3(wide * 1.12, high * 1.12, 0.15), Basis(), 0.010)


## Lagerkopf mit Bronzebuchse, Keil, Muttern und Öler
static func _bearing(k: MeshKit, z: float, r: float, wide: float, cup := true) -> void:
	var out := Vector3.RIGHT
	_use(k, STEEL, 0.55)
	_turn(k, Vector3(-wide * 0.5, 0, z), out, [Vector2(r * 0.55, 0), Vector2(r - 0.005, 0), Vector2(r, 0.005), Vector2(r, wide - 0.005), Vector2(r - 0.005, wide), Vector2(r * 0.62, wide)], 32)
	_use(k, BRASS, 0.8)
	for s: float in [-1.0, 1.0]:
		_turn(k, Vector3(s * wide * 0.5, 0, z), out * s, [Vector2(r * 0.66, -0.002), Vector2(r * 0.66, 0.005), Vector2(r * 0.42, 0.005), Vector2(r * 0.42, -0.02)], 24)
	if not cup:
		return
	_lathe(k, Vector3(0, r, z), [Vector2(0.018, -0.006), Vector2(0.018, 0.022), Vector2(0.026, 0.026), Vector2(0.026, 0.046), Vector2(0.010, 0.054), Vector2(0, 0.056)], 14)
	_use(k, STEEL, 0.5)
	for e: float in [-1.0, 1.0]:
		_bar(k, Vector3(0, -r * 1.12, z + e * r * 1.05), Vector3(0, r * 1.08, z + e * r * 1.05), 0.010, 8)
		_nut(k, Vector3(0, r * 0.95, z + e * r * 1.05), Vector3.UP, 0.016)
		_nut(k, Vector3(0, -r * 0.95, z + e * r * 1.05), Vector3.DOWN, 0.016)


## Kuppelstange über alle drei Zapfen, Nullpunkt am mittleren
static func _coupling() -> MeshKit:
	var k := _kit(0.0)
	var a := AXLES[0] - AXLES[1]
	var b := AXLES[2] - AXLES[1]
	_use(k, STEEL, 0.4)
	_beam(k, a, 0.0, 0.092, 0.042)
	_beam(k, 0.0, b, 0.092, 0.042)
	for z: float in [a, 0.0, b]:
		_bearing(k, z, 0.088, 0.064)
	_use(k, STEEL, 0.4)
	_bar(k, Vector3(-0.035, 0, 0.17), Vector3(0.035, 0, 0.17), 0.026, 14)       # Gelenk
	return k


static func _main() -> MeshKit:
	var k := _kit(0.0)
	_use(k, STEEL, 0.35)
	_beam(k, -LONG, 0.0, 0.108, 0.044)
	_bearing(k, 0.0, 0.100, 0.070)
	_bearing(k, -LONG, 0.066, 0.056, false)
	return k


## Kreuzkopf mit Gleitschuhen, Zapfen und Kolbenstange, unten der Arm für den Voreilhebel
static func _cross() -> MeshKit:
	var k := _kit(0.0)
	_use(k, CAST, 0.7)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, s * 0.108, 0), Vector3(0.110, 0.038, 0.34), Basis(), 0.008)
		k.box(Vector3(s * 0.050, 0, 0), Vector3(0.018, 0.19, 0.19), Basis(), 0.008)
		k.box(Vector3(s * 0.050, 0, -0.12), Vector3(0.018, 0.12, 0.10), Basis(), 0.008)
	k.box(Vector3(0.0, 0, -0.17), Vector3(0.10, 0.11, 0.07), Basis(), 0.012)
	_use(k, STEEL, 0.6)
	_bar(k, Vector3(-0.075, 0, 0), Vector3(0.075, 0, 0), 0.030, 18)
	for s: float in [-1.0, 1.0]:
		_nut(k, Vector3(s * 0.066, 0, 0), Vector3(s, 0, 0), 0.034)
		k.box(Vector3(s * 0.115, -0.09, -0.02), Vector3(0.10, 0.030, 0.05), Basis(), 0.006)
	_turn(k, Vector3(0, 0, -0.19), Vector3(0, 0, -1), [Vector2(0.050, 0), Vector2(0.050, 0.05), Vector2(0.028, 0.06), Vector2(0.028, 0.62), Vector2(0, 0.62)], 20)
	return k


static func _eccentric() -> MeshKit:
	var k := _kit(0.0)
	_use(k, STEEL, 0.35)
	k.box(Vector3(0.05, 0, -0.40), Vector3(0.026, 0.050, 0.72), Basis(), 0.006)
	k.xf.origin.x = 0.05
	_bearing(k, 0.0, 0.052, 0.040, false)
	_bearing(k, -0.80, 0.042, 0.040, false)
	return k


## Schwinge: gebogener Schlitz mit Stein, hängt an ihrem Zapfen
static func _link() -> MeshKit:
	var k := _kit(0.0)
	_use(k, STEEL, 0.3)
	for z: float in [-0.045, 0.045]:     # zwei gebogene Wangen
		for i in 12:
			var a := lerpf(-0.24, 0.24, i / 11.0)
			k.box(Vector3(0, a, z - 0.9 * a * a * 1.2), Vector3(0.050, 0.050, 0.026), Basis(Vector3.RIGHT, -2.1 * a), 0.004)
	for y: float in [-0.255, 0.255]:
		k.box(Vector3(0, y, -0.065), Vector3(0.052, 0.050, 0.125), Basis(), 0.012)
	k.box(Vector3(0, -0.315, -0.030), Vector3(0.036, 0.13, 0.050), Basis(), 0.010)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.034, 0, 0), Vector3(0.016, 0.13, 0.15), Basis(), 0.008)
		_bar(k, Vector3(s * 0.034, 0, 0), Vector3(s * 0.10, 0, 0), 0.026, 14)
	_bar(k, Vector3(-0.04, -0.36, 0), Vector3(0.085, -0.36, 0), 0.022, 12)
	_use(k, BRASS, 0.6)
	k.box(Vector3(0, 0.10, -0.012), Vector3(0.056, 0.075, 0.056), Basis(), 0.006)
	return k


## Voreilhebel, Lenkerstange zum Kreuzkopf und die Schieberschubstange nach hinten zur Schwinge
static func _lever() -> MeshKit:
	var k := _kit(0.0)
	_use(k, STEEL, 0.3)
	k.box(Vector3(0, -0.28, 0), Vector3(0.026, 0.62, 0.044), Basis(), 0.008)
	for y: float in [0.05, -0.05, -0.585]:
		_bar(k, Vector3(-0.030, y, 0), Vector3(0.034, y, 0), 0.030, 14)
		_nut(k, Vector3(0.030, y, 0), Vector3.RIGHT, 0.018)
	return k


static func _engine() -> MeshKit:
	var k := _kit(1.0)
	_frame_(k)
	_pilot(k)
	_cylinders(k)
	_motion(k)
	_boiler(k)
	_front(k)
	_stack(k)
	_domes(k)
	_piping(k)
	_cab(k)
	_footplate(k)
	return k


## Barrenrahmen, Achslager, Federn, Bremsen, Aschkasten
static func _frame_(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		_use(k, BLACK, 0.3)
		k.box(Vector3(s * 0.52, 0.93, -0.70), Vector3(0.10, 0.12, 6.4), Basis(), 0.012)
		k.box(Vector3(s * 0.52, 0.38, 0.15), Vector3(0.10, 0.09, 3.2), Basis(), 0.012)
		for z: float in [-1.42, -0.68, -0.22, 0.52, 0.98, 1.72]:
			k.box(Vector3(s * 0.52, 0.65, z), Vector3(0.10, 0.50, 0.10), Basis(), 0.012)
		for z in AXLES:
			_use(k, CAST, 0.8)
			k.box(Vector3(s * 0.55, BIG, z), Vector3(0.16, 0.30, 0.28), Basis(), 0.014)
			_use(k, CAST, 0.35)          # Blattfeder über dem Rahmen
			for e in 8:
				k.box(Vector3(s * 0.52, 1.13 - e * 0.017 - 0.0, z), Vector3(0.085, 0.014, 0.88 - e * 0.10), Basis(), 0.003)
			k.box(Vector3(s * 0.52, 1.07, z), Vector3(0.10, 0.19, 0.075), Basis(), 0.008)
			for e: float in [-0.41, 0.41]:
				_bar(k, Vector3(s * 0.52, 0.96, z + e), Vector3(s * 0.52, 1.16, z + e), 0.015, 8)
				_nut(k, Vector3(s * 0.52, 1.135, z + e), Vector3.UP, 0.024)
			_use(k, CAST)                # Bremse hinter dem Rad
			var brake := z + BIG + 0.045
			for e in 5:
				var a := (e - 2) * 0.13
				k.box(Vector3(s * 0.755, BIG + sin(a) * (BIG + 0.045), z + cos(a) * (BIG + 0.045)), Vector3(0.10, 0.085, 0.055), Basis(Vector3.RIGHT, -a), 0.008)
			k.box(Vector3(s * 0.755, 0.80, brake + 0.035), Vector3(0.034, 0.56, 0.030), Basis(), 0.006)
			_bar(k, Vector3(s * 0.86, 0.56, brake + 0.035), Vector3(s * 0.30, 0.56, brake + 0.035), 0.022, 10)
			_nut(k, Vector3(s * 0.772, 1.05, brake + 0.035), Vector3(s, 0, 0), 0.026)
		_use(k, PIPE)                    # Sandrohre
		for q: Array in [[-1.62, -1.55], [0.86, 0.76]]:
			_pipe(k, [Vector3(s * 0.70, 1.40, q[0]), Vector3(s * 0.755, 0.70, q[0] - 0.02), Vector3(s * 0.755, 0.10, q[1])], 0.019, 10, 0.14)
		for z in RUNNERS:                # Drehgestelle der Laufachsen
			_use(k, CAST, 0.5)
			k.box(Vector3(s * 0.56, LEAD, z), Vector3(0.14, 0.22, 0.22), Basis(), 0.014)
			k.box(Vector3(s * 0.56, 0.60, z), Vector3(0.09, 0.07, 0.76), Basis(), 0.010)
			for e: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.56, 0.48, z + e * 0.22), Vector3(0.060, 0.040, 0.34), Basis(Vector3.RIGHT, e * 0.65), 0.006)
			for e in 5:
				k.box(Vector3(s * 0.56, 0.78 - e * 0.016, z), Vector3(0.070, 0.013, 0.60 - e * 0.09), Basis(), 0.003)
	_use(k, BLACK, 0.3)
	for z: float in [-3.55, -2.35, -1.55, -0.45, 0.75, 1.90, 2.95]:
		k.box(Vector3(0, 0.90, z), Vector3(1.10, 0.16, 0.08), Basis(), 0.010)
	_use(k, CAST)
	k.box(Vector3(0, 0.62, 1.35), Vector3(0.80, 0.55, 1.10), Basis(), 0.04)       # Aschkasten
	_bar(k, Vector3(0, 0.56, -0.40), Vector3(0, 0.56, 2.10), 0.022, 10)
	_use(k, BLACK)                       # hintere Bohle
	k.box(Vector3(0, 0.98, 2.98), Vector3(2.50, 0.36, 0.12), Basis(), 0.012)
	_coupler(k, 3.04, 1.0)
	_use(k, BLACK)                       # Hauptluftbehälter unter dem Führerhaus
	for s: float in [-1.0, 1.0]:
		for y: float in [1.03]:
			_turn(k, Vector3(s * 1.08, y, 1.45), Vector3.BACK, [Vector2(0, -0.045), Vector2(0.09, -0.035), Vector2(0.145, -0.005), Vector2(0.158, 0.04), Vector2(0.158, 1.24), Vector2(0.145, 1.285), Vector2(0.09, 1.315), Vector2(0, 1.325)], 40)
		_use(k, CAST)
		for z: float in [1.68, 2.48]:
			_turn(k, Vector3(s * 1.08, 1.03, z), Vector3.BACK, [Vector2(0.157, -0.025), Vector2(0.165, -0.021), Vector2(0.165, 0.021), Vector2(0.157, 0.025)], 40)
			_bar(k, Vector3(s * 1.08, 1.18, z), Vector3(s * 1.08, 1.24, z), 0.018, 8)
		_use(k, BLACK)


## Bohle, Schienenräumer aus einzelnen Streben, Geländer, Stützen zur Rauchkammer
static func _pilot(k: MeshKit) -> void:
	var z0 := -4.10
	_use(k, BLACK)
	k.box(Vector3(0, 1.07, z0), Vector3(2.84, 0.30, 0.17), Basis(), 0.014)
	_use(k, PIPE)
	k.box(Vector3(0, 1.235, z0 + 0.24), Vector3(2.90, 0.030, 0.66), Basis(), 0.006)      # Trittblech
	for i in 27:
		k.box(Vector3(-1.38 + i * 0.106, 1.253, z0 + 0.24), Vector3(0.014, 0.008, 0.60), Basis(), 0.002)
	_use(k, BLACK)
	for s: float in [-1.0, 1.0]:         # Konsolen unter dem Blech, wie Kästen
		k.box(Vector3(s * 1.30, 1.08, z0 + 0.32), Vector3(0.028, 0.29, 0.50), Basis(), 0.006)
		k.box(Vector3(s * 1.18, 0.95, z0 + 0.32), Vector3(0.24, 0.024, 0.50), Basis(), 0.006)
		_rivets(k, Vector3(s * 1.316, 1.18, z0 + 0.12), Vector3(s * 1.316, 1.18, z0 + 0.52), Vector3(s, 0, 0), 0.08)
		_rivets(k, Vector3(s * 1.36, 0.97, z0 - 0.086), Vector3(s * 1.36, 1.17, z0 - 0.086), Vector3.FORWARD, 0.065, 0.013)
	# Streben: oben dicht an der Bohle, unten auf einem Keil
	var tip := Vector3(0, 0.115, -5.02)
	var wing := Vector3(1.26, 0.115, -4.30)
	_use(k, RED)
	k.box(Vector3(0, 1.10, z0 - 0.115), Vector3(2.36, 0.11, 0.06), Basis(), 0.010)
	for s: float in [-1.0, 1.0]:
		var end := Vector3(s * wing.x, wing.y, wing.z)
		var u := (end - tip).normalized()
		k.box((tip + end) * 0.5, Vector3(tip.distance_to(end) + 0.03, 0.085, 0.075), Basis(u, Vector3.UP, u.cross(Vector3.UP)), 0.012)
		k.box((tip + end) * 0.5 + Vector3(0, -0.045, 0) + u.cross(Vector3.UP) * -0.03 * s, Vector3(tip.distance_to(end), 0.022, 0.13), Basis(u, Vector3.UP, u.cross(Vector3.UP)), 0.005)
		for i in 10:
			var t := (i + 0.35) / 10.0
			var low := tip.lerp(end, t) + Vector3(0, 0.03, 0.01)
			var high := Vector3(s * lerpf(0.085, 1.14, t), 1.135, z0 - 0.105)
			if i < 3:                    # vor der Kupplung enden die mittleren tiefer auf einer Leiste
				high = low.lerp(high, 0.58)
			var d := (high - low).normalized()
			var x := d.cross(Vector3.FORWARD).normalized()
			k.box((low + high) * 0.5, Vector3(0.052, low.distance_to(high), 0.088), Basis(x, d, x.cross(d)), 0.013)
			if i >= 3:
				_nut(k, Vector3(s * lerpf(0.085, 1.14, t), 1.105, z0 - 0.165), Vector3.FORWARD, 0.015)
		k.box(Vector3(s * 1.16, 0.62, -4.25), Vector3(0.055, 1.02, 0.075), Basis(Vector3.RIGHT, 0.10), 0.012)
		k.box(Vector3(s * 1.36, 0.150, -4.34), Vector3(0.24, 0.026, 0.26), Basis(), 0.008)      # Tritt außen
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(s * 1.36, 0.172, -4.34 + e * 0.12), Vector3(0.24, 0.040, 0.016), Basis(), 0.004)
	k.box(Vector3(0, 0.70, -4.565), Vector3(0.78, 0.055, 0.08), Basis(), 0.012)
	_use(k, BLACK)                       # Kasten hinter der Kupplung
	k.box(Vector3(0, 0.93, z0 - 0.16), Vector3(0.62, 0.40, 0.26), Basis(), 0.020)
	for x: float in [-0.25, 0.25]:
		for y: float in [0.80, 1.06]:
			_nut(k, Vector3(x, y, z0 - 0.29), Vector3.FORWARD, 0.022)
	_coupler(k, z0 - 0.28, -1.0, 0.94)
	# Geländer
	_use(k, PIPE)
	_pipe(k, [Vector3(-1.38, 1.05, z0 - 0.10), Vector3(-1.38, 1.66, z0 - 0.10), Vector3(1.38, 1.66, z0 - 0.10), Vector3(1.38, 1.05, z0 - 0.10)], 0.019, 14, 0.09)
	for s: float in [-1.0, 1.0]:
		_pipe(k, [Vector3(s * 1.38, 1.60, z0 - 0.10), Vector3(s * 1.38, 1.60, z0 + 0.16), Vector3(s * 1.38, 1.24, z0 + 0.30)], 0.016, 10, 0.10)
		k.box(Vector3(s * 1.38, 1.10, z0 - 0.115), Vector3(0.060, 0.12, 0.030), Basis(), 0.006)
		_nut(k, Vector3(s * 1.38, 1.10, z0 - 0.130), Vector3.FORWARD, 0.016)
		# Stützen von der Rauchkammer schräg nach vorn
		var a := Vector3(s * 0.70, 1.78, -3.44)
		var b := Vector3(s * 0.98, 1.27, z0 + 0.14)
		_bar(k, a, b, 0.034, 18)
		_flange(k, Vector3(s * 0.98, 1.245, z0 + 0.14), Vector3.UP, 0.075, 0.022, 4)
		_use(k, CAST)
		k.box(a + Vector3(-s * 0.02, 0.01, 0.0), Vector3(0.10, 0.13, 0.11), Basis(Vector3.BACK, -s * 0.3), 0.018)
		_bar(k, a - Vector3(s * 0.07, 0, 0), a + Vector3(s * 0.075, 0, 0), 0.022, 12)
		_nut(k, a + Vector3(s * 0.06, 0, 0), Vector3(s, 0, 0), 0.030)
		_use(k, PIPE)


## Umriss um zwei Kreise in der xy-Ebene: unten der Zylinder, oben der Schieberkasten
static func _egg(a: Vector2, ra: float, b: Vector2, rb: float, grow := 0.0) -> Array:
	ra += grow
	rb += grow
	var d := (b - a).normalized()
	var side := Vector2(-d.y, d.x)
	var lean := asin((ra - rb) / a.distance_to(b))
	var out := []
	for i in 25:                         # unten herum
		var w := lerpf(PI * 0.5 - lean, PI * 1.5 + lean, i / 24.0)
		var n := d * cos(w) + side * sin(w)
		out.append([a + n * ra, n])
	for i in 17:
		var w := lerpf(-PI * 0.5 + lean, PI * 0.5 - lean, i / 16.0)
		var n := d * cos(w) + side * sin(w)
		out.append([b + n * rb, n])
	return out


static func _cylinders(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var c := Vector2(s * 1.02, HEAD_Y)
		var v := Vector2(s * 1.06, 1.17)
		var z0 := -2.86
		var z1 := -1.92
		var put := func(q: Vector2, z: float) -> Vector3: return Vector3(q.x, q.y, z)
		_use(k, GREEN)                   # Mantel, glänzend schwarz
		var ring := _egg(c, 0.335, v, 0.215)
		for i in ring.size():
			var p: Array = ring[i]
			var q: Array = ring[(i + 1) % ring.size()]
			var m := Vector3(p[1].x, p[1].y, 0)
			var n := Vector3(q[1].x, q[1].y, 0)
			for e: Array in [[z0, 1.0], [z1, -1.0]]:      # gerundete Kante zur Stirn
				var last: Array = [put.call(p[0], e[0] + e[1] * 0.045), put.call(q[0], e[0] + e[1] * 0.045), m, n]
				for h in 4:
					var w := PI * 0.5 * (h + 1) / 4.0
					var back := Vector3(0, 0, -e[1])
					var next := [put.call(p[0] - p[1] * 0.045 * (1.0 - cos(w)), e[0] + e[1] * 0.045 * (1.0 - sin(w))), put.call(q[0] - q[1] * 0.045 * (1.0 - cos(w)), e[0] + e[1] * 0.045 * (1.0 - sin(w))), m * cos(w) + back * sin(w), n * cos(w) + back * sin(w)]
					k.quads(last[0], last[1], next[1], next[0], last[2], last[3], next[3], next[2])
					last = next
				k.tri(last[0], last[1], put.call((c + v) * 0.5, e[0]), Vector3(0, 0, -e[1]), Vector3(0, 0, -e[1]), Vector3(0, 0, -e[1]))
			k.quads(put.call(p[0], z0 + 0.045), put.call(q[0], z0 + 0.045), put.call(q[0], z1 - 0.045), put.call(p[0], z1 - 0.045), m, n, n, m)
		for z: float in [z0 + 0.10, z1 - 0.10]:           # Schrauben des Mantels
			for i in range(2, ring.size(), 4):
				_rivet(k, put.call(ring[i][0], z), Vector3(ring[i][1].x, ring[i][1].y, 0), 0.012)
		for e: Array in [[z0, -1.0], [z1, 1.0]]:
			var out := Vector3(0, 0, e[1])
			_use(k, CAST)                # Deckel von Zylinder und Schieber mit Mutternkranz
			_turn(k, put.call(c, e[0]), out, [Vector2(0.300, -0.01), Vector2(0.300, 0.026), Vector2(0.292, 0.034), Vector2(0.232, 0.036), Vector2(0.222, 0.050), Vector2(0.120, 0.066), Vector2(0.060, 0.070), Vector2(0, 0.070)], 48)
			_turn(k, put.call(v, e[0]), out, [Vector2(0.182, -0.01), Vector2(0.182, 0.026), Vector2(0.175, 0.033), Vector2(0.130, 0.035), Vector2(0.115, 0.062), Vector2(0.060, 0.080), Vector2(0, 0.082)], 36)
			for i in 14:
				var a := TAU * (i + 0.5) / 14.0
				_nut(k, put.call(c + Vector2(cos(a), sin(a)) * 0.264, e[0] + e[1] * 0.034), out, 0.020)
			for i in 9:
				var a := TAU * (i + 0.5) / 9.0
				_nut(k, put.call(v + Vector2(cos(a), sin(a)) * 0.153, e[0] + e[1] * 0.032), out, 0.015)
		_use(k, CAST)                    # Stopfbuchsen hinten
		_turn(k, put.call(c, z1 + 0.06), Vector3.BACK, [Vector2(0.085, 0), Vector2(0.085, 0.05), Vector2(0.066, 0.055), Vector2(0.066, 0.10), Vector2(0.034, 0.105)], 24)
		_turn(k, put.call(v, z1 + 0.06), Vector3.BACK, [Vector2(0.060, 0), Vector2(0.060, 0.05), Vector2(0.044, 0.055), Vector2(0.044, 0.10), Vector2(0.022, 0.105)], 20)
		_use(k, CAST)                    # Sattel zur Rauchkammer
		k.box(Vector3(s * 0.52, 0.98, -2.39), Vector3(0.62, 0.42, 0.78), Basis(), 0.04)
		k.box(Vector3(s * 0.34, 1.26, -2.39), Vector3(0.52, 0.42, 0.66), Basis(Vector3.BACK, s * 0.35), 0.05)
		# Dickes Dampfrohr mit Schellen zum Kessel
		_use(k, CAST)
		var top := Vector3(s * 0.62, 1.88, -2.46)
		var low := Vector3(s * 1.07, 1.30, -2.36)
		_bar(k, top, low, 0.118, 28)
		_turn(k, top, low - top, [Vector2(0.175, -0.05), Vector2(0.175, 0.030), Vector2(0.150, 0.075), Vector2(0.116, 0.10)], 28)
		_turn(k, low, top - low, [Vector2(0.152, -0.02), Vector2(0.152, 0.075), Vector2(0.144, 0.083), Vector2(0.116, 0.085)], 28)
		_turn(k, low.lerp(top, 0.42), top - low, [Vector2(0.117, -0.030), Vector2(0.130, -0.026), Vector2(0.130, 0.026), Vector2(0.117, 0.030)], 28)
		for i in 8:
			var u := (top - low).normalized()
			var x := u.cross(Vector3.BACK).normalized()
			var a := TAU * i / 8.0
			_nut(k, low + u * 0.080 + (x * cos(a) + u.cross(x) * sin(a)) * 0.134, u, 0.014)
		_use(k, BRASS)                   # Schmiergefäß obenauf
		_lathe(k, put.call(v + Vector2(0, 0.215), -2.62), [Vector2(0.030, -0.01), Vector2(0.030, 0.02), Vector2(0.016, 0.03), Vector2(0.016, 0.06), Vector2(0.038, 0.07), Vector2(0.040, 0.13), Vector2(0.024, 0.155), Vector2(0.010, 0.16), Vector2(0, 0.175)], 18)
		_use(k, PIPE)                    # Entwässerung mit Gestänge
		for z: float in [z0 + 0.12, z1 - 0.12]:
			_bar(k, put.call(c - Vector2(0, 0.32), z), put.call(c - Vector2(0, 0.42), z), 0.022, 10)
			_pipe(k, [put.call(c - Vector2(0, 0.40), z), put.call(c - Vector2(-s * 0.06, 0.45), z), put.call(c - Vector2(-s * 0.16, 0.45), z - 0.06)], 0.014, 8, 0.04)
		_bar(k, put.call(c - Vector2(0, 0.38), z0 + 0.10), put.call(c - Vector2(0, 0.38), z1 + 0.05), 0.010, 8)


## Gleitbahnen, Träger der Schwinge, Steuerwelle: alles, was am Gestänge fest steht
static func _motion(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 0.99
		_use(k, STEEL, 0.5)
		for y: float in [-0.146, 0.146]:
			k.box(Vector3(x, HEAD_Y + y, -1.44), Vector3(0.095, 0.040, 0.94), Basis(), 0.006)
			for z: float in [-1.86, -1.02]:
				_nut(k, Vector3(x, HEAD_Y + y + signf(y) * 0.020, z), Vector3(0, signf(y), 0), 0.018)
		_use(k, CAST, 0.3)               # Träger der Gleitbahn
		k.box(Vector3(x, HEAD_Y, -0.965), Vector3(0.10, 0.40, 0.045), Basis(), 0.010)
		k.box(Vector3(s * 0.86, 1.05, -0.965), Vector3(0.62, 0.22, 0.045), Basis(), 0.010)
		k.box(Vector3(s * 1.05, 0.93, -0.965), Vector3(0.10, 0.26, 0.05), Basis(Vector3.BACK, s * 0.2), 0.010)
		# Bock der Schwinge am Rahmen und unter dem Umlauf
		for e: float in [1.045, 1.225]:
			k.box(Vector3(s * e, LINK.y + 0.13, LINK.x), Vector3(0.030, 0.34, 0.16), Basis(), 0.010)
			_turn(k, Vector3(s * e, LINK.y, LINK.x), Vector3(s, 0, 0), [Vector2(0.058, -0.022), Vector2(0.058, 0.022), Vector2(0.048, 0.030), Vector2(0, 0.030)], 20)
		k.box(Vector3(s * 0.98, 1.38, LINK.x), Vector3(0.70, 0.050, 0.20), Basis(), 0.010)
		_nut(k, Vector3(s * 1.255, LINK.y, LINK.x), Vector3(s, 0, 0), 0.024)
		_use(k, STEEL, 0.4)              # Schieberstange, Schubstange zur Schwinge
		_bar(k, Vector3(s * 1.06, 1.17, -1.86), Vector3(s * 1.06, 1.17, -1.52), 0.021, 14)
		k.box(Vector3(s * 1.085, 1.215, -1.14), Vector3(0.026, 0.046, 1.00), Basis(Vector3.RIGHT, -0.055), 0.006)
		_use(k, CAST)
		k.box(Vector3(s * 1.10, 1.345, -0.30), Vector3(0.045, 0.24, 0.055), Basis(Vector3.RIGHT, 0.5), 0.010)      # Hebel der Steuerwelle
		_bar(k, Vector3(0, 1.42, -0.24), Vector3(s * 1.16, 1.42, -0.24), 0.034, 16)
		_use(k, STEEL, 0.2)
		_bar(k, Vector3(s * 1.16, 1.40, -0.22), Vector3(s * 1.16, 1.36, 1.55), 0.017, 10)


## Kessel: matte Rauchkammer, dahinter der glänzende Mantel mit Messingbändern
static func _boiler(k: MeshKit) -> void:
	var c := Vector3(0, AXIS, 0)
	_use(k, CAST)
	_turn(k, c + Vector3(0, 0, -3.52), Vector3.BACK, [Vector2(0.735, 0.0), Vector2(0.735, 1.48)], 96)
	for z: float in [-3.40, -2.14]:
		for i in 60:
			var a := TAU * (i + 0.5) / 60.0
			_rivet(k, c + Vector3(cos(a) * 0.734, sin(a) * 0.734, z), Vector3(cos(a), sin(a), 0), 0.012)
	for s: float in [-1.0, 1.0]:         # Längsnaht mit doppelter Nietreihe
		for a: float in [0.60, 0.68]:
			for i in 15:
				_rivet(k, c + Vector3(cos(a) * s * 0.734, sin(a) * 0.734, -3.30 + i * 0.076), Vector3(cos(a) * s, sin(a), 0), 0.011)
	_use(k, GREEN)
	for q: Array in [[-2.06, -1.02, 0.772], [-1.02, 0.02, 0.774], [0.02, 0.90, 0.772], [0.90, 1.40, 0.774]]:      # Schüsse des Mantels
		_turn(k, c + Vector3(0, 0, q[0]), Vector3.BACK, [Vector2(q[2] - 0.006, 0.0), Vector2(q[2], 0.004), Vector2(q[2], q[1] - q[0] - 0.004), Vector2(q[2] - 0.006, q[1] - q[0])], 128)
	_turn(k, c + Vector3(0, 0, -2.075), Vector3.BACK, [Vector2(0.730, -0.012), Vector2(0.776, -0.008), Vector2(0.786, 0.0), Vector2(0.786, 0.050), Vector2(0.776, 0.056), Vector2(0.768, 0.056)], 128)
	_use(k, BRASS)
	for z: float in [-1.02, 0.02, 0.90]:
		_turn(k, c + Vector3(0, 0, z), Vector3.BACK, [Vector2(0.770, -0.036), Vector2(0.780, -0.033), Vector2(0.780, 0.033), Vector2(0.770, 0.036)], 128)
		for s: float in [-1.0, 1.0]:     # Spannschloss unten
			k.box(c + Vector3(s * 0.40, -0.675, z), Vector3(0.05, 0.03, 0.06), Basis(Vector3.BACK, s * 0.52), 0.006)
	_use(k, BLACK)                       # Stehkessel zwischen den Rahmen
	k.box(Vector3(0, 1.30, 1.10), Vector3(1.06, 0.90, 1.30), Basis(), 0.05)
	for s: float in [-1.0, 1.0]:
		for y: float in [1.02, 1.16, 1.30]:
			_rivets(k, Vector3(s * 0.532, y, 0.55), Vector3(s * 0.532, y, 1.65), Vector3(s, 0, 0), 0.11, 0.014)
	# Umlauf mit Winkel und Stützen
	for s: float in [-1.0, 1.0]:
		_use(k, PIPE)
		k.box(Vector3(s * 1.10, 1.555, -1.10), Vector3(0.52, 0.026, 3.30), Basis(), 0.006)
		_use(k, BLACK)
		k.box(Vector3(s * 1.352, 1.520, -1.10), Vector3(0.022, 0.095, 3.30), Basis(), 0.005)
		k.box(Vector3(s * 1.12, 1.40, -2.72), Vector3(0.46, 0.27, 0.040), Basis(), 0.008)      # Kasten vorn am Umlauf
		k.box(Vector3(s * 1.12, 1.255, -2.60), Vector3(0.50, 0.022, 0.30), Basis(), 0.005)
		for i in 6:
			var z := -2.45 + i * 0.56
			k.box(Vector3(s * 0.97, 1.50, z), Vector3(0.62, 0.075, 0.030), Basis(), 0.006)
			k.box(Vector3(s * 0.86, 1.39, z), Vector3(0.42, 0.040, 0.026), Basis(Vector3.BACK, s * 0.62), 0.005)
			_rivet(k, Vector3(s * 1.363, 1.52, z), Vector3(s, 0, 0), 0.014)


## Vorn: Stirnring mit Vorreibern, gewölbte Tür mit Bändern, Nummernschild, umlaufende Stange, Scheinwerfer
static func _front(k: MeshKit) -> void:
	var c := Vector3(0, AXIS, -3.52)
	var f := Vector3.FORWARD
	_use(k, CAST)
	_turn(k, c, f, [Vector2(0.735, -0.02), Vector2(0.748, -0.014), Vector2(0.748, 0.030), Vector2(0.738, 0.040), Vector2(0.628, 0.042), Vector2(0.618, 0.058), Vector2(0.606, 0.066), Vector2(0.56, 0.074), Vector2(0.45, 0.092), Vector2(0.30, 0.108), Vector2(0.15, 0.116), Vector2(0, 0.118)], 96)
	for i in 20:                         # Vorreiber: Bügel mit Stehbolzen und Mutter
		var a := TAU * (i + 0.5) / 20.0
		var d := Vector3(cos(a), sin(a), 0)
		var b := Basis(d.cross(Vector3.BACK), d, Vector3.BACK)
		k.box(c + d * 0.645 + f * 0.078, Vector3(0.046, 0.115, 0.030), b, 0.009)
		k.box(c + d * 0.694 + f * 0.056, Vector3(0.040, 0.026, 0.034), b, 0.006)
		_bar(k, c + d * 0.655 + f * 0.05, c + d * 0.655 + f * 0.128, 0.012, 8)
		_nut(k, c + d * 0.655 + f * 0.093, f, 0.024)
	for i in 40:
		var a := TAU * i / 40.0
		_rivet(k, c + Vector3(cos(a), sin(a), 0) * 0.722 + f * 0.040, f, 0.011)
	for y: float in [-0.20, 0.20]:       # Türbänder mit Scharnier
		k.box(c + Vector3(-0.36, y, -0.100), Vector3(0.52, 0.060, 0.022), Basis(Vector3.UP, -0.09), 0.008)
		_bar(k, c + Vector3(-0.640, y - 0.065, -0.100), c + Vector3(-0.640, y + 0.065, -0.100), 0.030, 16)
		for x: float in [-0.52, -0.38, -0.22]:
			_nut(k, c + Vector3(x, y, -0.108 - (0.55 + x) * 0.05), f, 0.015)
	var was := k.tone                    # rundes Nummernschild
	_use(k, CAST)
	_turn(k, c + f * 0.112, f, [Vector2(0.195, -0.01), Vector2(0.195, 0.022), Vector2(0.188, 0.028), Vector2(0.182, 0.028)], 48)
	_use(k, SHEET)
	var t: Rect2 = RECTS.number
	for i in 48:
		var p := Vector2(cos(TAU * i / 48.0), sin(TAU * i / 48.0))
		var q := Vector2(cos(TAU * (i + 1) / 48.0), sin(TAU * (i + 1) / 48.0))
		var uv := func(w: Vector2) -> Vector2: return (t.position + t.size * (Vector2(0.5, 0.5) + Vector2(-w.x, -w.y) * 0.485)) / PIXELS
		var m := c + f * 0.138
		k.tri(m, m + Vector3(p.x, p.y, 0) * 0.186, m + Vector3(q.x, q.y, 0) * 0.186, f, f, f, uv.call(Vector2.ZERO), uv.call(p), uv.call(q))
	k.tone = was
	_use(k, PIPE)                        # Stange, die unten um die Tür läuft
	var arc := PackedVector3Array()
	for i in 41:
		var a := lerpf(-PI - 0.12, 0.12, i / 40.0)
		arc.append(c + Vector3(cos(a), sin(a), 0) * 0.565 + f * 0.165)
	k.tube(arc, 0.015, 12)
	for a: float in [-PI - 0.10, -PI * 0.75, -PI * 0.5, -PI * 0.25, 0.10]:
		var d := Vector3(cos(a), sin(a), 0)
		_bar(k, c + d * 0.565 + f * 0.07, c + d * 0.565 + f * 0.175, 0.012, 8)
	# Fabrikschilder seitlich an der Rauchkammer
	for s: float in [-1.0, 1.0]:
		var d := Vector3(s * cos(0.20), sin(0.20), 0)
		var up := Vector3(-s * sin(0.20), cos(0.20), 0)
		_sheet(k, "works", Vector3(0, AXIS, -2.38) + d * 0.752, Vector3(0, 0, -s * 0.125), up * 0.082)
		_use(k, BRASS)
		k.box(Vector3(0, AXIS, -2.38) + d * 0.742, Vector3(0.014, 0.178, 0.266), Basis(d, up, d.cross(up)), 0.004)
	# Scheinwerfer auf seiner Konsole
	_use(k, CAST)
	k.box(Vector3(0, AXIS + 0.745, -3.46), Vector3(0.62, 0.11, 0.42), Basis(), 0.014)
	k.box(Vector3(0, AXIS + 0.812, -3.50), Vector3(0.70, 0.030, 0.52), Basis(), 0.008)
	_use(k, GREEN)
	_turn(k, LAMP, Vector3.BACK, [Vector2(0.235, -0.03), Vector2(0.250, -0.022), Vector2(0.250, 0.030), Vector2(0.238, 0.040), Vector2(0.235, 0.30), Vector2(0.215, 0.355), Vector2(0.150, 0.400), Vector2(0.060, 0.420), Vector2(0, 0.422)], 56)
	for z: float in [0.12, 0.27]:
		_turn(k, LAMP + Vector3(0, 0, z), Vector3.BACK, [Vector2(0.234, -0.012), Vector2(0.242, -0.009), Vector2(0.242, 0.009), Vector2(0.234, 0.012)], 56)
	_turn(k, LAMP, f, [Vector2(0.236, 0.028), Vector2(0.224, 0.020), Vector2(0.212, 0.0), Vector2(0.200, -0.01)], 56)
	_use(k, LENS)
	_turn(k, LAMP, f, [Vector2(0.214, 0.000), Vector2(0.150, 0.012), Vector2(0.07, 0.018), Vector2(0, 0.019)], 48)
	_use(k, GREEN)                       # Blende über der Scheibe
	for i in 22:
		var a0 := lerpf(0.28, PI - 0.28, i / 22.0)
		var a1 := lerpf(0.28, PI - 0.28, (i + 1) / 22.0)
		var p := Vector3(cos(a0), sin(a0), 0)
		var q := Vector3(cos(a1), sin(a1), 0)
		var l0 := 0.05 + 0.16 * sin((a0 - 0.28) / (PI - 0.56) * PI)
		var l1 := 0.05 + 0.16 * sin((a1 - 0.28) / (PI - 0.56) * PI)
		for e: Array in [[0.246, 1.0], [0.240, -1.0]]:
			k.quads(LAMP + p * e[0] + f * 0.01, LAMP + q * e[0] + f * 0.01, LAMP + q * e[0] + f * (0.02 + l1), LAMP + p * e[0] + f * (0.02 + l0), p * e[1], q * e[1], q * e[1], p * e[1])
		k.quad(LAMP + p * 0.246 + f * (0.02 + l0), LAMP + q * 0.246 + f * (0.02 + l1), LAMP + q * 0.240 + f * (0.02 + l1), LAMP + p * 0.240 + f * (0.02 + l0), f)
	for s: float in [-1.0, 1.0]:         # Nummernkästen seitlich
		_use(k, GREEN)
		k.box(LAMP + Vector3(s * 0.255, -0.01, 0.17), Vector3(0.10, 0.19, 0.22), Basis(), 0.010)
		_use(k, PIPE)
		_frame(k, LAMP + Vector3(s * 0.306, -0.01, 0.17), Vector3(0, 0, 0.088), Vector3(0, 0.074, 0), Vector3(s, 0, 0), 0.016, 0.012)
		_use(k, LENS)
		k.box(LAMP + Vector3(s * 0.304, -0.01, 0.17), Vector3(0.006, 0.142, 0.17), Basis(), 0.002)
		_use(k, BRASS)
		_bar(k, LAMP + Vector3(s * 0.30, -0.01, 0.275), LAMP + Vector3(s * 0.33, -0.01, 0.275), 0.010, 8)
	_use(k, CAST)
	k.box(LAMP + Vector3(0, -0.245, 0.14), Vector3(0.26, 0.05, 0.30), Basis(), 0.010)


static func _stack(k: MeshKit) -> void:
	var c := Vector3(0, 0, STACK.z)
	_use(k, CAST)                        # Sattel auf der Rauchkammer
	for i in 40:
		for j in 5:
			var at := func(p: int, q: int) -> Array:
				var a := TAU * p / 40.0
				var u := q / 5.0
				var r := lerpf(0.36, 0.235, 1.0 - pow(1.0 - u, 2.2))
				var x := cos(a) * r
				var low := AXIS + sqrt(0.742 * 0.742 - x * x)
				return [c + Vector3(x, lerpf(low, 2.90, u * u), sin(a) * r), Vector3(cos(a) * (0.35 + u), 1.1 - u, sin(a) * (0.35 + u)).normalized()]
			var p0: Array = at.call(i, j)
			var p1: Array = at.call(i + 1, j)
			var p2: Array = at.call(i + 1, j + 1)
			var p3: Array = at.call(i, j + 1)
			k.quads(p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])
	_lathe(k, c, [Vector2(0.235, 2.88), Vector2(0.262, 2.89), Vector2(0.262, 2.93), Vector2(0.235, 2.94)], 48)
	_lathe(k, c, [Vector2(0.235, 2.96), Vector2(0.262, 2.97), Vector2(0.262, 3.01), Vector2(0.240, 3.02)], 48)
	for i in 10:
		var a := TAU * i / 10.0
		_nut(k, c + Vector3(cos(a) * 0.248, 2.93, sin(a) * 0.248), Vector3.UP, 0.014)
	_use(k, GREEN)                       # Trichter, oben der flache Kegel
	_lathe(k, c, [Vector2(0.240, 3.015), Vector2(0.246, 3.06), Vector2(0.862, 4.005)], 128)
	_use(k, BLACK)
	_lathe(k, c, [Vector2(0.858, 3.995), Vector2(0.880, 4.000), Vector2(0.884, 4.010), Vector2(0.884, 4.062), Vector2(0.878, 4.072), Vector2(0.856, 4.078)], 128)
	_use(k, PIPE)
	_lathe(k, c, [Vector2(0.860, 4.074), Vector2(0.470, 4.420), Vector2(0.462, 4.432)], 128)
	_use(k, BLACK)
	for i in 36:
		var a := TAU * i / 36.0
		_rivet(k, c + Vector3(cos(a) * 0.884, 4.036, sin(a) * 0.884), Vector3(cos(a), 0, sin(a)), 0.011)
	for i in 6:                          # überlappende Blechnähte
		var a := TAU * (i + 0.37) / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		_use(k, GREEN)
		_rivets(k, c + d * 0.300 + Vector3(0, 3.135, 0), c + d * 0.825 + Vector3(0, 3.940, 0), d * 0.84 + Vector3.DOWN * 0.54, 0.085, 0.008)
		_use(k, PIPE)
		_rivets(k, c + d * 0.835 + Vector3(0, 4.098, 0), c + d * 0.500 + Vector3(0, 4.395, 0), d * 0.66 + Vector3.UP * 0.75, 0.07, 0.008)
	_use(k, RUST)                        # rostiger Rand, leicht verbeult
	var rim: Array[Vector2] = [Vector2(0.455, 4.405), Vector2(0.478, 4.420), Vector2(0.486, 4.445), Vector2(0.484, 4.505), Vector2(0.470, 4.522), Vector2(0.440, 4.522), Vector2(0.428, 4.505), Vector2(0.424, 4.38), Vector2(0.300, 4.20)]
	var dent := func(i: int, j: int) -> Vector3:
		var a := TAU * i / 72.0
		var w := 1.0 + 0.010 * sin(a * 5.0 + 1.0) + 0.007 * sin(a * 11.0)
		return c + Vector3(cos(a) * rim[j].x * w, rim[j].y + 0.007 * sin(a * 3.0 + 2.0) + 0.004 * sin(a * 9.0), sin(a) * rim[j].x * w)
	for i in 72:
		for j in rim.size() - 1:
			var n := func(p: int, q: int) -> Vector3:
				var t := rim[mini(q + 1, rim.size() - 1)] - rim[maxi(q - 1, 0)]
				var a := TAU * p / 72.0
				return Vector3(cos(a) * t.y, -t.x, sin(a) * t.y).normalized()
			k.quads(dent.call(i, j), dent.call(i + 1, j), dent.call(i + 1, j + 1), dent.call(i, j + 1), n.call(i, j), n.call(i + 1, j), n.call(i + 1, j + 1), n.call(i, j + 1))
	_use(k, CAST)
	_lathe(k, c, [Vector2(0.43, 4.30), Vector2(0, 4.30)], 32)
	_use(k, STEEL)                       # Abspannstange zum Dampfdom
	_bar(k, Vector3(0.0, 4.48, -2.34), Vector3(0.12, 3.17, -0.42), 0.013, 10)
	_use(k, CAST)
	k.box(Vector3(0, 4.47, -2.325), Vector3(0.05, 0.08, 0.07), Basis(), 0.010)


## Sattel eines Doms: folgt dem Kessel
static func _saddle(k: MeshKit, z: float, r: float, y: float) -> void:
	for i in 48:
		for j in 6:
			var at := func(p: int, q: int) -> Array:
				var a := TAU * p / 48.0
				var u := q / 6.0
				var w := r + 0.10 * pow(1.0 - u, 2.4)
				var x := cos(a) * w
				var low := AXIS + sqrt(0.776 * 0.776 - x * x) - 0.004
				return [Vector3(x, lerpf(low, y, u), z + sin(a) * w), Vector3(cos(a) * (0.2 + u), 1.05 - u, sin(a) * (0.2 + u)).normalized()]
			var p0: Array = at.call(i, j)
			var p1: Array = at.call(i + 1, j)
			var p2: Array = at.call(i + 1, j + 1)
			var p3: Array = at.call(i, j + 1)
			k.quads(p0[0], p1[0], p2[0], p3[0], p0[1], p1[1], p2[1], p3[1])


static func _domes(k: MeshKit) -> void:
	for q: Array in [[-1.52, 0.345], [0.50, 0.325]]:      # Sanddome: schwarz, roter Gürtel, schwarze Haube
		var c := Vector3(0, 0, q[0])
		var r: float = q[1]
		_use(k, GREEN)
		_saddle(k, q[0], r, 2.86)
		_lathe(k, c, [Vector2(r, 2.86), Vector2(r + 0.014, 2.862), Vector2(r + 0.014, 2.892), Vector2(r, 2.896)], 72)
		_use(k, RED)
		_lathe(k, c, [Vector2(r, 2.895), Vector2(r, 3.135)], 72)
		_use(k, GREEN)
		_lathe(k, c, [Vector2(r, 3.130), Vector2(r + 0.012, 3.134), Vector2(r + 0.012, 3.158), Vector2(r, 3.164), Vector2(r * 0.985, 3.215), Vector2(r * 0.92, 3.275), Vector2(r * 0.79, 3.330), Vector2(r * 0.60, 3.366), Vector2(r * 0.46, 3.376), Vector2(r * 0.46, 3.392), Vector2(r * 0.44, 3.430), Vector2(r * 0.34, 3.444), Vector2(0, 3.450)], 72)
		_use(k, CAST)
		for s: float in [-1.0, 1.0]:     # Sandschieber und Rohr am Kessel herunter
			k.box(c + Vector3(s * (r - 0.01), 2.89, 0), Vector3(0.09, 0.085, 0.12), Basis(), 0.012)
			_nut(k, c + Vector3(s * (r + 0.03), 2.89, 0), Vector3(s, 0, 0), 0.020)
			_use(k, PIPE)
			_pipe(k, _round([[0.62, 0.0], [0.90, -0.05], [1.20, -0.12], [1.55, -0.10], [1.95, 0.0]], s, q[0], 0.800), 0.020, 12, 0.10)
			_use(k, CAST)
	# Dampfdom in der Mitte: rostiger Deckel mit Bolzenkranz
	var c := Vector3(0, 0, -0.42)
	_use(k, GREEN)
	_saddle(k, -0.42, 0.40, 2.90)
	_lathe(k, c, [Vector2(0.40, 2.90), Vector2(0.412, 2.905), Vector2(0.412, 2.93), Vector2(0.385, 2.945)], 72)
	_use(k, RUST)
	_lathe(k, c, [Vector2(0.372, 2.940), Vector2(0.372, 3.060), Vector2(0.366, 3.110), Vector2(0.340, 3.142), Vector2(0.310, 3.150), Vector2(0.310, 3.180), Vector2(0.300, 3.188), Vector2(0, 3.194)], 72)
	for i in 18:
		var a := TAU * i / 18.0
		_nut(k, c + Vector3(cos(a) * 0.278, 3.188, sin(a) * 0.278), Vector3.UP, 0.018)
	_use(k, BRASS)                       # Sicherheitsventile und Pfeife auf dem Dampfdom
	for x: float in [-0.11, 0.11]:
		_lathe(k, c + Vector3(x, 3.19, 0.05), [Vector2(0.050, 0), Vector2(0.050, 0.02), Vector2(0.034, 0.03), Vector2(0.034, 0.085), Vector2(0.050, 0.095), Vector2(0.050, 0.150), Vector2(0.036, 0.172), Vector2(0.014, 0.178), Vector2(0.012, 0.21), Vector2(0, 0.212)], 20)
	_lathe(k, c + Vector3(0.02, 3.19, -0.13), [Vector2(0.024, 0), Vector2(0.024, 0.05), Vector2(0.046, 0.06), Vector2(0.050, 0.082), Vector2(0.013, 0.084), Vector2(0.013, 0.096), Vector2(0.044, 0.099), Vector2(0.046, 0.235), Vector2(0.036, 0.256), Vector2(0.012, 0.264), Vector2(0.012, 0.284), Vector2(0, 0.286)], 22)
	# Glocke im roten Bügel zwischen den Domen
	var b := Vector3(0, 0, -0.985)
	_use(k, RED)
	k.box(b + Vector3(0, 2.80, 0), Vector3(0.40, 0.05, 0.16), Basis(), 0.012)
	for s: float in [-1.0, 1.0]:
		_pipe(k, [b + Vector3(s * 0.17, 2.80, 0), b + Vector3(s * 0.26, 2.90, 0), b + Vector3(s * 0.255, 3.14, 0), b + Vector3(s * 0.19, 3.21, 0)], 0.026, 14, 0.09)
		_turn(k, b + Vector3(s * 0.19, 3.21, 0), Vector3(s, 0, 0), [Vector2(0, -0.035), Vector2(0.042, -0.030), Vector2(0.042, 0.030), Vector2(0, 0.040)], 18)
	_bar(k, b + Vector3(-0.20, 3.21, 0), b + Vector3(0.20, 3.21, 0), 0.024, 14)
	_lathe(k, b, [Vector2(0.05, 3.17), Vector2(0.05, 3.25), Vector2(0.03, 3.275), Vector2(0, 3.28)], 18)
	_pipe(k, [b + Vector3(0.23, 3.21, 0), b + Vector3(0.30, 3.21, 0.02), b + Vector3(0.30, 3.33, 0.06)], 0.016, 10, 0.05)
	_use(k, BRASS)
	_lathe(k, b, [Vector2(0.0, 3.180), Vector2(0.055, 3.178), Vector2(0.090, 3.160), Vector2(0.103, 3.125), Vector2(0.108, 3.050), Vector2(0.118, 2.985), Vector2(0.142, 2.935), Vector2(0.168, 2.905), Vector2(0.170, 2.893), Vector2(0.150, 2.893), Vector2(0.120, 2.95), Vector2(0.095, 3.05), Vector2(0, 3.12)], 48)
	_use(k, CAST)
	_lathe(k, b, [Vector2(0, 2.850), Vector2(0.026, 2.860), Vector2(0.030, 2.880), Vector2(0.012, 2.905), Vector2(0.010, 3.05)], 14)
	_use(k, STEEL)                       # Leinen zum Führerhaus
	for q: Array in [[Vector3(0.30, 3.33, -0.925), Vector3(0.52, 3.02, 1.38), 0.16], [Vector3(0.02, 3.44, -0.55), Vector3(-0.30, 3.05, 1.38), 0.12]]:
		var line := PackedVector3Array()
		for i in 21:
			var u := i / 20.0
			line.append((q[0] as Vector3).lerp(q[1], u) - Vector3(0, sin(u * PI) * q[2], 0))
		k.tube(line, 0.006, 6)


## Punkte um den Kessel: [Winkel vom Scheitel, Versatz in z]
static func _round(list: Array, s: float, z: float, r: float) -> Array:
	return list.map(func(q: Array) -> Vector3: return Vector3(s * sin(q[0]) * r, AXIS + cos(q[0]) * r, z + q[1]))


## Handläufe, Rohre, Ventile, Luftpumpe
static func _piping(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var a := 0.86                    # Handlauf auf Stützen, vorn um die Rauchkammer nach unten gebogen
		var d := Vector3(s * sin(a), cos(a), 0)
		var c := Vector3(0, AXIS, 0)
		_use(k, PIPE)
		_pipe(k, [c + d * 0.90 + Vector3(0, 0, 1.36), c + d * 0.90 + Vector3(0, 0, -3.28), c + Vector3(s * sin(1.25), cos(1.25), 0) * 0.86 + Vector3(0, 0, -3.36), c + Vector3(s * sin(1.42), cos(1.42), 0) * 0.74 + Vector3(0, 0, -3.36)], 0.021, 14, 0.13)
		for z: float in [-3.05, -2.25, -1.42, -0.62, 0.18, 0.98]:
			_bar(k, c + d * 0.73 + Vector3(0, 0, z + 0.05), c + d * 0.90 + Vector3(0, 0, z), 0.015, 10)
			_turn(k, c + d * 0.90 + Vector3(0, 0, z - 0.034), Vector3.BACK, [Vector2(0.021, 0), Vector2(0.032, 0.012), Vector2(0.032, 0.056), Vector2(0.021, 0.068)], 14)
			_flange(k, c + d * 0.772 + Vector3(0, 0, z + 0.038), d, 0.038, 0.012, 0)
		# Speiseleitung mit Rückschlagventil in Kesselmitte
		_use(k, PIPE)
		var y := func(w: float, r: float, z: float) -> Vector3: return c + Vector3(s * sin(w) * r, cos(w) * r, z)
		_pipe(k, [y.call(1.62, 0.88, -1.02), y.call(1.62, 0.88, 0.34), y.call(1.36, 0.88, 0.44), y.call(0.98, 0.86, 0.46), y.call(0.98, 0.86, 1.38)], 0.026, 14, 0.12)
		_valve(k, y.call(1.62, 0.885, -1.10), Vector3(0, 0, 1), Vector3(0, 1, 0), 1.35)
		_use(k, BRASS)
		_turn(k, y.call(1.62, 0.76, -1.30), Vector3(s, 0, 0), [Vector2(0.085, 0), Vector2(0.085, 0.025), Vector2(0.050, 0.035), Vector2(0.050, 0.10), Vector2(0.066, 0.11), Vector2(0.066, 0.16), Vector2(0.040, 0.18), Vector2(0, 0.182)], 24)
		_bar(k, y.call(1.62, 0.885, -1.30), y.call(1.62, 0.885, -1.16), 0.034, 16)
		_valve(k, y.call(1.86, 0.82, -0.78), Vector3(0, 0, 1), Vector3(s, 0.1, 0), 0.85)
		_use(k, PIPE)                    # dünne Leitungen, unruhig verlegt
		_pipe(k, [y.call(0.35, 0.80, 1.38), y.call(0.42, 0.80, 0.98), y.call(1.02, 0.83, 0.86), y.call(1.24, 0.83, 0.70), y.call(1.58, 0.84, 0.72)], 0.017, 10, 0.10)
		_pipe(k, [y.call(0.52, 0.80, 1.38), y.call(0.60, 0.80, 0.86), y.call(1.10, 0.82, 0.70), y.call(2.05, 0.83, 0.62), y.call(2.25, 0.92, 0.60)], 0.013, 10, 0.12)
		_use(k, COPPER)
		_pipe(k, [y.call(0.70, 0.79, 1.38), y.call(0.78, 0.79, 0.30), y.call(0.90, 0.79, -1.75), y.call(1.45, 0.80, -2.00), Vector3(s * 0.98, 1.60, -2.30), Vector3(s * 1.06, 1.42, -2.60)], 0.0095, 8, 0.12)
		_pipe(k, [y.call(1.18, 0.795, 0.60), y.call(1.18, 0.795, -0.30), y.call(1.75, 0.80, -0.42), y.call(2.10, 0.86, -0.42)], 0.0085, 8, 0.10)
		_use(k, PIPE)                    # Rohr auf dem Umlauf mit Schellen
		_bar(k, Vector3(s * 0.95, 1.625, -2.00), Vector3(s * 0.95, 1.625, 0.30), 0.037, 18)
		for z: float in [-1.9, -1.1, -0.3]:
			_turn(k, Vector3(s * 0.95, 1.625, z), Vector3.BACK, [Vector2(0.037, -0.030), Vector2(0.050, -0.026), Vector2(0.050, 0.026), Vector2(0.037, 0.030)], 18)
			k.box(Vector3(s * 0.95, 1.585, z), Vector3(0.12, 0.04, 0.04), Basis(), 0.006)
		_pipe(k, [Vector3(s * 0.95, 1.625, 0.30), Vector3(s * 0.95, 1.625, 0.46), Vector3(s * 1.04, 1.62, 0.52)], 0.030, 14, 0.05)
		# Luftpumpe: zwei Zylinder übereinander, dahinter der Schmierer
		var p := Vector3(s * 1.075, 0, 0.72)
		_use(k, BLACK)
		_lathe(k, p, [Vector2(0, 1.93), Vector2(0.12, 1.928), Vector2(0.168, 1.915), Vector2(0.168, 1.885), Vector2(0.150, 1.880), Vector2(0.150, 1.610), Vector2(0.168, 1.605), Vector2(0.168, 1.575), Vector2(0.075, 1.565)], 40)
		_use(k, CAST)
		_lathe(k, p, [Vector2(0.075, 1.57), Vector2(0.070, 1.44)], 24)
		_lathe(k, p, [Vector2(0.070, 1.445), Vector2(0.172, 1.440), Vector2(0.172, 1.410), Vector2(0.142, 1.402), Vector2(0.142, 1.15), Vector2(0.160, 1.145), Vector2(0.160, 1.115), Vector2(0.09, 1.10), Vector2(0, 1.10)], 40)
		for i in 7:                      # Kühlrippen
			_lathe(k, p, [Vector2(0.142, 1.178 + i * 0.030), Vector2(0.158, 1.182 + i * 0.030), Vector2(0.158, 1.190 + i * 0.030), Vector2(0.142, 1.194 + i * 0.030)], 40)
		for i in 10:
			var w := TAU * i / 10.0
			_nut(k, p + Vector3(cos(w) * 0.150, 1.914, sin(w) * 0.150), Vector3.UP, 0.014)
			_nut(k, p + Vector3(cos(w) * 0.155, 1.439, sin(w) * 0.155), Vector3.UP, 0.012)
		k.box(Vector3(s * 0.90, 1.72, 0.72), Vector3(0.22, 0.10, 0.22), Basis(), 0.014)
		_use(k, PIPE)
		_pipe(k, [p + Vector3(0, 1.92, 0), p + Vector3(0, 2.03, 0), y.call(1.30, 0.86, 0.80), y.call(0.86, 0.82, 0.98), y.call(0.84, 0.82, 1.38)], 0.030, 14, 0.09)
		_pipe(k, [p + Vector3(s * 0.12, 1.36, 0), p + Vector3(s * 0.22, 1.34, 0.02), p + Vector3(s * 0.20, 1.10, 0.18), Vector3(s * 1.10, 1.08, 1.42)], 0.024, 12, 0.08)
		_pipe(k, [p + Vector3(0, 1.10, -0.08), p + Vector3(0, 0.98, -0.10), Vector3(s * 0.90, 0.96, 0.30), Vector3(s * 0.80, 0.98, -0.10)], 0.021, 12, 0.08)
		_use(k, BRASS)                   # Waschluken
		for z: float in [-1.75, -0.20, 1.12]:
			var w := y.call(2.02, 0.765, z) as Vector3
			var o := (w - Vector3(0, AXIS, z)).normalized()
			_turn(k, w, o, [Vector2(0.050, 0), Vector2(0.050, 0.014), Vector2(0.028, 0.020), Vector2(0.028, 0.045), Vector2(0, 0.046)], 6)
		_use(k, CAST)                    # Turbogenerator auf der Rückseite, Halter der Stützen
		k.box(y.call(1.30, 0.765, -2.075), Vector3(0.05, 0.05, 0.07), Basis(), 0.010)
	_use(k, CAST)
	_turn(k, Vector3(-0.17, 2.93, 1.02), Vector3.RIGHT, [Vector2(0, 0), Vector2(0.10, 0.01), Vector2(0.115, 0.03), Vector2(0.115, 0.10), Vector2(0.080, 0.115), Vector2(0.080, 0.24), Vector2(0.095, 0.25), Vector2(0.095, 0.32), Vector2(0, 0.335)], 32)
	k.box(Vector3(0, 2.83, 1.02), Vector3(0.30, 0.06, 0.18), Basis(), 0.010)


## Rechteckiger Rahmen um ein Fenster, out zeigt aus der Fläche
static func _frame(k: MeshKit, at: Vector3, right: Vector3, up: Vector3, out: Vector3, wide: float, deep: float) -> void:
	var b := Basis(right.normalized(), up.normalized(), out.normalized())
	for s: float in [-1.0, 1.0]:
		k.box(at + up * s, Vector3(right.length() * 2.0 + wide, wide, deep), b, 0.005)
		k.box(at + right * s, Vector3(wide, up.length() * 2.0 - wide, deep), b, 0.005)


## Führerhaus: schwarzes Blech, rote Fensterrahmen, gewölbtes Dach, dahinter der Kohlenkasten
static func _cab(k: MeshKit) -> void:
	var f := 1.36
	var b := 2.56
	var mid := (f + b) * 0.5
	var w := 1.34
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		_use(k, GREEN)
		k.box(Vector3(s * w, 1.71, mid), Vector3(0.036, 0.99, b - f), Basis(), 0.006)
		_sheet(k, "cab", Vector3(s * (w + 0.019), 1.71, mid), Vector3(0, 0, -s * 0.596), Vector3(0, 0.488, 0))
		k.box(Vector3(s * w, 3.05, mid), Vector3(0.036, 0.22, b - f), Basis(), 0.006)
		for q: Array in [[f + 0.045, 0.09], [mid, 0.07], [b - 0.045, 0.09]]:
			k.box(Vector3(s * w, 2.575, q[0]), Vector3(0.036, 0.75, q[1]), Basis(), 0.006)
		_rivets(k, Vector3(s * (w + 0.018), 3.02, f + 0.05), Vector3(s * (w + 0.018), 3.02, b - 0.05), out, 0.075, 0.009)
		for z: float in [f + 0.03, b - 0.03]:
			_rivets(k, Vector3(s * (w + 0.018), 2.26, z), Vector3(s * (w + 0.018), 2.92, z), out, 0.075, 0.009)
		for q: Array in [[f + 0.09, mid - 0.035], [mid + 0.035, b - 0.09]]:      # Schiebefenster, das hintere halb offen
			var z: float = (q[0] + q[1]) * 0.5
			var half: float = (q[1] - q[0]) * 0.5
			_use(k, RED)
			_frame(k, Vector3(s * (w - 0.002), 2.575, z), Vector3(0, 0, half - 0.026), Vector3(0, 0.325, 0), out, 0.052, 0.050)
			if q[0] < mid - 0.1:
				k.box(Vector3(s * w, 2.575, z), Vector3(0.026, 0.62, 0.020), Basis(), 0.004)
				_use(k, GLASS)
				k.box(Vector3(s * (w - 0.004), 2.575, z), Vector3(0.006, 0.61, half * 2.0 - 0.07), Basis(), 0.001)
		_use(k, RED)                     # Armlehne
		k.box(Vector3(s * (w + 0.05), 2.225, mid + 0.30), Vector3(0.11, 0.034, 0.50), Basis(), 0.012)
		_use(k, PIPE)                    # Griffstangen und Leiter hinten
		for z: float in [b + 0.035, b + 0.36]:
			_pipe(k, [Vector3(s * w, 1.36, z), Vector3(s * (w + 0.075), 1.36, z), Vector3(s * (w + 0.075), 2.30 if z < b + 0.1 else 2.05, z), Vector3(s * w, 2.30 if z < b + 0.1 else 2.05, z)], 0.017, 12, 0.04)
		_use(k, BLACK)
		for y: float in [0.36, 0.72]:
			k.box(Vector3(s * 1.24, y, b + 0.20), Vector3(0.28, 0.024, 0.36), Basis(), 0.006)
			for i in 6:
				k.box(Vector3(s * 1.24, y + 0.014, b + 0.06 + i * 0.056), Vector3(0.24, 0.008, 0.014), Basis(), 0.002)
		for z: float in [b + 0.03, b + 0.37]:
			k.box(Vector3(s * 1.115, 0.76, z), Vector3(0.036, 0.86, 0.024), Basis(), 0.004)
		# Vorderwand: hohe rote Tür mit Scheibe, darüber ein kleines Fenster
		_use(k, GREEN)
		k.box(Vector3(s * 1.255, 2.19, f), Vector3(0.20, 1.95, 0.036), Basis(), 0.006)
		k.box(Vector3(s * 0.97, 1.36, f), Vector3(0.40, 0.28, 0.036), Basis(), 0.006)
		k.box(Vector3(s * 0.97, 3.075, f), Vector3(0.40, 0.30, 0.036), Basis(), 0.006)
		_use(k, RED)
		_frame(k, Vector3(s * 0.97, 2.215, f - 0.012), Vector3(0.158, 0, 0), Vector3(0, 0.685, 0), Vector3.FORWARD, 0.062, 0.046)
		k.box(Vector3(s * 0.97, 1.80, f - 0.008), Vector3(0.27, 0.50, 0.024), Basis(), 0.005)
		k.box(Vector3(s * 0.97, 2.075, f - 0.012), Vector3(0.28, 0.060, 0.044), Basis(), 0.006)
		_frame(k, Vector3(s * 0.97, 1.80, f - 0.020), Vector3(0.105, 0, 0), Vector3(0, 0.195, 0), Vector3.FORWARD, 0.020, 0.014)
		_use(k, GLASS)
		k.box(Vector3(s * 0.97, 2.48, f - 0.006), Vector3(0.27, 0.76, 0.006), Basis(), 0.001)
		_use(k, BRASS)
		_turn(k, Vector3(s * 0.85, 2.02, f - 0.03), Vector3.FORWARD, [Vector2(0.010, 0), Vector2(0.010, 0.03), Vector2(0.024, 0.036), Vector2(0.026, 0.054), Vector2(0, 0.062)], 14)
		_use(k, CAST)
		for y: float in [1.70, 2.15, 2.75]:
			_bar(k, Vector3(s * 1.135, y - 0.05, f - 0.032), Vector3(s * 1.135, y + 0.05, f - 0.032), 0.014, 8)
		_use(k, GREEN)                   # Kohlenkasten
		k.box(Vector3(s * 1.28, 1.69, 2.77), Vector3(0.036, 0.94, 0.44), Basis(), 0.006)
		_rivets(k, Vector3(s * 1.298, 1.30, 2.62), Vector3(s * 1.298, 1.30, 2.95), out, 0.075, 0.009)
		_rivets(k, Vector3(s * 1.298, 2.10, 2.62), Vector3(s * 1.298, 2.10, 2.95), out, 0.075, 0.009)
		_use(k, PIPE)
		k.tube(PackedVector3Array([Vector3(s * 1.28, 2.165, 2.57), Vector3(s * 1.28, 2.165, 2.99)]), 0.024, 12)
	_use(k, GREEN)
	k.box(Vector3(0, 3.06, f), Vector3(1.60, 0.42, 0.036), Basis(), 0.006)
	k.box(Vector3(0, 2.66, f), Vector3(1.20, 0.52, 0.034), Basis(), 0.005)
	for s: float in [-1.0, 1.0]:         # Zwickel neben dem Kessel
		k.box(Vector3(s * 0.70, 2.08, f + 0.006), Vector3(0.26, 1.75, 0.030), Basis(), 0.005)
		k.box(Vector3(s * 0.70, 2.86, f + 0.006), Vector3(0.30, 0.40, 0.030), Basis(), 0.005)
	_use(k, RED)
	for x: float in [-0.42, 0.42]:
		_frame(k, Vector3(x, 3.13, f - 0.014), Vector3(0.18, 0, 0), Vector3(0, 0.075, 0), Vector3.FORWARD, 0.036, 0.034)
		_use(k, GLASS)
		k.box(Vector3(x, 3.13, f - 0.020), Vector3(0.33, 0.12, 0.006), Basis(), 0.001)
		_use(k, RED)
	_use(k, GREEN)
	k.box(Vector3(0, 1.69, 2.985), Vector3(2.60, 0.94, 0.036), Basis(), 0.006)
	_sheet(k, "rear", Vector3(0, 1.69, 3.0045), Vector3(1.28, 0, 0), Vector3(0, 0.462, 0))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 1.24, 2.62, b), Vector3(0.22, 1.05, 0.036), Basis(), 0.006)
	_use(k, PIPE)
	k.tube(PackedVector3Array([Vector3(-1.30, 2.165, 2.985), Vector3(1.30, 2.165, 2.985)]), 0.024, 12)
	for i in 4:                          # Leiter an der Rückwand
		_pipe(k, [Vector3(-1.05, 1.34 + i * 0.24, 3.0), Vector3(-1.05, 1.34 + i * 0.24, 3.08), Vector3(-0.75, 1.34 + i * 0.24, 3.08), Vector3(-0.75, 1.34 + i * 0.24, 3.0)], 0.013, 10, 0.03)
	_use(k, GREEN)                       # Rücklicht
	_turn(k, Vector3(0.95, 2.30, 2.90), Vector3.BACK, [Vector2(0, -0.12), Vector2(0.09, -0.10), Vector2(0.115, -0.06), Vector2(0.115, 0.06), Vector2(0.125, 0.064), Vector2(0.125, 0.085), Vector2(0.100, 0.09), Vector2(0.095, 0.07)], 32)
	_use(k, LENS)
	_turn(k, Vector3(0.95, 2.30, 2.90), Vector3.BACK, [Vector2(0.097, 0.070), Vector2(0.05, 0.082), Vector2(0, 0.085)], 24)
	# Dach
	var r := 2.60
	var c := Vector3(0, 3.62 - r, mid + 0.02)
	var half := 0.575
	var deep := 0.74
	for i in 40:
		var a0 := lerpf(-half, half, i / 40.0)
		var a1 := lerpf(-half, half, (i + 1) / 40.0)
		var d := Vector3(sin(a0), cos(a0), 0)
		var e := Vector3(sin(a1), cos(a1), 0)
		var z := Vector3(0, 0, deep)
		_use(k, BLACK)
		k.quads(c + d * r - z, c + e * r - z, c + e * r + z, c + d * r + z, d, e, e, d)
		_use(k, RED)
		k.quads(c + d * (r - 0.036) - z, c + e * (r - 0.036) - z, c + e * (r - 0.036) + z, c + d * (r - 0.036) + z, -d, -e, -e, -d)
		for g: float in [-1.0, 1.0]:
			_use(k, RED)
			k.quad(c + d * r + z * g, c + e * r + z * g, c + e * (r - 0.036) + z * g, c + d * (r - 0.036) + z * g, Vector3(0, 0, g))
			_use(k, GREEN)               # Stirnblech unter dem Bogen
			var at: float = f + 0.0 if g < 0.0 else b
			var p := c + d * (r - 0.03)
			var q := c + e * (r - 0.03)
			if absf(p.x) < 1.35 and absf(q.x) < 1.35:
				for o: float in [-0.016, 0.016]:
					k.quad(Vector3(p.x, p.y, at + o), Vector3(q.x, q.y, at + o), Vector3(q.x, 3.12, at + o), Vector3(p.x, 3.12, at + o), Vector3(0, 0, signf(o)))
	for s: float in [-1.0, 1.0]:
		var edge := c + Vector3(sin(half) * s, cos(half), 0) * (r - 0.018)
		_use(k, RED)
		_bar(k, edge - Vector3(0, 0, deep), edge + Vector3(0, 0, deep), 0.026, 12)
		_use(k, BLACK)
		for z: float in [-0.70, -0.24, 0.24, 0.70]:
			var line := PackedVector3Array()
			for i in 13:
				var a := lerpf(0.02, half, i / 12.0) * s
				line.append(c + Vector3(sin(a), cos(a), 0) * (r + 0.002) + Vector3(0, 0, z))
			k.tube(line, 0.010, 8)
	k.box(Vector3(0, 3.66, mid), Vector3(0.70, 0.10, 0.52), Basis(), 0.014)       # Lüfter
	k.box(Vector3(0, 3.725, mid), Vector3(0.82, 0.022, 0.62), Basis(), 0.006)


static func _footplate(k: MeshKit) -> void:
	k.xf = Transform3D(Basis(), Vector3(0, 0.40, 0.42))
	_use(k, BLACK)
	k.box(Vector3(0, 1.35, 1.03), Vector3(1.02, 0.94, 0.09), Basis(), 0.03)
	_sheet(k, "backhead", Vector3(0, 1.35, 1.0765), Vector3(0.49, 0, 0), Vector3(0, 0.445, 0))
	_use(k, EMBER)
	k.box(Vector3(0, 1.165, 1.0745), Vector3(0.010, 0.21, 0.006), Basis(), 0.001)
	_sheet(k, "deck", Vector3(0, 0.852, 1.60), Vector3(1.28, 0, 0), Vector3(0, 0, -0.52), Rect2(0, 0, 1, 0.38))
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
	k.box(Vector3(0, 1.30, 2.13), Vector3(2.54, 0.94, 0.030), Basis(), 0.006)
	k.box(Vector3(0, 1.00, 2.085), Vector3(0.52, 0.34, 0.020), Basis(), 0.006)
	_use(k, COAL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var high := func(i: int, j: int) -> Vector3:
		var u := i / 26.0
		var v := j / 7.0
		var y := 1.58 + 0.36 * sin(PI * clampf(u, 0.02, 0.98)) * (0.55 + 0.45 * sin(v * PI)) + 0.035 * sin(i * 12.9 + j * 78.2) + 0.03 * sin(i * 3.1 - j * 5.3)
		return Vector3(lerpf(-1.25, 1.25, u), y + 0.04, lerpf(2.14, 2.555, v))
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
	k.xf = Transform3D()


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
		_use(k, BLACK)
		k.box(Vector3(0, 0.62, e * 3.005), Vector3(2.36, 0.30, 0.06), Basis(), 0.010)
		_rivets(k, Vector3(-1.10, 0.72, e * 3.036), Vector3(1.10, 0.72, e * 3.036), Vector3(0, 0, e), 0.11, 0.012)
		_coupler(k, e * 3.03, e, 0.62)
		_use(k, PIPE)
		_pipe(k, [Vector3(0.70, 0.84, e * 3.0), Vector3(0.70, 0.84, e * 3.10), Vector3(1.06, 0.84, e * 3.10), Vector3(1.06, 0.84, e * 3.0)], 0.013, 10, 0.03)
	return k
