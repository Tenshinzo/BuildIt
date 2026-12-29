extends Node3D
## Die Testwelt: Plattformen, Wände und Bauteile zum Ausprobieren aller Upgrades. Funktional, nicht schön.
## Dieser Ordner ist in export_presets.cfg ausgeschlossen. Ohne diese Datei gibt es die Testwelt nicht,
## deshalb kann sie in keinem Release auftauchen. Absichtlich ohne class_name.

const HALL := preload("res://scripts/dev/hall.gd")
const MONEY := 100000.0
const AREAS: Array[String] = ["Practice row", "Curved cuts", "Sawing stone", "High up", "Second section", "Steel"]
## [Mitte am Boden, Breite, Höhe, Tiefe]
const BLOCKS := [
	[Vector3(0, 0, 0), 4.8, 3.2, 5.8],           # wo sonst das Haus steht, mit Gerüst und Aufzügen
	[Vector3(-10, 0, 6), 4.0, 2.0, 4.0],
	[Vector3(-16, 0, 6), 4.0, 4.0, 4.0],
	[Vector3(-23, 0, 6), 4.0, 7.0, 4.0],
	[Vector3(-30, 0, 6), 5.0, 12.0, 5.0],
	[Vector3(-9, 0, -9), 3.0, 1.0, 0.4],         # Wände zum Klettern
	[Vector3(-13, 0, -9), 3.0, 1.5, 0.4],
	[Vector3(-17, 0, -9), 3.0, 2.0, 0.4],
	[Vector3(-21, 0, -9), 3.0, 3.0, 0.4],
	[Vector3(-25, 0, -9), 3.0, 5.0, 0.4],
]
const RAMP := [Vector3(25, 0, 19), 5.0, 3.0, 5.0]           ## Plattform für Stahl hoch oben, mit Rampe
const WALL := Vector3(14, 0, 26.0)
const SLAB := [Vector3(-19, 9.0, 16), 5.0, 0.4, 5.0]       ## schwebende Platte für Seilhaken und Jetpack


