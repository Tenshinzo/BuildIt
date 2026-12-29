extends Node3D
## Ein Stück der späteren Bahnhofshalle zum Anschauen und Messen der Bildrate. Nur in der Testwelt, nicht baubar.
## Normal zwei Felder. Mit "hall=full" auf der Kommandozeile die ganze Halle mit zehn Feldern:
## godot --path . -- run=shots kind=test hall=full names=hall
## Gebaut wie später im Spiel: je Feld und Sorte ein MultiMesh, Schiefer und Schalung mit vereinfachter Fassung
## in der Ferne, Kleinteile ohne Schatten.

const FROM := -13.0         ## vorderster Bogen
const BAY := 5.88
const HALF := 16.3          ## halbe Spannweite
const BASE := 4.2           ## Höhe der Steinpfeiler
const RISE := 10.5
const SEGS := 10
const SKY := [3, 4, 5, 6]   ## Segmente mit Oberlicht
const FAR := 38.0           ## ab hier die einfache Dachfassung

var bays := 2
var _joints := PackedVector2Array()
var _len := 0.0             ## alle Segmente sind gleich lang, so reicht ein Modell


static func is_full() -> bool:
	return "hall=full" in OS.get_cmdline_user_args()


func _ready() -> void:
	bays = 10 if is_full() else 2
	_divide()
	var oak := Mats.build(&"oak")
	var stone := Mats.build(&"stone")
	var slate := Mats.build(&"slate")
	var rib := _rib()
	var tie := _tie()
	var pier := _pier()
	var purlin := Shapes.box(Vector3(0.18, 0.24, BAY - 0.30), 0.012)
	var boards := _boards()
	var tiles := _tiles()
	var plain := Shapes.box(Vector3(_len + 0.04, 0.10, BAY - 0.04), 0.0)
	var pane := Shapes.box(Vector3(_len - 0.10, 0.02, BAY / 3.0 - 0.08), 0.0)
	var bars := _bars()
	for k in bays + 1:
		var z := FROM - k * BAY
		var segs: Array[Transform3D] = []
		for i in SEGS:
			segs.append(_seg(i, z))
		_many(rib, oak, segs)
		_many(pier, stone, [Transform3D(Basis(), Vector3(-HALF, 0, z)), Transform3D(Basis(), Vector3(HALF, 0, z))])
		_many(tie, Mats.steel(), [Transform3D(Basis(), Vector3(0, 0, z))], false, 90.0)
		for s: float in [-1, 1]:
			_solid(Vector3(1.1, BASE, 1.1), Transform3D(Basis(), Vector3(s * HALF, BASE * 0.5, z)))
	for k in bays:
		var z := FROM - (k + 0.5) * BAY
		var beams: Array[Transform3D] = []
		for i in SEGS + 1:
			var a := _seg(mini(i, SEGS - 1), z)
			beams.append(Transform3D(a.basis, Vector3(_joints[i].x, _joints[i].y, z) + a.basis.y * 0.34))
		_many(purlin, oak, beams)
		var roof: Array[Transform3D] = []
		var sky: Array[Transform3D] = []
		var panes: Array[Transform3D] = []
		for i in SEGS:
			var s := _seg(i, z)
			_solid(Vector3(_len, 0.14, BAY), s.translated_local(Vector3(0, 0.52, 0)))
			if i in SKY:
				sky.append(s.translated_local(Vector3(0, 0.50, 0)))
				for q in 3:
					panes.append(s.translated_local(Vector3(0, 0.52, (q - 1) * BAY / 3.0)))
			else:
				roof.append(s.translated_local(Vector3(0, 0.50, 0)))
		_many(boards, oak, roof, true, FAR)
		_many(tiles, slate, roof, false, FAR)
		_many(plain, slate, roof, true, 0.0, FAR)
		_many(bars, Mats.steel(), sky, false, 110.0)
		_many(pane, _clear(), panes, false)
	_platforms(stone)


## Den Bogen so teilen, dass alle Stücke gleich lang sind
func _divide() -> void:
	var line := PackedVector2Array()
	var way := PackedFloat32Array([0.0])
	for i in 2001:
		var t := PI * i / 2000.0
		line.append(Vector2(-HALF * cos(t), BASE + RISE * sin(t)))
		if i:
			way.append(way[-1] + line[i].distance_to(line[i - 1]))
	for i in SEGS + 1:
		_joints.append(line[mini(way.bsearch(way[-1] * i / SEGS), 2000)])
	_len = _joints[SEGS / 2].distance_to(_joints[SEGS / 2 - 1])


## Lage eines Segments: X läuft im Bogen, Y zeigt nach außen
func _seg(i: int, z: float) -> Transform3D:
	var a := _joints[i]
	var b := _joints[i + 1]
	var d := (b - a).normalized()
	var m := (a + b) * 0.5
	return Transform3D(Basis(Vector3(d.x, d.y, 0), Vector3(-d.y, d.x, 0), Vector3.BACK), Vector3(m.x, m.y, z))


