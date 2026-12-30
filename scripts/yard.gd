class_name Yard
extends Node3D
## Der Rand der Baustelle: Werkbank, Lager und später das Gerüst fürs Dach.
## Lager und Schilder stehen in blender/Baustelle/Lager.blend, hier kommen Schrift, Kollision und Licht dazu.

const NAMES: Array[String] = ["Stone", "Wood", "Screws"]
const USE_LAYER := 16
const TALL_SINK := 9.0
const SINK := 2.6                ## so lange fährt das Gerüst bis zum Boden hinunter
## Ort eines Ladeplatzes für die Markierung im Tutorial: Material 0 bis 2, "bench", "rack" oder "steel"
const SPOTS := {
	0: ["Stone", Vector3(2.55, 0, -2.3), 1.35],
	1: ["Wood", Vector3(2.8, 0, 0.6), 1.25],
	2: ["Screws", Vector3(2.65, 0, 3.0), 0.95],
	"bench": ["Workbench", Vector3(-2.9, 0, 0.0), 1.55],
	"rack": ["Glass", Vector3(-2.7, 0, 3.0), 1.0],
	"steel": ["Steel", STEEL + Vector3(0, 0, 0.9), 2.1],
}
const STEEL := Vector3(-2.75, 0, 6.0)       ## Mitte des Trägerregals, die Platten stehen dahinter
const SIGNS := {"Workbench": "Schild_Werkbank", "Stone": "Schild_Stein", "Wood": "Schild_Holz", "Screws": "Schild_Schrauben", "Glass": "Schild_Glas", "Steel": "Schild_Schrauben"}

var bench: StaticBody3D
var station: Bench               ## das Modell der Werkbank, wird mit den Investitionen schöner
var glass := true               ## Gestelle mit Scheiben und Stahl, nicht beim Vogelhaus
var lantern: OmniLight3D
var _scaffold: Node3D
var _tall := false               ## das hohe Gerüst am Bahnhof
var _coffee: Node3D              ## Kaffeetisch neben der Werkbank, sobald ihn jemand gekauft hat
var _ends: Node3D                ## Geländer am hinteren Ende, weicht den Aufzügen


func _ready() -> void:
	position = World.DEPOT
	_bench(Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.35), Vector3(-2.9, 0, 0.0)))
	_stones(Vector3(2.5, 0, -2.2))
	_wood(Vector3(2.8, 0, 0.6))
	_screw_crate(Vector3(2.6, 0, 3.0))
	if glass:
		_glass_rack(Vector3(-2.7, 0, 3.0))
		_steel_rack(STEEL)


func _put(m: Mesh, mat: Material, at := Transform3D(), parent: Node3D = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.transform = at
	parent.add_child(i)
	return i


func _usable(at: Transform3D, size: Vector3, key: String, value: int, layer := USE_LAYER | 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.transform = at
	b.collision_layer = layer
	b.collision_mask = 0
	if key:
		b.set_meta(key, value)
	add_child(b)
	return b


## Anzeigetafel: dunkler Bildschirm im Stahlrahmen, die Schrift leuchtet in der Farbe des Materials
func _sign(at: Vector3, text: String, color: Color, turn := -PI * 0.5) -> void:
	var x := Transform3D(Basis(Vector3.UP, turn), at)
	Blend.put(Blend.YARD, SIGNS[text], self, x)
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = UiKit.SIGN
		l.font_size = 88
		l.pixel_size = 0.0021
		l.outline_size = 0
		l.shaded = false
		l.modulate = color.lerp(Color.WHITE, 0.72)
		l.transform = x * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 1.735, side * 0.032))
		add_child(l)


func _bench(x: Transform3D) -> void:
	station = Bench.new()
	station.transform = x
	add_child(station)
	station.show_level(0)
	lantern = OmniLight3D.new()
	lantern.position = x * Vector3(0.55, 1.75, -0.55)
	lantern.light_color = Color(1.0, 0.84, 0.64)
	lantern.omni_range = 9.0
	lantern.light_energy = 2.0
	lantern.light_specular = 0.2
	lantern.shadow_enabled = true
	lantern.light_volumetric_fog_energy = 0.3
	add_child(lantern)
	bench = _usable(x.translated_local(Vector3(0, 0.95, 0.05)), Vector3(2.2, 1.9, 0.85), "bench", 1)
	_sign(x * Vector3(-1.75, 0, 0.1), "Workbench", Color(1.0, 0.75, 0.30), -PI * 0.5 + 0.35 + PI)


