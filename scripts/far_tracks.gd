class_name FarTracks
extends Node3D
## Die Strecke hinter den Bahnsteigen: fertige Gleise, die an die eigenen anschließen und in der Ferne verschwinden.
## Es sind dieselben Modelle wie beim Selberbauen, je 26 m in einer MultiMesh. Dazu lose Steine im Kies.

const CHUNK := 10                ## Gleisstücke zu 2,6 m je Abschnitt
const NEAR := 2                  ## so viele Abschnitte haben ein Schotterbett mit einzelnen Steinen

var _plan: Plan


func _init(plan: Plan) -> void:
	_plan = plan


func _ready() -> void:
	var sleepers: Array[Plan.Part] = []
	for i in 3:
		sleepers.append(_plan.parts[_plan.first("Sleeper", 0) + i])
	var rail := _plan.parts[_plan.first("Track section", 0)]
	var bed := _plan.parts[_plan.first("Ballast bed", 0)]
	var plain := MeshKit.new()
	Shapes.gravel_bed(plain, bed.size, 0)
	var flat := plain.mesh()
	var from := Station.SLEEPERS / 3
	var last := from + ceili(Station.FAR / Station.RAIL)
	var chunk := 0
	while from < last:
		var ties: Array[Transform3D] = []
		var rails: Array[Transform3D] = []
		var beds: Array[Transform3D] = []
		for t in _plan.tracks:
			var over := Station.TRACKS[0] - t           # die z-Achse der Welt läuft umgekehrt
			for k in CHUNK:
				var off := Transform3D(Basis(), Vector3(-(from + k) * Station.RAIL, 0, over))
				rails.append(off * rail.xform)
				for s in sleepers:
					ties.append(off * s.xform)
			for k in ceili(CHUNK * Station.RAIL / 3.0):
				beds.append(Transform3D(bed.xform.basis, Station.TO * Vector3(Station.FROM + Station.LONG + 1.5 + chunk * CHUNK * Station.RAIL + k * 2.89, 0.10 - k % 2 * 0.004, t)))
		var close := chunk < NEAR
		_many(Shapes.body(sleepers[0]), Mats.build(&"oak"), ties, close)
		_many(Shapes.body(rail), Mats.build(&"steel"), rails, close)
		_many(Shapes.body(bed) if close else flat, Mats.build(&"gravel"), beds, close)
		if chunk == 0:
			_many(Shapes.hardware(sleepers[0]), Mats.graphite(), ties, false, 60.0)
			_many(Shapes.hardware(rail), Mats.graphite(), rails, false, 60.0)
		from += CHUNK
		chunk += 1
	for t in _plan.tracks:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(Station.FAR, 0.20, 2.6)
		c.shape = s
		b.add_child(c)
		b.collision_mask = 0
		b.position = Station.TO * Vector3(Station.FROM + Station.LONG + Station.FAR * 0.5, 0.10, t)
		add_child(b)
	_pebbles()


## Einzelne Steine auf dem Kies zwischen den Gleisen
func _pebbles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 17
	var m := MeshKit.new()
	for i in 60:
		var a := r.randf_range(0.03, 0.06)
		var turn := Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU))
		Shapes.pebble(m, Vector3(r.randf_range(-1.6, 1.6), a * 0.15, r.randf_range(-1.6, 1.6)), turn.scaled(Vector3(a, a * 0.7, a * 0.85)))
	var mesh := m.mesh()
	for part in 6:                  # vier Stücke neben den Bahnsteigen, zwei dahinter
		var all: Array[Transform3D] = []
		for i in 26:
			var x := 8.0 + part * 16.0 + r.randf() * 16.0
			var z := r.randf_range(7.5, 12.5) if r.randf() < 0.45 else r.randf_range(21.5, 27.0)
			if x > 69.0:
				z = r.randf_range(4.8, 29.0)
			all.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), Station.TO * Vector3(x, 0, z)))
		_many(mesh, Mats.build(&"pebble"), all, false, 45.0)


func _many(mesh: Mesh, mat: Material, all: Array[Transform3D], shadow: bool, end := 0.0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, all[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.visibility_range_end = end
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
