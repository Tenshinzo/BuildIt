class_name Plan
extends RefCounted
## Der Bauplan, das Testhaus oder das Vogelhaus der Tutorial-Welt: eine reine Liste von Bauteilen, ohne Szene und ohne Spielstand.
## Die Nummer eines Bauteils ist sein Platz in der Liste. Spielstände und später das Netz
## verlassen sich darauf, also neue Teile nur mit neuer VERSION einbauen.

const VERSION := 11          ## 2: Glas wird erst eingesetzt, dann verschraubt. 3: schwere Teile dauern länger, manche haben zwei Schnitte. 4: Unterstand aus Stahl. 5: Empfangsgebäude, andere Schnitte am Bahnhof. 6: Stein wird nur noch schräg gesägt. 7: Innenausbau am Bahnhof. 8: schmalere Tore. 9: Straßenlaternen am Bahnhof. 10: Gleise 2 bis 4 und Bahnsteig 3. 11: Bretter und Stahlplatten auf dem Bahnhofsdach, Laternen geschweißt

const HAMMER := 0
const SAW := 1
const SCREW := 2
const PLACE := 3            ## eine Glasscheibe oder ein Stahlteil einsetzen, ohne Werkzeug
const WELD := 4             ## Nähte schweißen, mit dem Set, das neben dem eingesetzten Teil steht
const PANE := Vector3(0.75, 1.76, 0.02)      ## Maße einer Scheibe
const GIRDER := Vector3(2.60, 0.16, 0.12)    ## Maße eines Stahlträgers
const SHEET := Vector3(1.30, 1.30, 0.03)     ## Maße einer Stahlplatte

## Verwandte Baustoffe: Sie sehen anders aus, klingen und verhalten sich aber wie Eiche oder Stein.
const KIN := {&"walnut": &"oak", &"mahogany": &"oak", &"maple": &"oak", &"limestone": &"stone"}

const HOUSE := &"house"
const BIRDHOUSE := &"birdhouse"
const TEST := &"test"
const STATION := &"station"
const SITES: Array[StringName] = [HOUSE, STATION]          ## die Baustellen zur Auswahl, alle anderen Pläne sind Tutorial und Testwelt
const TEST_WORLD := "res://scripts/dev/test_world.gd"      ## fehlt in jedem Export, siehe export_presets.cfg

# Maße in Metern. Boden oben bei FLOOR, Mauerkrone bei STONE_TOP, Balkenlage bei PLATE.
const FLOOR := 0.30
const STONE_TOP := 1.50
const PLATE := 3.00
const HALF_X := 2.40          ## Mitte der Seitenwände
const HALF_Z := 2.90          ## Mitte der Giebelwände
const COURSE := 0.40
const PITCH := 0.663          ## Dachneigung, 38 Grad


## Ein Bauteil. "steps" sind die Arbeitsgänge nacheinander, "need" die Teile, die vorher fertig sein müssen.
class Part:
	var id: int
	var label: String
	var stage: int
	var shape: StringName
	var size: Vector3
	var xform: Transform3D
	var material: StringName
	var variant: int
	var steps: Array[Dictionary] = []      ## {act, pts}
	var need: PackedInt32Array = []
	var cuts: Array[Dictionary] = []       ## Sägelinien in lokalen Koordinaten, je Sägegang eine
	var was := 0.0                         ## Punkte vor Version 3, für alte Spielstände. 0 heißt unverändert
	var screws: Array[Transform3D] = []    ## Schraubenkopf zeigt nach +Y
	var seams: Array[Dictionary] = []      ## Schweißnähte {a, b, n}: Anfang, Ende und Normale in lokalen Koordinaten. Gegenüberliegende stehen nebeneinander
	var steps_at: Array[AABB] = []         ## Stufen, die fest am Teil hängen, in lokalen Koordinaten
	var plates: Array = []                 ## [Transform3D, Größe] der Beschläge
	var solid := true                      ## Spieler stößt dagegen
	var area := 0                          ## Bereich auf der Karte, siehe Plan.areas
	var high := -1                         ## 1: Robos brauchen Kletterfüße, 2: Schwebemodul, -1: nach der Höhe im Haus
	var prior := 0.0                       ## Punkte vor Version 5, wenn sich die Arbeitsgänge seitdem geändert haben
	var held := 0.0                        ## dasselbe für Version 6
	var last := 0.0                        ## dasselbe für Version 8
	var past := 0.0                        ## dasselbe für Version 11
	var since := 1                         ## Version, seit der es das Teil gibt
	var late := false                      ## Hologramm erst zeigen, wenn der Abschnitt dran ist
	var trim := &""                        ## Metall am Teil, siehe Shapes.trim. Leer: richtet sich nach der Form
	var shy := false                       ## Hologramm erst zeigen, wenn man an dem Teil arbeiten kann

	## Holz ist &"oak" und Stein &"stone", egal welche Sorte
	func kin() -> StringName:
		return KIN.get(material, material)

	func total() -> float:
		var sum := 0.0
		for s in steps:
			sum += s.pts
		return sum

	## Was hier eingesetzt wird: Site.GLASS, BEAM oder PLATE
	func piece() -> int:
		return Site.BEAM if shape in [&"girder", &"rails", &"roofrail"] else (Site.PLATE if shape in [&"sheet", &"ridgesheet"] else Site.GLASS)

	## Die Sägelinie zu diesem Arbeitsgang, leer wenn hier nicht gesägt wird
	func cut_of(step: int) -> Dictionary:
		if cuts.is_empty() or step < 0 or step >= steps.size() or steps[step].act != SAW:
			return {}
		var n := 0
		for i in step:
			n += int(steps[i].act == SAW)
		return cuts[mini(n, cuts.size() - 1)]