func set_coffee(on: bool) -> void:
	if on == (_coffee != null):
		return
	if not on:
		_coffee.queue_free()
		_coffee = null
		return
	var x := station.transform * Transform3D(Basis(), Vector3(1.65, 0, 0.05))
	_coffee = Node3D.new()
	add_child(_coffee)
	Blend.put(Blend.SITE, "Kaffeetisch", _coffee, x)
	_usable(x.translated_local(Vector3(0, 0.50, 0)), Vector3(0.75, 1.0, 0.45), "coffee", 1).reparent(_coffee)


func _store(name: String, at: Vector3) -> void:
	Blend.put(Blend.YARD, name, self, Transform3D(Basis(), at))


## Saubere Blöcke auf einer Stahlpalette, gesichert von einem Bügel
func _stones(at: Vector3) -> void:
	_store("Lager_Stein", at)
	_usable(Transform3D(Basis(), at + Vector3(0.08, 0.50, -0.13)), Vector3(1.6, 1.0, 1.0), "supply", 0)
	_sign(at + Vector3(1.18, 0, 0.0), "Stone", Mats.TONES[0])


## Kragarmregal mit geraden Balken und Dielen
func _wood(at: Vector3) -> void:
	_store("Lager_Holz", at)
	_usable(Transform3D(Basis(), at + Vector3(0, 0.60, 0)), Vector3(0.98, 1.20, 2.0), "supply", 1)
	_sign(at + Vector3(0.95, 0, 0.0), "Wood", Mats.TONES[1])


## Schrank mit schrägen Sichtkästen voller Schrauben
func _screw_crate(at: Vector3) -> void:
	_store("Lager_Schrauben", at)
	_usable(Transform3D(Basis(), at + Vector3(0.10, 0.65, 0)), Vector3(0.75, 1.30, 0.82), "supply", 2)
	_sign(at + Vector3(0.92, 0, 0.0), "Screws", Mats.TONES[2])


## Gestell mit Glasscheiben, je Griff nimmt man eine
func _glass_rack(at: Vector3) -> void:
	_store("Lager_Glas", at)
	for i in 4:
		var x := Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, PI * 0.5), at + Vector3(-0.12 + i * 0.09, 0.12, 0))
		_put(Panes.mesh(), Panes.material(), x).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_usable(Transform3D(Basis(), at + Vector3(0, 0.95, 0)), Vector3(0.75, 1.9, 0.95), "rack", Site.GLASS)
	_sign(at + Vector3(-0.2, 0, 0.95), "Glass", Mats.TONES[3], PI * 0.5)


## Regal mit Stahlträgern und dahinter ein Ständer mit Stahlplatten
func _steel_rack(at: Vector3) -> void:
	_put(Craft.mesh("steel_rack"), Craft.material("yard"), Transform3D(Basis(), at))
	var turn := Basis(Vector3.UP, PI * 0.5)
	for q: Array in [[0.43, -0.17], [0.43, 0.0], [0.43, 0.17], [0.89, -0.09], [0.89, 0.09], [1.05, 0.0]]:
		_put(Panes.mesh(Site.BEAM), Panes.material(Site.BEAM), Transform3D(turn, at + Vector3(q[1], q[0], 0)))
	_usable(Transform3D(Basis(), at + Vector3(0, 0.65, 0)), Vector3(0.85, 1.30, 2.64), "rack", Site.BEAM)
	var p := at + PLATES
	for i in 5:
		_put(Panes.mesh(Site.PLATE), Panes.material(Site.PLATE), Transform3D(Basis(Vector3.BACK, 0.12) * turn, p + Vector3(-0.10 + i * 0.07, 0.10, 0)))
	_usable(Transform3D(Basis(), p + Vector3(0, 0.72, 0)), Vector3(0.80, 1.44, 1.34), "rack", Site.PLATE)
	_sign(at + Vector3(-0.15, 0, -1.50), "Steel", STEEL_TONE, PI * 0.5)