static func fill(plan: Plan) -> void:
	plan.stages = ["Practice", "Second section"]
	plan.areas = AREAS
	plan.levels = [{"name": "Ground", "from": -1.0, "to": 3.0}, {"name": "Up high", "from": 3.0, "to": 30.0}]
	plan.center = Vector3(14, 0, 6)
	if HALL.is_full():               # die ganze Halle braucht mehr flachen Boden
		plan.middle = Vector2(0, -22)
		plan.radius = 74.0
	# Reihe 1: gleiche Teile nebeneinander, für Druckwelle, Stapelschnitt und Kombos
	var base: Array[Plan.Part] = []
	for i in 6:
		base.append(plan._add("Stone", 0, &"stone", Vector3(0.88, 0.40, 0.40), Vector3(9.0 + i * 0.9, 0.20, 14), &"stone", [[Plan.HAMMER, 6]]))
	for i in 5:
		plan._add("Stone", 0, &"stone", Vector3(0.88, 0.40, 0.40), Vector3(9.45 + i * 0.9, 0.60, 14), &"stone", [[Plan.HAMMER, 6]], [base[i], base[i + 1]])
	plan._add("Big stone", 0, &"stone", Vector3(1.2, 1.0, 0.8), Vector3(16.0, 0.50, 14), &"stone", [[Plan.HAMMER, 40]])
	for i in 6:
		var b := plan._add("Beam", 0, &"beam", Vector3(1.6, 0.16, 0.16), Vector3(9.5 + i * 1.9, 0.62, 11.5), &"oak", [[Plan.SAW, 5], [Plan.SCREW, 4]])
		plan._cross_cut(b, Vector3.RIGHT if i % 2 else Vector3.LEFT, 0.20)
		if i < 2:                    # schwere Balken: zwei Schnitte und lange Schrauben
			Plan._heavy(b, [[Plan.SAW, 10], [Plan.SAW, 10], [Plan.SCREW, 16]], 9.0)
			plan._cross_cut(b, Vector3.LEFT if i % 2 else Vector3.RIGHT, 0.20)
		for e: float in [-0.5, 0.5]:
			plan._bracket(b, Vector3(e, 0, 0.08), Vector3.BACK, Vector3.RIGHT, 0.24, 2, 0.08)
	for i in 8:
		var p := plan._add("Board", 0, &"plank", Vector3(0.392, 0.045, 1.8), Vector3(9.2 + i * 0.4, 0.50, 9.0), &"oak", [[Plan.SAW, 6], [Plan.SCREW, 6]])
		plan._long_cut(p, Vector3(0.150, 0.023, -0.85), Vector3(0.150, 0.023, 0.85), Vector3.RIGHT)
		for q: float in [-0.10, 0.10]:
			for e: float in [-0.7, 0.0, 0.7]:
				p.screws.append(Plan._screw_at(Vector3(q, 0.0225, e), Vector3.UP))
	# Bögen
	for i in 4:
		_arch(plan, Vector3(9.8 + i * 2.1, 1.05, 5.8), &"oak", 8, 1)
	# Stein sägen: erst mit dem Hammer setzen, dann gerade oder im Bogen sägen
	for i in 4:
		var s := plan._add("Stone slab", 0, &"stone", Vector3(1.4, 0.30, 0.45), Vector3(9.6 + i * 2.1, 0.75, 2.8), &"stone", [[Plan.HAMMER, 8], [Plan.SAW, 10]])
		plan._cross_cut(s, Vector3.RIGHT if i % 2 else Vector3.LEFT, 0.20)
		s.area = 2
	for i in 2:
		_arch(plan, Vector3(9.8 + i * 2.1, 1.05, 0.0), &"stone", 10, 2)
	# Oben auf den Plattformen, für Kletterfüße und Schwebemodul der Robos
	for q: Array in [[Vector3(-16, 4.0, 6), 1], [Vector3(-23, 7.0, 6), 2], [Vector3(-30, 12.0, 6), 2]]:
		for i in 2:
			var s := plan._add("Stone", 0, &"stone", Vector3(0.88, 0.40, 0.40), q[0] + Vector3(-0.6 + i * 1.2, 0.20, -0.6), &"stone", [[Plan.HAMMER, 6]])
			s.area = 3
			s.high = q[1]
		var b := plan._add("Beam", 0, &"beam", Vector3(1.6, 0.16, 0.16), q[0] + Vector3(0, 0.62, 0.5), &"oak", [[Plan.SAW, 5], [Plan.SCREW, 4]])
		plan._cross_cut(b, Vector3.RIGHT, 0.20)
		for e: float in [-0.5, 0.5]:
			plan._bracket(b, Vector3(e, 0, 0.08), Vector3.BACK, Vector3.RIGHT, 0.24, 2, 0.08)
		b.area = 3
		b.high = q[1]
	_steel(plan)
	# Zweiter Abschnitt, damit es auch einen Abschnittsbonus gibt
	for i in 4:
		plan._add("Stone", 1, &"stone", Vector3(0.88, 0.40, 0.40), Vector3(20.0 + i * 0.9, 0.20, 14), &"stone", [[Plan.HAMMER, 6]]).area = 4


## Stahl in Serie: ein Gerippe aus Stützen, an der Wand an der Wand und oben auf der Plattform
static func _steel(plan: Plan) -> void:
	var from := plan.parts.size()
	var along := Basis(Vector3.UP, PI * 0.5)
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	var frame := []                    # acht Stützen zum Einschlagen, darauf vier Träger und sechs Platten
	for i in 4:
		var pair: Array[Plan.Part] = []
		for z: float in [17.8, 20.2]:
			pair.append(plan.post("Post", 0, Vector3(9.0 + i * 2.6, 0, z)))
		frame.append(plan.girder("Beam on posts", 0, Vector3(9.0 + i * 2.6, Plan.POST + Plan.GIRDER.y * 0.5, 19.0), along, Vector3.BACK, pair))
	for i in 6:
		var x := 9.65 + (i / 2) * 2.6 + (0.0 if i % 2 == 0 else 1.3)
		plan.sheet("Plate on beams", 0, Vector3(x, Plan.POST + Plan.GIRDER.y + Plan.SHEET.z * 0.5, 19.0), flat, [-0.56 if i % 2 == 0 else 0.56], -1, [frame[i / 2], frame[i / 2 + 1]])
	for i in 8:
		plan.sheet("Wall plate", 0, WALL + Vector3(-1.98 + (i % 4) * 1.32, 0.70 + (i / 4) * 1.32, 0.165), Basis(), [-0.55, 0.55], 1)
	for i in 2:
		plan.girder("Wall beam", 0, WALL + Vector3(3.2 + i * 0.7, 1.30, 0.23), Basis(Vector3.BACK, PI * 0.5), Vector3.UP)
	var top: Vector3 = RAMP[0] + Vector3(0, RAMP[2], 0)
	for i in 4:
		plan.girder("High beam", 0, top + Vector3(-1.8 + i * 0.7, 0.08, -0.6), along, Vector3.BACK).high = 2
	for i in 2:
		plan.sheet("High plate", 0, top + Vector3(1.5, 0.015, -1.4 + i * 1.32), flat, [-0.55, 0.55], 1).high = 2
	for i in range(from, plan.parts.size()):
		plan.parts[i].area = 5