var kind: StringName
var stages: Array[String] = []
var areas: Array[String] = []              ## Räume oder Abschnitte, deren Fortschritt die Karte zeigt
var levels: Array = []                     ## Ebenen der Karte: {name, from, to} in Metern Höhe
var center := Vector3()                    ## Mitte der Baustelle
var parts: Array[Part] = []
## Lohn in diesem Projekt, 1.0 ist das Tempo des Hauses. Für ein etwa zehnmal so großes Bauwerk ist rund 0.15 vorgesehen.
var pay := 1.0
var wages: Array[float] = Site.PAY         ## Muttern pro Punkt je Abschnitt
var tracks: Array[float] = []             ## Gleise, die hinter der Baustelle schon fertig in die Ferne laufen (z im Levelplan)
var pads: Array[Vector4] = []              ## fertig betonierte Flächen, kleinste und größte Ecke in x und z
var gravel: Array[Vector4] = []            ## Kiesflächen, genauso
var title := "house"                       ## wie das Bauwerk in Texten heißt
# Das Gelände: Mitte und Radius der ebenen Fläche, dazu der festgetretene Bauplatz (Mitte und halbe Größe)
var middle := Vector2(0, 10)
var radius := 46.0
var spot := Vector4(0, 0, 3.0, 3.6)
var groups := {}                           ## Teile, die Station immer wieder zusammen abfragt
var _firsts := {}


## Die Testwelt gibt es nur beim Start aus dem Projektordner.
static func has_test_world() -> bool:
	return OS.has_feature("editor") and ResourceLoader.exists(TEST_WORLD)


## Ebenso die Seite "Developer Tools" im Menü
const DEV_TOOLS := "res://scripts/dev/dev_tools.gd"

static func has_dev_tools() -> bool:
	return OS.has_feature("editor") and ResourceLoader.exists(DEV_TOOLS)


func _init(what := HOUSE) -> void:
	kind = what
	if kind == TEST:
		title = "test block"
		spot = Vector4(7.5, 5.0, 11.0, 10.0)      # um den Block in der Mitte und die Teile rechts daneben
		load(TEST_WORLD).fill(self)
		return
	if kind == STATION:
		Station.fill(self)
		return
	if kind == HOUSE:
		pads = [Vector4(-4.7, -4.6, 4.7, 6.2), Vector4(4.7, 0.9, 9.6, 5.1)]
	levels = [{"name": "Ground floor", "from": -1.0, "to": PLATE + 0.25}, {"name": "Roof", "from": PLATE + 0.25, "to": 30.0}]
	if kind == BIRDHOUSE:
		stages = ["Stand", "Walls", "Roof"]
		center = Vector3(0, 0, 13.5)
		title = "birdhouse"
		spot = Vector4(center.x, center.z, 0.0, 0.0)
		_birdhouse()
		_areas_by_stage()
		return
	stages = ["Foundation & floor", "Walls", "Roof", "Window, door & table", "Steel carport"]
	_foundation()
	_walls()
	_roof()
	_interior()
	_carport()
	for p in parts:
		p.late = p.stage >= 3
	_areas_by_stage()


func _areas_by_stage() -> void:
	areas = stages
	for p in parts:
		p.area = p.stage


## Nummer des ersten Teils mit diesem Namen in diesem Abschnitt
func first(label: String, stage: int) -> int:
	var key := "%s%d" % [label, stage]
	if not _firsts.has(key):
		_firsts[key] = -1
		for p in parts:
			if p.label == label and p.stage == stage:
				_firsts[key] = p.id
				break
	return _firsts[key]


func total_points() -> float:
	var sum := 0.0
	for p in parts:
		sum += p.total()
	return sum


func _add(label: String, stage: int, shape: StringName, size: Vector3, at: Vector3, material: StringName, steps: Array, need: Array = [], basis := Basis()) -> Part:
	var p := Part.new()
	p.id = parts.size()
	p.label = label
	p.stage = stage
	p.shape = shape
	p.size = size
	p.xform = Transform3D(basis, at)
	p.material = material
	p.variant = p.id % 5
	for s in steps:
		p.steps.append({"act": s[0], "pts": float(s[1])})
	for n: Part in need:
		p.need.append(n.id)
	parts.append(p)
	return p