const PLATES := Vector3(0.05, 0, 2.35)       ## hier steht der Plattenständer neben dem Regal


## Gestell beider Regale, nur zum Backen (tools/bake_craft.gd)
static func steel_rack(k: MeshKit) -> void:
	var paint := Craft.tone(Craft.LACQUER, 17)
	var dark := Craft.tone(Craft.LACQUER, 16)
	var iron := Craft.tone(Craft.DARK, 2)
	var beam := func(c: Vector3, long: float, axis: int, wide: float, deep: float, bas := Basis()) -> void:      # Doppel-T: zwei Flansche und ein Steg
		var s := Vector3(wide, wide, wide)
		s[axis] = long
		var out := 0 if axis != 0 else 1             # Richtung, in der die Flansche auseinanderliegen
		var web := s
		web[out] = deep - 0.012
		web[3 - axis - out] = 0.010
		k.box(c, web, bas, 0.001)
		for q: float in [-1.0, 1.0]:
			var f := s
			f[out] = 0.010
			var o := Vector3.ZERO
			o[out] = q * (deep * 0.5 - 0.005)
			k.box(c + bas * o, f, bas, 0.002)
	for z: float in [-0.95, 0.0, 0.95]:            # Kragarme
		k.tone = paint
		beam.call(Vector3(-0.32, 0.67, z), 1.14, 1, 0.09, 0.10)
		k.tone = dark
		beam.call(Vector3(0.02, 0.055, z), 0.82, 0, 0.12, 0.09)
		k.tone = iron
		k.box(Vector3(-0.32, 0.105, z), Vector3(0.18, 0.012, 0.16), Basis(), 0.002)
		for x: float in [-0.075, 0.075]:
			for y: float in [-0.055, 0.055]:
				Handcar._hex(k, Vector3(-0.32 + x, 0.111, z + y), Vector3.UP, 0.009)
		for x: float in [-0.36, 0.38]:
			k.box(Vector3(x, 0.005, z), Vector3(0.10, 0.010, 0.18), Basis(), 0.002)
			for q: float in [-0.075, 0.075]:
				Handcar._hex(k, Vector3(x, 0.010, z + q), Vector3.UP, 0.008)
		k.tone = paint
		k.box(Vector3(-0.32, 1.246, z), Vector3(0.10, 0.008, 0.10), Basis(), 0.002)
		for y: float in [0.40, 0.86]:
			k.tone = paint
			beam.call(Vector3(0.03, y, z), 0.60, 0, 0.07, 0.06)
			k.box(Vector3(-0.263, y, z), Vector3(0.014, 0.15, 0.10), Basis(), 0.003)
			k.box(Vector3(-0.20, y - 0.055, z), Vector3(0.14, 0.010, 0.05), Basis(Vector3.BACK, 0.65), 0.002)      # Knagge
			k.tone = dark
			k.box(Vector3(0.335, y + 0.03, z), Vector3(0.022, 0.12, 0.074), Basis(), 0.006)
			k.tone = Craft.tone(Craft.RUBBER, 7)
			k.box(Vector3(0.03, y + 0.031, z), Vector3(0.52, 0.006, 0.05), Basis(), 0.001)
			k.tone = iron
			for q: float in [-1.0, 1.0]:
				for r: float in [-0.055, 0.055]:
					Handcar._hex(k, Vector3(-0.256, y + r, z + q * 0.036), Vector3.RIGHT, 0.007)
	k.tone = paint
	for y: float in [0.24, 1.18]:
		k.box(Vector3(-0.375, y, 0), Vector3(0.012, 0.07, 1.99), Basis(), 0.002)
	k.tone = iron
	for s: float in [-1.0, 1.0]:                    # Zugstangen über Kreuz
		k.tube(PackedVector3Array([Vector3(-0.385, 0.28, -0.93 * s), Vector3(-0.385, 1.14, 0.93 * s)]), 0.007, 8)
		for y: float in [0.24, 1.18]:
			for q: float in [-0.03, 0.03]:
				Handcar._hex(k, Vector3(-0.381, y, s * 0.95 + q), Vector3.LEFT, 0.008)
	# Ständer für die Platten
	for z: float in [-0.45, 0.45]:
		k.tone = dark
		beam.call(PLATES + Vector3(0, 0.05, z), 0.70, 0, 0.10, 0.09)
		k.tone = paint
		beam.call(PLATES + Vector3(-0.26, 0.55, z), 1.0, 1, 0.07, 0.06, Basis(Vector3.BACK, 0.12))
		k.box(PLATES + Vector3(-0.27, 0.17, z), Vector3(0.10, 0.012, 0.06), Basis(Vector3.BACK, 0.9), 0.002)
		k.tone = dark
		k.box(PLATES + Vector3(0.31, 0.13, z), Vector3(0.05, 0.10, 0.10), Basis(), 0.008)
		k.tone = Craft.tone(Craft.RUBBER, 7)
		k.box(PLATES + Vector3(0.02, 0.098, z), Vector3(0.52, 0.008, 0.07), Basis(), 0.002)
		k.tone = iron
		for x: float in [-0.31, 0.31]:
			Handcar._hex(k, PLATES + Vector3(x, 0.095 if x < 0.0 else 0.18, z), Vector3.UP, 0.009)
	k.tone = paint
	for y: float in [0.45, 0.98]:
		k.box(PLATES + Vector3(-0.29 - (y - 0.55) * 0.12, y, 0), Vector3(0.030, 0.06, 0.90), Basis(Vector3.BACK, 0.12), 0.006)