func _many(mesh: Mesh, mat: Material, at: Array, shadow := true, until := 0.0, after := 0.0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_begin = after
	n.visibility_range_end = until
	add_child(n)


func _solid(size: Vector3, at: Transform3D) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.transform = at
	b.collision_mask = 0
	add_child(b)


## Fachwerkrippe: kräftiger Obergurt, schmaler Untergurt, dazwischen Streben
func _rib() -> Mesh:
	var m := MeshKit.new()
	m.box(Vector3.ZERO, Vector3(_len + 0.05, 0.42, 0.30), Basis(), 0.02)
	var inner := _len * 0.93
	m.box(Vector3(0, -0.98, 0), Vector3(inner + 0.05, 0.22, 0.24), Basis(), 0.015)
	m.box(Vector3(-_len * 0.5 + 0.05, -0.54, 0), Vector3(0.16, 0.86, 0.16), Basis(), 0.012)
	for s: float in [-1, 1]:
		var a := Vector3(0, -0.88, 0)
		var b := Vector3(s * (_len * 0.5 - 0.16), -0.20, 0)
		var d := (b - a).normalized()
		m.box((a + b) * 0.5, Vector3(a.distance_to(b), 0.13, 0.13), Basis(d, Vector3.BACK.cross(d), Vector3.BACK), 0.01)
	return m.mesh()


## Zugstange zwischen den Pfeilern mit Hängern
func _tie() -> Mesh:
	var m := MeshKit.new()
	m.tube(PackedVector3Array([Vector3(-HALF, BASE + 0.25, 0), Vector3(HALF, BASE + 0.25, 0)]), 0.035, 8)
	for i in [2, 4, 5, 6, 8]:
		var p := _joints[i]
		m.tube(PackedVector3Array([Vector3(p.x, BASE + 0.25, 0), Vector3(p.x, p.y - 0.95, 0)]), 0.018, 6)
		m.box(Vector3(p.x, BASE + 0.25, 0), Vector3(0.14, 0.14, 0.10), Basis(), 0.01)
	return m.mesh()


func _pier() -> Mesh:
	var m := MeshKit.new()
	m.box(Vector3(0, 0.25, 0), Vector3(1.40, 0.50, 1.40), Basis(), 0.04)
	for i in 6:
		m.box(Vector3(0, 0.50 + (i + 0.5) * 0.55, 0), Vector3(1.05, 0.54, 1.05), Basis(), 0.03, Vector2(i * 0.37, 0))
	m.box(Vector3(0, 4.0, 0), Vector3(1.35, 0.40, 1.35), Basis(), 0.05)
	return m.mesh()


func _boards() -> Mesh:
	var m := MeshKit.new()
	for i in 14:
		var w := _len / 14.0
		m.box(Vector3((i + 0.5) * w - _len * 0.5, 0, 0), Vector3(w - 0.008, 0.05, BAY - 0.02), Basis(), 0.006, Vector2(i * 0.31, i * 0.17))
	return m.mesh()


func _tiles() -> Mesh:
	var m := MeshKit.new()
	var rows := 9
	for r in rows:
		var l := _len / rows
		var half := 0.5 * (r % 2)
		for i in 13:
			var a := maxf((i - half) * BAY / 12.0, 0.0)
			var b := minf((i + 1 - half) * BAY / 12.0, BAY)
			if b - a < 0.02:
				continue
			m.box(Vector3((r + 0.5) * l - _len * 0.5, 0.055, (a + b - BAY) * 0.5), Vector3(l + 0.06, 0.016, b - a - 0.008), Basis(Vector3.BACK, 0.045), 0.0, Vector2(i * 0.61, r * 0.43))
	return m.mesh()


## Klares Dachglas, das Glas des Hauses ist ein buntes Fenster
static func _clear() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.62, 0.78, 0.80, 0.16)
	m.roughness = 0.06
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Sprossen des Oberlichts
func _bars() -> Mesh:
	var m := MeshKit.new()
	for q in 4:
		m.box(Vector3(0, 0, (q - 1.5) * BAY / 3.0), Vector3(_len, 0.09, 0.06), Basis(), 0.006)
	for e: float in [-0.5, 0.0, 0.5]:
		m.box(Vector3(e * _len, 0, 0), Vector3(0.05, 0.07, BAY), Basis(), 0.006)
	return m.mesh()


## Drei Bahnsteige als Maßstab
func _platforms(stone: Material) -> void:
	var deep := bays * BAY
	for x: float in [-11.6, 0.0, 11.6]:
		var size := Vector3(5.4, 0.55, deep)
		var at := Transform3D(Basis(), Vector3(x, 0.275, FROM - deep * 0.5))
		_many(Shapes.box(size, 0.04), stone, [at])
		_solid(size, at)