## Schwere Teile: mehr Arbeit je Gang, manche mit zwei Gängen fürs Setzen und Sägen. was: Punkte vor Version 3
static func _heavy(p: Part, steps: Array, was: float) -> void:
	p.steps.clear()
	for s: Array in steps:
		p.steps.append({"act": s[0], "pts": float(s[1])})
	p.was = was


## Sägen quer am Ende: das überstehende Stück fällt ab. dir: Achse und Seite in lokalen Koordinaten
func _cross_cut(p: Part, dir: Vector3, stub := 0.22) -> void:
	p.cuts.append({"mode": &"cross", "dir": dir, "stub": stub})


## Sägen längs an der Kante, für Dielen und Bretter. "face" ist die Seite, auf der die Linie liegt.
func _long_cut(p: Part, a: Vector3, b: Vector3, stub_dir: Vector3, face := Vector3.UP) -> void:
	p.cuts.append({"mode": &"long", "a": a, "b": b, "dir": stub_dir, "face": face})


## Eine Latte, die erst mit diesem Sägegang entsteht: die Linie läuft an ihr entlang. layer zählt die Lagen des Teils, siehe Shapes.
func _slat_cut(p: Part, layer: int, a: Vector3, b: Vector3, stub_dir: Vector3, face := Vector3.UP) -> void:
	_long_cut(p, a, b, stub_dir, face)
	p.cuts[-1].layer = layer


## Streben, die erst mit diesem Sägegang entstehen. Gesägt wird quer an jedem Ende aus ends: [Ort, Richtung der Strebe]
func _brace_cut(p: Part, layer: int, ends: Array) -> void:
	p.cuts.append({"mode": &"brace", "layer": layer, "ends": ends, "a": ends[0][0], "b": ends[-1][0], "dir": Vector3.DOWN, "face": Vector3.BACK})


## Eine Ecke schräg absägen: das Dreieck corner, corner + u, corner + v fällt auf ganzer Länge w weg.
## Die Linie a b liegt auf der Seite face, nur von dort kommt man an sie heran.
func _wedge_cut(p: Part, corner: Vector3, u: Vector3, v: Vector3, w: Vector3, a: Vector3, b: Vector3, face: Vector3) -> void:
	p.cuts.append({"mode": &"long", "a": a, "b": b, "dir": -(u + v).normalized(), "face": face, "waste": [corner, u, v, w]})


## Fase an einer Kante eines Quaders. face und other: die beiden Seiten, die sich dort treffen. deep: so weit reicht sie auf face und auf other
func _chamfer(p: Part, face: Vector3, other: Vector3, deep: Vector2) -> void:
	var h := p.size * 0.5
	var w := face.cross(other).abs() * p.size
	var corner := (face + other) * h
	var line := corner - other * deep.x + face * 0.001
	_wedge_cut(p, corner, -other * deep.x, -face * deep.y, w, line - w * 0.47, line + w * 0.47, face)


## Sägen im Bogen, für die Form "arch": der Schnitt folgt der gewölbten Oberkante
func _curve_cut(p: Part) -> void:
	var half := p.size.x * 0.5
	var x := half - 0.05                # etwas vor dem Rand, damit das Fadenkreuz den Anfang trifft
	var y := p.size.y * 0.5 * (1.0 - x * x / (half * half))
	var a := Vector3(-x, y, p.size.z * 0.5 + 0.001)
	p.cuts.append({"mode": &"curve", "a": a, "b": a * Vector3(-1, 1, 1), "rise": p.size.y * 0.5 - y, "dir": Vector3.UP})


static func _screw_at(pos: Vector3, normal: Vector3) -> Transform3D:
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.BACK).normalized()
	return Transform3D(Basis(side, normal, side.cross(normal)), pos)


## Eiserner Winkel mit Schrauben, liegt auf der Fläche mit der Normalen "normal"
func _bracket(p: Part, pos: Vector3, normal: Vector3, along: Vector3, length: float, count: int, width := 0.10) -> void:
	var side := along.cross(normal).normalized()
	p.plates.append([Transform3D(Basis(along, normal, side), pos + normal * 0.004), Vector3(length, 0.010, width)])
	for i in count:
		var t := (float(i) + 0.5) / count - 0.5
		p.screws.append(_screw_at(pos + along * t * length + normal * 0.011, normal))