const STEEL_TONE := Color(0.62, 0.74, 0.88)


## Zwei Gerüste mit Treppe an den Traufseiten, damit das Dach ohne Jetpack erreichbar ist
func raise_scaffold(station := false, towers := false) -> void:
	if _scaffold:
		return
	_scaffold = Node3D.new()
	_scaffold.position = -World.DEPOT
	add_child(_scaffold)
	_ends = Node3D.new()
	_scaffold.add_child(_ends)
	_tall = station
	if station:
		_scaffold.transform = Transform3D(Basis(), -World.DEPOT) * Station.TO
		_station_scaffold()
		if towers:
			_towers()
		return
	var rail := MeshKit.new()
	var wood := MeshKit.new()
	var steel := MeshKit.new()
	var joints := {"rig_lock": [], "rig_clamp": [], "rig_foot": []}
	var y := 1.9
	for s: float in [-1.0, 1.0]:
		var a := 3.12
		var b := 4.22
		for z in [-3.1, -1.05, 1.05, 3.1]:
			steel.tube(MeshKit.seg(Vector3(s * a, RigParts.FOOT, z), Vector3(s * a, y - 0.03, z)), 0.028, 10)
			steel.tube(MeshKit.seg(Vector3(s * b, RigParts.FOOT, z), Vector3(s * b, y + 1.07, z)), 0.028, 10)
			for x: float in [a, b]:
				joints.rig_foot.append(Transform3D(Basis(), Vector3(s * x, 0, z)))
				joints.rig_lock.append(Transform3D(Basis(), Vector3(s * x, y - 0.05, z)))
			for h: float in [0.55, 1.03]:
				joints.rig_clamp.append(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * b, y + h, z)))
			steel.tube(MeshKit.seg(Vector3(s * (a - 0.05), y - 0.05, z), Vector3(s * (b + 0.05), y - 0.05, z)), 0.024, 8)
		for h: float in [0.55, 1.03]:
			steel.tube(MeshKit.seg(Vector3(s * b, y + h, -3.15), Vector3(s * b, y + h, 3.15)), 0.022, 8)
			rail.tube(MeshKit.seg(Vector3(s * a, y + h, -3.1), Vector3(s * b, y + h, -3.1)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(s * a, y, -3.1), Vector3(s * a, y + 1.05, -3.1)), 0.022, 8)
		steel.box(Vector3(s * (b - 0.032), y + 0.095, 0), Vector3(0.022, 0.14, 6.3), Basis(), 0.003)      # Bordbrett
		for z: float in [-3.185, 0.0, 3.185]:          # Stahlkappen an den Bohlen
			steel.box(Vector3(s * (a + 0.5525), y, z), Vector3(1.095, 0.051, 0.036), Basis(), 0.002)
		for q in [[-3.1, -1.05], [1.05, 3.1]]:
			steel.tube(MeshKit.seg(Vector3(s * b, 0.1, q[0]), Vector3(s * b, y, q[1])), 0.020, 8)
		for i in 4:
			wood.box(Vector3(s * (a + 0.14 + i * 0.275), y, 0), Vector3(0.265, 0.045, 6.4), Basis(), 0.006, Vector2(i * 0.6, i * 1.7 + s))
		var run := 2.6
		for i in 9:
			var t := (i + 0.5) / 9.0
			wood.box(Vector3(s * (a + b) * 0.5, y * (1.0 - t), 3.2 + run * t), Vector3(0.86, 0.04, 0.27), Basis(), 0.005, Vector2(i, s))
		var pitch := atan2(y, run)
		for x: float in [a + 0.10, b - 0.10]:
			wood.box(Vector3(s * x, y * 0.5 - 0.06, 3.2 + run * 0.5), Vector3(0.05, 0.20, sqrt(y * y + run * run)), Basis(Vector3.RIGHT, pitch), 0.008)
		steel.tube(MeshKit.seg(Vector3(s * b, 1.0, 3.2 + run), Vector3(s * b, y + 1.03, 3.15)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(s * b, 0.0, 3.2 + run), Vector3(s * b, 1.0, 3.2 + run)), 0.022, 8)
		_wall(Vector3(s * (a + b) * 0.5, y, 0), Vector3(1.16, 0.05, 6.4))
		_wall(Vector3(s * (b + 0.03), y + 0.55, 0), Vector3(0.05, 1.1, 6.4), Basis(), true)
		_wall(Vector3(s * (a + b) * 0.5, y + 0.55, -3.15), Vector3(1.16, 1.1, 0.05), Basis(), true, _ends)
		_wall(Vector3(s * (a + b) * 0.5, y * 0.5, 3.2 + run * 0.5), Vector3(0.90, 0.05, sqrt(y * y + run * run) + 0.1), Basis(Vector3.RIGHT, pitch))
	_put(wood.mesh(), Mats.build(&"oak"), Transform3D(), _scaffold)
	_put(steel.mesh(), Mats.bright(), Transform3D(), _scaffold)
	_put(rail.mesh(), Mats.bright(), Transform3D(), _ends)
	_joints(joints)