static func _arch(plan: Plan, at: Vector3, material: StringName, points: float, area: int) -> void:
	var a := plan._add("Arch" if material == &"oak" else "Stone arch", 0, &"arch", Vector3(1.6, 0.80, 0.07 if material == &"oak" else 0.16), at, material, [[Plan.SAW, points]] if material == &"oak" else [[Plan.HAMMER, 8], [Plan.SAW, points]])
	plan._curve_cut(a)
	a.area = area


func _ready() -> void:
	add_child(HALL.new())
	_label("Station hall (look only)", Vector3(0, 3.2, HALL.FROM + 0.7), 0.004)
	var mats: Array[Material] = [Mats.paint(Color(0.46, 0.46, 0.44), 0.85), Mats.paint(Color(0.36, 0.38, 0.40), 0.85)]
	for i in BLOCKS.size():
		var q: Array = BLOCKS[i]
		_block(q[0] + Vector3(0, q[2] * 0.5, 0), Vector3(q[1], q[2], q[3]), mats[i % 2])
		_label("%s m" % String.num(q[2], 1), q[0] + Vector3(0, minf(q[2] - 0.35, 1.6), q[3] * 0.5 + 0.01))
	_block(RAMP[0] + Vector3(0, RAMP[2] * 0.5, 0), Vector3(RAMP[1], RAMP[2], RAMP[3]), Mats.steel())
	var run := 7.0
	_block(RAMP[0] + Vector3(0, RAMP[2] * 0.5 - 0.10, RAMP[3] * 0.5 + run * 0.5 - 0.05), Vector3(2.4, 0.2, Vector2(run, RAMP[2]).length()), mats[1], true, Basis(Vector3.RIGHT, atan2(RAMP[2], run)))
	_block(WALL + Vector3(0.9, 1.5, 0), Vector3(7.4, 3.0, 0.3), Mats.steel())
	_label("3.0 m", RAMP[0] + Vector3(-1.9, 1.6, RAMP[3] * 0.5 + 0.01))
	_block(SLAB[0], Vector3(SLAB[1], SLAB[2], SLAB[3]), mats[0])
	_block(Vector3(SLAB[0].x, SLAB[0].y * 0.5, SLAB[0].z + 2.3), Vector3(0.3, SLAB[0].y, 0.3), mats[1])
	# Böcke unter den Werkstücken, nur zum Anschauen
	for q: Array in [[11.5, 0.54, 14.25, 11.4], [9.0, 0.47, 10.6, 3.4], [5.8, 0.64, 12.9, 8.2], [2.8, 0.60, 12.7, 8.2], [0.0, 0.64, 10.9, 4.2]]:
		_block(Vector3(q[2], q[1] * 0.5, q[0]), Vector3(q[3], q[1], 0.12), mats[1], false)
	for q: Array in [["Practice row", Vector3(8.0, 1.2, 12.8)], ["Curved cuts", Vector3(8.0, 1.2, 5.8)], ["Sawing stone", Vector3(8.0, 1.2, 1.4)], ["Posts, beams and plates", Vector3(12.9, 3.1, 20.4)], ["Steel on the wall", WALL + Vector3(0, 3.3, 0.1)], ["Steel up high", RAMP[0] + Vector3(0, 4.6, 2.5)]]:
		_label(q[0], q[1], 0.004)


func _block(at: Vector3, size: Vector3, mat: Material, solid := true, turn := Basis()) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Shapes.box(size, 0.03)
	m.material_override = mat
	m.transform = Transform3D(turn, at)
	add_child(m)
	if solid:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		b.add_child(c)
		b.transform = Transform3D(turn, at)
		b.collision_mask = 0
		add_child(b)


func _label(text: String, at: Vector3, size := 0.006) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.SIGN
	l.font_size = 96
	l.pixel_size = size
	l.outline_size = 16
	l.modulate = Color(1.0, 0.86, 0.45)
	l.position = at
	add_child(l)