func _foundation() -> void:
	var stones: Array[Part] = []
	var y := FLOOR * 0.5
	for s: float in [-1.0, 1.0]:
		for i in 7:
			stones.append(_add("Foundation stone", 0, &"stone", Vector3(0.55, 0.30, 0.90), Vector3(s * 2.475, y, -2.785 + i * 0.928), &"stone", [[HAMMER, 5]]))
			if i == 0 or i == 6:       # Ecksteine: erst setzen, dann die Ecke schräg absägen
				_heavy(stones[-1], [[HAMMER, 12], [SAW, 8]], 5.0)
				_chamfer(stones[-1], Vector3.FORWARD if i == 0 else Vector3.BACK, Vector3(s, 0, 0), Vector2(0.15, 0.15))
	for s: float in [-1.0, 1.0]:
		for i in 5:
			stones.append(_add("Foundation stone", 0, &"stone", Vector3(0.86, 0.30, 0.55), Vector3(-1.76 + i * 0.88, y, s * 2.975), &"stone", [[HAMMER, 5]]))
	var joists: Array[Part] = []
	for i in 4:
		var j := _add("Floor joist", 0, &"beam", Vector3(4.00, 0.15, 0.12), Vector3(0, 0.175, -1.95 + i * 1.3), &"oak", [[SAW, 5]])
		_cross_cut(j, Vector3.RIGHT if i % 2 == 0 else Vector3.LEFT, 0.17)
		joists.append(j)
	for i in 11:
		for h in 2:
			var z := -1.35 if h == 0 else 1.35
			var x := -2.0 + i * 0.4
			var p := _add("Floorboard", 0, &"plank", Vector3(0.392, 0.045, 2.69), Vector3(x, FLOOR - 0.0225, z), &"oak", [[SAW, 6], [SCREW, 4]], joists)
			_long_cut(p, Vector3(0.150, 0.023, -1.30), Vector3(0.150, 0.023, 1.30), Vector3.RIGHT)
			for q: float in [-0.10, 0.10]:
				for e: float in [-0.6, 0.7]:
					p.screws.append(_screw_at(Vector3(q, 0.0225, (e if h == 0 else -e)), Vector3.UP))


func _stone_row(row: int, a: float, b: float, fixed: float, along_x: bool, count: int, below: Array[Part], out: Array[Part]) -> void:
	var step := (b - a) / count
	var y := FLOOR + COURSE * (row + 0.5)
	for i in count:
		var c := a + step * (i + 0.5)
		var size := Vector3(step - 0.012, COURSE - 0.010, 0.40) if along_x else Vector3(0.40, COURSE - 0.010, step - 0.012)
		var at := Vector3(c, y, fixed) if along_x else Vector3(fixed, y, c)
		var under: Array[Part] = []
		for q in below:
			var d := (q.xform.origin - at).abs()
			if d.x < (q.size.x + size.x) * 0.5 - 0.06 and d.z < (q.size.z + size.z) * 0.5 - 0.06:
				under.append(q)
		out.append(_add("Wall stone", 1, &"stone", size, at, &"stone", [[HAMMER, 6]], under))


func _walls() -> void:
	var below: Array[Part] = []
	for p in parts:
		if p.label == "Foundation stone":
			below.append(p)
	var top: Array[Part] = []
	for row in 3:
		var here: Array[Part] = []
		# Im Verband: abwechselnd laufen die Seiten oder die Giebel bis zur Ecke durch.
		var long_side := row % 2 == 0
		var ez := HALF_Z + 0.2 if long_side else HALF_Z - 0.2
		var ex := HALF_X - 0.2 if long_side else HALF_X + 0.2
		for s: float in [-1.0, 1.0]:
			_stone_row(row, -ez, ez, s * HALF_X, false, 7 if long_side else 6, below, here)
			if row == 2:
				for q: Part in [here[-7], here[-1]]:
					_heavy(q, [[HAMMER, 20]], 6.0)
		if row == 2:   # Platz fürs Fenster
			_stone_row(row, -ex, -0.85, -HALF_Z, true, 2, below, here)
			_stone_row(row, 0.85, ex, -HALF_Z, true, 2, below, here)
		else:
			_stone_row(row, -ex, ex, -HALF_Z, true, 5, below, here)
		_stone_row(row, -ex, -0.75, HALF_Z, true, 2, below, here)
		_stone_row(row, 0.75, ex, HALF_Z, true, 2, below, here)
		below = here
		top = here

	var posts := {}
	for s: float in [-1.0, 1.0]:
		for i in 4:
			posts["s%d%d" % [int(s), i]] = _post(Vector3(s * HALF_X, 0, -HALF_Z + i * HALF_Z * 2.0 / 3.0), STONE_TOP, top, Vector3(-s, 0, 0))
		posts["w%d" % int(s)] = _post(Vector3(s * 0.95, 0, -HALF_Z), STONE_TOP, top, Vector3.BACK)
		posts["d%d" % int(s)] = _post(Vector3(s * 0.65, 0, HALF_Z), FLOOR, [], Vector3.FORWARD)

	for s in [-1, 1]:
		var row: Array = []
		for i in 4:
			row.append(posts["s%d%d" % [s, i]])
		var p := _add("Wall plate", 1, &"beam", Vector3(0.22, 0.20, 6.20), Vector3(s * HALF_X, PLATE + 0.10, 0), &"oak", [[SAW, 6], [SCREW, 8]], row)
		_heavy(p, [[SAW, 10], [SAW, 10], [SCREW, 20]], 14.0)
		_cross_cut(p, Vector3.BACK if s < 0 else Vector3.FORWARD)
		_cross_cut(p, Vector3.FORWARD if s < 0 else Vector3.BACK)
		for i in 4:
			_bracket(p, Vector3(-s * 0.11, 0, -2.55 + i * 1.7), Vector3(-s, 0, 0), Vector3.BACK, 0.30, 2)
	for s in [-1, 1]:
		var row: Array = [posts["s-1%d" % (0 if s < 0 else 3)], posts["s1%d" % (0 if s < 0 else 3)]]
		row += [posts["w-1"], posts["w1"]] if s < 0 else [posts["d-1"], posts["d1"]]
		var p := _add("Tie beam", 1, &"beam", Vector3(4.56, 0.20, 0.22), Vector3(0, PLATE + 0.10, s * HALF_Z), &"oak", [[SAW, 6], [SCREW, 6]], row)
		_heavy(p, [[SAW, 10], [SAW, 10], [SCREW, 15]], 12.0)
		_cross_cut(p, Vector3.RIGHT)
		_cross_cut(p, Vector3.LEFT)
		for i in 3:
			_bracket(p, Vector3(-1.7 + i * 1.7, 0, -s * 0.11), Vector3(0, 0, -s), Vector3.RIGHT, 0.30, 2)
	var lintel := _add("Door lintel", 1, &"beam", Vector3(1.10, 0.15, 0.20), Vector3(0, 2.475, HALF_Z), &"oak", [[SAW, 5], [SCREW, 4]], [posts["d-1"], posts["d1"]])
	_cross_cut(lintel, Vector3.RIGHT)
	for q: float in [-1.0, 1.0]:
		_bracket(lintel, Vector3(q * 0.42, 0, -0.10), Vector3.FORWARD, Vector3.RIGHT, 0.20, 2, 0.08)

	var h := PLATE - STONE_TOP
	var y := STONE_TOP + h * 0.5
	for s in [-1, 1]:
		for i in 3:
			_add("Wall panel", 1, &"panel", Vector3(0.14, h - 0.01, 1.72), Vector3(s * HALF_X, y, (i - 1) * HALF_Z * 2.0 / 3.0), &"plaster", [[HAMMER, 18]], [posts["s%d%d" % [s, i]], posts["s%d%d" % [s, i + 1]]]).was = 10.0
		_add("Wall panel", 1, &"panel", Vector3(1.24, h - 0.01, 0.14), Vector3(s * 1.675, y, -HALF_Z), &"plaster", [[HAMMER, 12]], [posts["s%d0" % s], posts["w%d" % s]]).was = 9.0
		_add("Wall panel", 1, &"panel", Vector3(1.54, h - 0.01, 0.14), Vector3(s * 1.525, y, HALF_Z), &"plaster", [[HAMMER, 14]], [posts["s%d3" % s], posts["d%d" % s]]).was = 9.0
	_add("Wall panel", 1, &"panel", Vector3(1.10, 0.44, 0.14), Vector3(0, 2.775, HALF_Z), &"plaster", [[HAMMER, 5]], [lintel])