## Knoten, Kupplungen und Fußplatten des Gerüsts
func _joints(all: Dictionary) -> void:
	for name: String in all:
		_scaffold.add_child(Craft.many(name, all[name]))


## Das Dach ist fertig: Die Gerüste versinken im Boden. Sie tragen dabei weiter, wer noch daraufsteht, fährt mit hinunter.
func drop_scaffold() -> void:
	if _scaffold == null:
		return
	var gone := _scaffold
	_scaffold = null
	_ends = null
	var t := gone.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if _tall:
		t.tween_property(gone, "position:y", gone.position.y - 10.8, TALL_SINK)
	else:
		t.tween_property(gone, "position:y", gone.position.y - 3.2, SINK * 3.2 / 1.95)
	t.tween_callback(gone.queue_free)


## Rund um das Empfangsgebäude: drei Ebenen, an der Stirnseite zum Lager hin eine lange Treppe mit Absätzen. Maße im Levelplan.
func _station_scaffold() -> void:
	var wood := MeshKit.new()
	var steel := MeshKit.new()
	var rail := MeshKit.new()
	var joints := {"rig_lock": [], "rig_clamp": [], "rig_foot": []}
	var a := Rect2(Station.HOUSE_X.x - 0.25, Station.HOUSE_Z.x - 0.25, 14.5, 38.5)      # innen
	var b := a.grow(1.2)                                                             # außen
	var lane := b.position.y - 1.0           # Außenkante der Treppe
	var top: float = Station.DECKS[2]
	# Stangen, innen und außen, dazwischen Querrohre
	var feet := []
	for i in 11:
		var z := lerpf(a.position.y, a.end.y, i / 10.0)
		feet.append([Vector2(a.position.x, z), Vector2(b.position.x, z)])
		feet.append([Vector2(a.end.x, z), Vector2(b.end.x, z)])
	for i in 5:
		var x := lerpf(a.position.x, a.end.x, i / 4.0)
		feet.append([Vector2(x, a.position.y), Vector2(x, b.position.y)])
		feet.append([Vector2(x, a.end.y), Vector2(x, b.end.y)])
	var gate := 17.0                 # vor beiden Toren bleibt unter der ersten Ebene alles frei
	for q: Array in feet:
		var low: float = Station.DECKS[0] - 0.06 if is_equal_approx(q[0].y, gate) else RigParts.FOOT
		var u := Vector3(q[0].x, low, q[0].y)
		var v := Vector3(q[1].x, low, q[1].y)
		steel.tube(MeshKit.seg(u, u * Vector3(1, 0, 1) + Vector3.UP * top), 0.028, 8)
		steel.tube(MeshKit.seg(v, v * Vector3(1, 0, 1) + Vector3.UP * (top + 1.05)), 0.028, 8)
		u.y = 0.0
		v.y = 0.0
		var turn := Basis(Vector3.UP, atan2(u.z - v.z, v.x - u.x))
		if low == RigParts.FOOT:
			joints.rig_foot.append_array([Transform3D(Basis(), u), Transform3D(Basis(), v)])
		for y: float in Station.DECKS:
			for at: Vector3 in [u, v]:
				joints.rig_lock.append(Transform3D(turn, at + Vector3.UP * (y - 0.06)))
			for h: float in [0.55, 1.03]:
				joints.rig_clamp.append(Transform3D(turn * Basis(Vector3.UP, PI * 0.5), v + Vector3.UP * (y + h)))
			steel.tube(MeshKit.seg(u + Vector3.UP * (y - 0.06), v + Vector3.UP * (y - 0.06)), 0.024, 6)
	for x: float in [b.position.x, b.end.x]:
		for l in 3:
			var y0: float = 0.1 if l == 0 else Station.DECKS[l - 1]
			for i: int in [0, 3, 6, 9]:         # nie vor den Toren, die liegen in den Feldern 4 und 5
				steel.tube(MeshKit.seg(Vector3(x, y0, lerpf(a.position.y, a.end.y, i / 10.0)), Vector3(x, Station.DECKS[l], lerpf(a.position.y, a.end.y, (i + 1) / 10.0))), 0.020, 6)
	# Treppe: jede Stufe führt weiter nach links, dazwischen Absätze auf Höhe der Ebenen
	var flights := [[1.0, -3.4], [-4.6, -9.0], [-10.2, -14.6]]
	var rests := [[-4.6, -3.4], [-10.2, -9.0], [b.position.x, -14.6]]
	for l in 3:
		var y: float = Station.DECKS[l]
		for i in 4:
			var o := 0.15 + i * 0.30
			for x: float in [a.position.x - o, a.end.x + o]:
				for k in 4:
					if i == 0:                                      # Stahlkappen, wo zwei Bohlen aneinanderstoßen
						steel.box(Vector3(x + signf(x - a.get_center().x) * 0.45, y - 0.022, lerpf(b.position.y, b.end.y, k / 4.0)), Vector3(1.19, 0.050, 0.050), Basis(), 0.0)
					wood.box(Vector3(x, y - 0.022, lerpf(b.position.y, b.end.y, (k + 0.5) / 4.0)), Vector3(0.29, 0.045, b.size.y / 4.0 - 0.01), Basis(), 0.006, Vector2(i * 0.6 + k, i * 1.7 + x))
			for z: float in [a.position.y - o, a.end.y + o]:
				for k in 3:
					wood.box(Vector3(lerpf(a.position.x, a.end.x, (k + 0.5) / 3.0), y - 0.022, z), Vector3(a.size.x / 3.0 - 0.01, 0.045, 0.29), Basis(), 0.006, Vector2(i * 0.6 + k, i * 1.3 + z))
		for x: float in [a.position.x - 0.6, a.end.x + 0.6]:
			_wall(Vector3(x, y - 0.025, 17.0), Vector3(1.2, 0.05, b.size.y))
		for z: float in [a.position.y - 0.6, a.end.y + 0.6]:
			_wall(Vector3(-7.0, y - 0.025, z), Vector3(a.size.x, 0.05, 1.2))
		var r: Array = rests[l]
		var mid: float = (r[0] + r[1]) * 0.5
		wood.box(Vector3(mid, y - 0.022, lane + 0.5), Vector3(r[1] - r[0], 0.045, 0.98), Basis(), 0.006)
		_wall(Vector3(mid, y - 0.025, lane + 0.5), Vector3(r[1] - r[0], 0.05, 1.0))
		for x: float in r:
			steel.tube(MeshKit.seg(Vector3(x, 0, lane + 0.03), Vector3(x, y + 1.03, lane + 0.03)), 0.028, 8)
		_rail(steel, Vector3(r[0], y, lane), Vector3(r[1], y, lane))
		if l == 2:
			_rail(steel, Vector3(r[0], y, lane), Vector3(r[0], y, b.position.y))
		# Außengeländer, mit Lücken am Absatz und am Aufzug
		_rail(steel, Vector3(b.position.x, y, b.position.y), Vector3(b.position.x, y, b.end.y))
		_rail(steel, Vector3(b.end.x, y, a.position.y), Vector3(b.end.x, y, b.end.y))
		_rail(steel, Vector3(b.position.x, y, b.end.y), Vector3(b.end.x, y, b.end.y))
		_rail(steel, Vector3(r[1], y, b.position.y), Vector3(b.end.x, y, b.position.y))
		if r[0] > b.position.x:
			_rail(steel, Vector3(b.position.x, y, b.position.y), Vector3(r[0], y, b.position.y))
		_rail(rail, Vector3(b.end.x, y, b.position.y), Vector3(b.end.x, y, a.position.y), _ends)
		# Stufen
		var y0: float = 0.0 if l == 0 else Station.DECKS[l - 1]
		var x0: float = flights[l][0]
		var run: float = x0 - flights[l][1]
		var rise := y - y0
		for i in 14:
			var t := (i + 0.5) / 14.0
			wood.box(Vector3(x0 - run * t, y0 + rise * (i + 1) / 14.0 - 0.022, lane + 0.5), Vector3(0.30, 0.04, 0.86), Basis(), 0.005, Vector2(i, l))
		var pitch := atan2(rise, run)
		var turn := Basis(Vector3.BACK, -pitch)
		for z: float in [lane + 0.08, lane + 0.92]:
			wood.box(Vector3(x0 - run * 0.5, y0 + rise * 0.5 - 0.08, z), Vector3(Vector2(run, rise).length(), 0.20, 0.05), turn, 0.008)
		steel.tube(MeshKit.seg(Vector3(x0, y0 + 1.0, lane + 0.03), Vector3(x0 - run, y + 1.0, lane + 0.03)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(x0, y0, lane + 0.03), Vector3(x0, y0 + 1.0, lane + 0.03)), 0.022, 8)
		_wall(Vector3(x0 - run * 0.5, y0 + rise * 0.5 - 0.025, lane + 0.5), Vector3(Vector2(run, rise).length() + 0.06, 0.05, 0.98), turn)
		_wall(Vector3(x0 - run * 0.5, y0 + rise * 0.5 + 0.5, lane), Vector3(Vector2(run, rise).length(), 1.0, 0.05), turn, true)
	_put(wood.mesh(), Mats.build(&"oak"), Transform3D(), _scaffold)
	_put(steel.mesh(), Mats.bright(), Transform3D(), _scaffold)
	_put(rail.mesh(), Mats.bright(), Transform3D(), _ends)
	_joints(joints)