func _post(at: Vector3, bottom: float, stones: Array[Part], inward: Vector3) -> Part:
	var h := PLATE - bottom
	var under: Array[Part] = []
	for q in stones:
		var d := (q.xform.origin - at).abs()
		if d.x < q.size.x * 0.5 + 0.1 and d.z < q.size.z * 0.5 + 0.1:
			under.append(q)
	var p := _add("Post", 1, &"beam", Vector3(0.20, h - 0.004, 0.20), Vector3(at.x, bottom + h * 0.5, at.z), &"oak", [[SAW, 5], [SCREW, 4]], under)
	_cross_cut(p, Vector3.UP)
	for e: float in [-1.0, 1.0]:
		_bracket(p, inward * 0.10 + Vector3(0, e * (h * 0.5 - 0.16), 0), inward, Vector3.UP, 0.22, 2, 0.08)
	return p


func _roof() -> void:
	var rise := tan(PITCH)
	var ridge_y := PLATE + 0.20 + HALF_X * rise
	var kings: Array[Part] = []
	for s: float in [-1.0, 1.0]:
		var h := ridge_y - 0.20 - (PLATE + 0.20)
		var k := _add("King post", 2, &"beam", Vector3(0.18, h, 0.18), Vector3(0, PLATE + 0.20 + h * 0.5, s * HALF_Z), &"oak", [[SAW, 5], [SCREW, 4]])
		_heavy(k, [[SAW, 8], [SCREW, 8]], 9.0)
		_cross_cut(k, Vector3.UP)
		for e: float in [-1.0, 1.0]:
			_bracket(k, Vector3(0, e * (h * 0.5 - 0.15), -s * 0.09), Vector3(0, 0, -s), Vector3.UP, 0.20, 2, 0.08)
		kings.append(k)
	var ridge := _add("Ridge beam", 2, &"beam", Vector3(0.16, 0.24, 6.20), Vector3(0, ridge_y - 0.08, 0), &"oak", [[SAW, 6], [SCREW, 6]], kings)
	_heavy(ridge, [[SAW, 10], [SAW, 10], [SCREW, 15]], 12.0)
	_cross_cut(ridge, Vector3.BACK)
	_cross_cut(ridge, Vector3.FORWARD)
	for i in 3:
		_bracket(ridge, Vector3(0.08, -0.04, [-2.42, 0.48, 2.42][i]), Vector3.RIGHT, Vector3.BACK, 0.30, 2)      # seitlich, von der Mauerkrone aus zu schrauben
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var g := _add("Gable panel", 2, &"gable", Vector3(2.34, 2.34 * rise, 0.14), Vector3(s * 0.06, PLATE + 0.20, e * HALF_Z), &"plaster", [[HAMMER, 16]], [ridge], Basis(Vector3.UP, 0.0 if s > 0.0 else PI))
			g.was = 9.0
			g.solid = true

	var slope := 2.98 / cos(PITCH)
	var rafters := {}
	for s: float in [-1.0, 1.0]:
		# Lokal zeigt x den Hang hinunter, y vom Dach weg.
		var b := Basis(Vector3(s * cos(PITCH), -sin(PITCH), 0), Vector3(s * sin(PITCH), cos(PITCH), 0), Vector3(0, 0, s))
		var row: Array[Part] = []
		var top := Vector3(0, ridge_y + 0.10, 0)
		for i in 7:
			var z := -HALF_Z + i * HALF_Z / 3.0
			var r := _add("Rafter", 2, &"beam", Vector3(slope, 0.16, 0.12), top + b.x * slope * 0.5 + Vector3(0, 0, z), &"oak", [[SAW, 5], [SCREW, 4]], [ridge], b)
			_cross_cut(r, Vector3.RIGHT)
			_bracket(r, Vector3(-slope * 0.5 + 0.35, 0, 0.06), Vector3.BACK, Vector3.RIGHT, 0.24, 2, 0.07)
			_bracket(r, Vector3(slope * 0.5 - 0.75, 0, 0.06), Vector3.BACK, Vector3.RIGHT, 0.24, 2, 0.07)
			row.append(r)
		var under: Array[Part] = []
		var len_row := slope / 5.0
		for k in 5:   # von der Traufe zum First
			var here: Array[Part] = []
			for i in 6:
				var z := -2.75 + i * 1.10
				var need: Array[Part] = []
				if k == 0:
					need = [row[mini(i, 6)], row[mini(i + 1, 6)]]
				else:
					need = [under[i]]
				var at := top + b.x * (slope - len_row * (k + 0.5) + 0.05) + b.y * 0.115 + Vector3(0, 0, z)
				here.append(_add("Slate tiles", 2, &"slates", Vector3(len_row, 0.05, 1.10), at, &"slate", [[HAMMER, 5]], need, b))
			under = here
		rafters[s] = under
	for i in 3:
		var need: Array = [rafters[-1.0][i * 2], rafters[-1.0][i * 2 + 1], rafters[1.0][i * 2], rafters[1.0][i * 2 + 1]]
		_add("Ridge cap", 2, &"cap", Vector3(0.46, 0.20, 2.19), Vector3(0, ridge_y + 0.31, -2.2 + i * 2.2), &"slate_plain", [[HAMMER, 9]], need).was = 6.0


func _interior() -> void:
	var frame := _add("Window frame", 3, &"frame", Vector3(1.70, 1.90, 0.16), Vector3(0, 2.05, -HALF_Z), &"oak", [[SAW, 6], [SCREW, 6]])
	_long_cut(frame, Vector3(-0.80, 0.90, 0.081), Vector3(0.80, 0.90, 0.081), Vector3.BACK)
	for x: float in [-0.815, 0.815]:
		for y: float in [-0.7, 0.0, 0.7]:
			frame.screws.append(_screw_at(Vector3(x, y, 0.08), Vector3.BACK))
	for s: float in [-1.0, 1.0]:
		var g := _add("Stained glass", 3, &"glass", PANE, Vector3(s * 0.40, 2.05, -HALF_Z), &"glass", [[PLACE, 1], [SCREW, 8]], [frame])
		for x: float in [-0.353, 0.353]:       # durch die Leisten im Rahmen, neben der Glaskante
			for y: float in [-0.75, 0.75]:
				g.screws.append(_screw_at(Vector3(x, y, Shapes.LIP_Z), Vector3.BACK))

	var door := _add("Door", 3, &"door", Vector3(1.04, 2.06, 0.06), Vector3(-0.56, FLOOR + 1.05, 2.22), &"oak", [[SAW, 8], [SCREW, 8]], [], Basis(Vector3.UP, PI * 0.5 - 0.06))
	_heavy(door, [[SAW, 14], [SCREW, 16]], 16.0)
	_long_cut(door, Vector3(0.46, 0.98, 0.031), Vector3(0.46, -0.98, 0.031), Vector3.RIGHT)
	for y: float in [-0.72, 0.72]:
		_bracket(door, Vector3(-0.14, y, 0.048), Vector3.BACK, Vector3.RIGHT, 0.72, 4, 0.06)

	var c := Vector3(1.05, FLOOR, -0.55)
	var legs: Array[Part] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var l := _add("Table leg", 3, &"beam", Vector3(0.09, 0.70, 0.09), c + Vector3(sx * 0.36, 0.35, sz * 0.72), &"oak", [[SAW, 3], [SCREW, 3]])
			_cross_cut(l, Vector3.UP, 0.10)
			_bracket(l, Vector3(0, 0.27, -sz * 0.045), Vector3(0, 0, -sz), Vector3.UP, 0.12, 2, 0.06)
			legs.append(l)
	for i in 3:
		var t := _add("Table top", 3, &"plank", Vector3(0.292, 0.05, 1.70), c + Vector3(-0.295 + i * 0.295, 0.725, 0), &"oak", [[SAW, 5], [SCREW, 4]], legs)
		_long_cut(t, Vector3(0.11, 0.026, -0.80), Vector3(0.11, 0.026, 0.80), Vector3.RIGHT)
		for x: float in [-0.07, 0.07]:
			for z: float in [-0.72, 0.72]:
				t.screws.append(_screw_at(Vector3(x, 0.025, z), Vector3.UP))