## Kleine Treppentürme an den Bahnsteigdächern, damit man Stahl hinauftragen kann
func _towers() -> void:
	var wood := MeshKit.new()
	var steel := MeshKit.new()
	var base := Station.TOP
	var deck := Station.TOWER_LONG.x
	var run := Station.TOWER_LONG.y
	for t in Station.TOWERS:
		var top := Station.tower_top(t.z)
		var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(t.x + t.y * (x + 0.10), y, t.z + z)
		for i in 4:
			wood.box(at.call(deck * 0.5, top - 0.022, -0.375 + i * 0.25), Vector3(deck, 0.045, 0.24), Basis(), 0.006, Vector2(i * 0.6, t.x))
		_wall(at.call(deck * 0.5, top - 0.025, 0.0), Vector3(deck, 0.05, 1.0))
		for z: float in [-0.5, 0.5]:
			for x: float in [0.03, deck - 0.03]:
				steel.tube(MeshKit.seg(at.call(x, base, z), at.call(x, top + 1.03, z)), 0.028, 8)
			steel.tube(MeshKit.seg(at.call(0.03, base + 0.15, z), at.call(deck - 0.03, top - 0.1, z)), 0.020, 6)
			_rail(steel, at.call(0.0, top, z), at.call(deck, top, z))
		var rise := top - base
		var long := Vector2(run, rise).length()
		var turn := Basis(Vector3.BACK, -atan2(rise, run) * t.y)
		for i in 15:
			var u := (i + 0.5) / 15.0
			wood.box(at.call(deck + run * (1.0 - u), base + rise * (i + 1) / 15.0 - 0.022, 0.0), Vector3(0.28, 0.04, 0.90), Basis(), 0.005, Vector2(i, t.z))
		_wall(at.call(deck + run * 0.5, base + rise * 0.5 - 0.025, 0.0), Vector3(long + 0.06, 0.05, 0.98), turn)
		for z: float in [-0.47, 0.47]:
			wood.box(at.call(deck + run * 0.5, base + rise * 0.5 - 0.08, z), Vector3(long, 0.20, 0.05), turn, 0.008)
			steel.tube(MeshKit.seg(at.call(deck, top + 1.0, z), at.call(deck + run, base + 1.0, z)), 0.022, 8)
			steel.tube(MeshKit.seg(at.call(deck + run, base, z), at.call(deck + run, base + 1.0, z)), 0.022, 8)
			_wall(at.call(deck + run * 0.5, base + rise * 0.5 + 0.5, signf(z) * 0.5), Vector3(long, 1.0, 0.05), turn, true)
	_put(wood.mesh(), Mats.build(&"oak"), Transform3D(), _scaffold)
	_put(steel.mesh(), Mats.bright(), Transform3D(), _scaffold)


## Geländer aus zwei Rohren samt Kollision
func _rail(m: MeshKit, from: Vector3, to: Vector3, node: Node3D = _scaffold) -> void:
	for h: float in [0.55, 1.03]:
		m.tube(MeshKit.seg(from + Vector3.UP * h, to + Vector3.UP * h), 0.022, 8)
	var side := (to - from).abs()          # Bordbrett
	m.box((from + to) * 0.5 + Vector3.UP * 0.075, Vector3(maxf(side.x, 0.022), 0.14, maxf(side.z, 0.022)), Basis(), 0.003)
	_wall((from + to) * 0.5 + Vector3.UP * 0.55, (to - from).abs() + Vector3(0.05, 1.1, 0.05), Basis(), true, node)


## Platz für die Aufzüge machen
func open_ends() -> void:
	if _ends:
		_ends.queue_free()
		_ends = null


func _wall(at: Vector3, size: Vector3, b := Basis(), railing := false, to: Node3D = _scaffold) -> void:
	var body := StaticBody3D.new()
	if railing:              # hält beim Gehen auf, springen darf man darüber
		body.set_meta("railing", true)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	body.add_child(c)
	body.transform = Transform3D(b, at)
	body.collision_mask = 0
	to.add_child(body)