# --- Stahl ---

## Löcher im Boden, in die Stahlstützen kommen: kleinste und größte Ecke in x und z
func holes() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for p in parts:
		if p.steps.size() > 1 and p.steps[0].act == PLACE and p.steps[1].act == HAMMER:
			var o := p.xform.origin
			var h := (p.xform.basis.y * p.size.y + p.xform.basis.z * p.size.z).abs() * 0.5 + Vector3.ONE * 0.018
			out.append(Vector4(o.x - h.x, o.z - h.z, o.x + h.x, o.z + h.z))
	return out



const WELD_SPEED := 0.20      ## Meter Naht je Punkt
const SHORT := 0.35           ## bis hierher gilt eine Naht als kurz

## Stahlträger, liegt entlang der eigenen x-Achse. Geschweißt wird an beiden Enden auf zwei gegenüberliegenden Seiten.
func girder(label: String, stage: int, at: Vector3, basis: Basis, normal: Vector3, need: Array = []) -> Part:
	var p := _add(label, stage, &"girder", GIRDER, at, &"steel", [[PLACE, 1], [WELD, 5]], need, basis)
	var side := Vector3.RIGHT.cross(normal).abs()
	var wide := GIRDER.dot(side) * 0.5
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var mid := Vector3(e * (GIRDER.x * 0.5 - 0.004), 0, 0) + normal * s * GIRDER.dot(normal.abs()) * 0.5
			p.seams.append({"a": mid - side * wide, "b": mid + side * wide, "n": normal * s})
	return p


const DRIVE := 45.0          ## so mühsam ist es, eine Stütze einzuschlagen. Mit dem ersten Hammer etwa eine halbe Minute
const DEEP := 0.30           ## so tief steckt eine Stütze am Ende im Boden

## Stahlstütze: wird hingestellt und mit dem Hammer in den Boden geschlagen. at ist die Stelle am Boden.
func post(label: String, stage: int, at: Vector3) -> Part:
	var p := _add(label, stage, &"girder", GIRDER, at + Vector3(0, GIRDER.x * 0.5 - DEEP, 0), &"steel", [[PLACE, 1], [HAMMER, DRIVE]], [], Basis(Vector3.BACK, PI * 0.5))
	p.prior = 7.0
	return p


const POST := GIRDER.x - DEEP       ## Höhe einer fertigen Stütze


## Stahlplatte in der eigenen xy-Ebene mit senkrechten Nähten bei diesen x-Werten.
## sides: 1 nur vorn (+z), -1 nur hinten, 0 beide Seiten
func sheet(label: String, stage: int, at: Vector3, basis: Basis, xs: Array, sides := 0, need: Array = []) -> Part:
	var p := _add(label, stage, &"sheet", SHEET, at, &"steel", [[PLACE, 1], [WELD, 1]], need, basis)
	var half := SHEET.y * 0.5 - 0.02
	for x: float in xs:
		for s: float in ([-1.0, 1.0] if sides == 0 else [float(sides)]):
			p.seams.append({"a": Vector3(x, -half, s * SHEET.z * 0.5), "b": Vector3(x, half, s * SHEET.z * 0.5), "n": Vector3(0, 0, s)})
	p.steps[1].pts = p.seams.size() * half * 2.0 / WELD_SPEED
	return p


const CARPORT := Vector3(7.6, 0, 3.0)        ## Mitte des Unterstands neben dem Haus

## Vier Stützen, zwei Träger und ein Dach aus vier Platten. Alles ist vom Boden aus zu erreichen.
func _carport() -> void:
	var from := parts.size()
	var c := CARPORT
	var along := Basis(Vector3.UP, PI * 0.5)
	var beams := {}
	for x: float in [-1.2, 1.2]:
		var posts: Array[Part] = []
		for z: float in [-1.2, 1.2]:
			posts.append(post("Steel post", 4, c + Vector3(x, 0, z)))
		beams[x] = girder("Steel beam", 4, c + Vector3(x, POST + GIRDER.y * 0.5, 0), along, Vector3.BACK, posts)
		beams[x].high = 2
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	for x: float in [-1.0, 1.0]:
		for z: float in [0.65, -0.65]:
			var p := sheet("Roof plate", 4, c + Vector3(x * 0.65, POST + GIRDER.y + SHEET.z * 0.5, z), flat, [x * 0.47, -x * 0.63], -1, [beams[-1.2], beams[1.2]])
			p.high = 2
	for i in range(from, parts.size()):
		parts[i].since = 4


## Das Vogelhaus der Tutorial-Welt: dieselben Handgriffe und Materialien wie am großen Bau, nur klein.
## Die Vorderseite mit dem Loch zeigt nach +Z, also zum Lager.
func _birdhouse() -> void:
	var c := center
	var stones: Array[Part] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			stones.append(_add("Base stone", 0, &"stone", Vector3(0.36, 0.22, 0.36), c + Vector3(sx * 0.19, 0.11, sz * 0.19), &"stone", [[HAMMER, 4]]))
	var post := _add("Post", 0, &"beam", Vector3(0.14, 1.0, 0.14), c + Vector3(0, 0.72, 0), &"oak", [[SAW, 4], [SCREW, 4]], stones)
	_cross_cut(post, Vector3.UP, 0.14)
	for e: float in [-1.0, 1.0]:
		_bracket(post, Vector3(0, e * 0.36, 0.07), Vector3.BACK, Vector3.UP, 0.20, 2, 0.07)
	var base := _add("Base board", 0, &"plank", Vector3(0.86, 0.05, 0.78), c + Vector3(0, 1.245, 0), &"oak", [[SAW, 5], [SCREW, 4]], [post])
	_long_cut(base, Vector3(0.36, 0.026, 0.36), Vector3(0.36, 0.026, -0.36), Vector3.RIGHT)
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.18, 0.18]:
			base.screws.append(_screw_at(Vector3(x, 0.025, z), Vector3.UP))

	var floor_y := 1.27
	var half := 0.35
	var rise := half * tan(PITCH)
	var side_h := 0.46
	var sides: Array[Part] = []
	for s: float in [-1.0, 1.0]:
		sides.append(_add("Side panel", 1, &"panel", Vector3(0.06, side_h, 0.56), c + Vector3(s * 0.32, floor_y + side_h * 0.5, 0), &"plaster", [[HAMMER, 5]], [base]))
	var h := side_h + rise
	for s: float in [1.0, -1.0]:
		var w := _add("Front wall" if s > 0.0 else "Back wall", 1, &"birdfront" if s > 0.0 else &"birdback", Vector3(half * 2.0, h, 0.05), c + Vector3(0, floor_y + h * 0.5, s * 0.305), &"oak", [[SAW, 5], [SCREW, 4]], sides, Basis(Vector3.UP, 0.0 if s > 0.0 else PI))
		_long_cut(w, Vector3(0.31, 0.06, 0.026), Vector3(0.31, -0.33, 0.026), Vector3.RIGHT)
		for x: float in [-0.25, 0.25]:
			for y: float in [0.03, -0.31]:
				w.screws.append(_screw_at(Vector3(x, y, 0.025), Vector3.BACK))
		if s > 0.0:
			var perch := _add("Perch", 1, &"beam", Vector3(0.036, 0.036, 0.22), c + Vector3(0, floor_y + 0.17, 0.44), &"oak", [[SAW, 3], [SCREW, 2]], [w])
			_cross_cut(perch, Vector3.BACK, 0.10)
			_bracket(perch, Vector3(0, 0, -0.11), Vector3.BACK, Vector3.RIGHT, 0.16, 2, 0.05)

	var slope := (half + 0.12) / cos(PITCH)
	var top := c + Vector3(0, floor_y + h, 0)
	var tiles: Array[Part] = []
	for s: float in [-1.0, 1.0]:
		var b := Basis(Vector3(s * cos(PITCH), -sin(PITCH), 0), Vector3(s * sin(PITCH), cos(PITCH), 0), Vector3(0, 0, s))
		var board := _add("Roof board", 2, &"plank", Vector3(slope, 0.03, 0.86), top + b.x * slope * 0.5 + b.y * 0.016, &"oak", [[SAW, 5], [SCREW, 4]], [], b)
		_long_cut(board, Vector3(slope * 0.5 - 0.05, 0.016, -0.40), Vector3(slope * 0.5 - 0.05, 0.016, 0.40), Vector3.RIGHT)
		for z: float in [-0.305, 0.305]:
			for x: float in [-0.12, 0.10]:
				board.screws.append(_screw_at(Vector3(x, 0.015, z), Vector3.UP))
		for z: float in [-0.22, 0.22]:
			tiles.append(_add("Slate tiles", 2, &"slates", Vector3(slope + 0.03, 0.04, 0.44), top + b.x * (slope * 0.5 + 0.015) + b.y * 0.052 + Vector3(0, 0, z), &"slate", [[HAMMER, 4]], [board], b))
	_add("Ridge cap", 2, &"cap", Vector3(0.46, 0.20, 0.90), top + Vector3(0, 0.062, 0), &"slate_plain", [[HAMMER, 4]], tiles)
