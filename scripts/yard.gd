class_name Yard
extends Node3D
## Der Rand der Baustelle: Werkbank, Lager und später das Gerüst fürs Dach.
## Lager und Schilder stehen in blender/Baustelle/Lager.blend, hier kommen Schrift, Kollision und Licht dazu.

const NAMES: Array[String] = ["Stone", "Wood", "Screws"]
const USE_LAYER := 16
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
	var frame := MeshKit.new()
	var feet := MeshKit.new()
	for z: float in [-0.95, 0.0, 0.95]:            # Kragarme
		frame.box(at + Vector3(-0.32, 0.62, z), Vector3(0.09, 1.24, 0.10), Basis(), 0.008)
		feet.box(at + Vector3(0.02, 0.05, z), Vector3(0.82, 0.10, 0.12), Basis(), 0.01)
		for y: float in [0.40, 0.86]:
			frame.box(at + Vector3(0.02, y, z), Vector3(0.62, 0.06, 0.07), Basis(), 0.008)
			feet.box(at + Vector3(0.335, y + 0.03, z), Vector3(0.022, 0.12, 0.07), Basis(), 0.006)
	for y: float in [0.24, 1.18]:
		frame.box(at + Vector3(-0.32, y, 0), Vector3(0.05, 0.06, 1.96), Basis(), 0.008)
	var turn := Basis(Vector3.UP, PI * 0.5)
	for q: Array in [[0.43, -0.17], [0.43, 0.0], [0.43, 0.17], [0.89, -0.09], [0.89, 0.09], [1.05, 0.0]]:
		_put(Panes.mesh(Site.BEAM), Panes.material(Site.BEAM), Transform3D(turn, at + Vector3(q[1], q[0], 0)))
	_usable(Transform3D(Basis(), at + Vector3(0, 0.65, 0)), Vector3(0.85, 1.30, 2.64), "rack", Site.BEAM)
	var p := at + Vector3(0.05, 0, 2.35)
	for z: float in [-0.45, 0.45]:
		feet.box(p + Vector3(0, 0.05, z), Vector3(0.70, 0.10, 0.10), Basis(), 0.01)
		frame.box(p + Vector3(-0.26, 0.55, z), Vector3(0.06, 1.0, 0.07), Basis(Vector3.BACK, 0.12), 0.008)
		feet.box(p + Vector3(0.31, 0.13, z), Vector3(0.05, 0.10, 0.10), Basis(), 0.008)
	frame.box(p + Vector3(-0.31, 0.98, 0), Vector3(0.05, 0.06, 1.0), Basis(), 0.008)
	for i in 5:
		_put(Panes.mesh(Site.PLATE), Panes.material(Site.PLATE), Transform3D(Basis(Vector3.BACK, 0.12) * turn, p + Vector3(-0.10 + i * 0.07, 0.10, 0)))
	_usable(Transform3D(Basis(), p + Vector3(0, 0.72, 0)), Vector3(0.80, 1.44, 1.34), "rack", Site.PLATE)
	_put(frame.mesh(), Mats.safety())
	_put(feet.mesh(), Mats.graphite())
	_sign(at + Vector3(-0.15, 0, -1.50), "Steel", STEEL_TONE, PI * 0.5)


const STEEL_TONE := Color(0.62, 0.74, 0.88)


## Zwei Gerüste mit Treppe an den Traufseiten, damit das Dach ohne Jetpack erreichbar ist
func raise_scaffold() -> void:
	if _scaffold:
		return
	_scaffold = Node3D.new()
	_scaffold.position = -World.DEPOT
	add_child(_scaffold)
	_ends = Node3D.new()
	_scaffold.add_child(_ends)
	var rail := MeshKit.new()
	var wood := MeshKit.new()
	var steel := MeshKit.new()
	var y := 1.9
	for s: float in [-1.0, 1.0]:
		var a := 3.12
		var b := 4.22
		for z in [-3.1, -1.05, 1.05, 3.1]:
			steel.tube(MeshKit.seg(Vector3(s * a, 0, z), Vector3(s * a, y, z)), 0.028, 10)
			steel.tube(MeshKit.seg(Vector3(s * b, 0, z), Vector3(s * b, y + 1.05, z)), 0.028, 10)
			steel.tube(MeshKit.seg(Vector3(s * (a - 0.05), y - 0.05, z), Vector3(s * (b + 0.05), y - 0.05, z)), 0.024, 8)
		for h: float in [0.55, 1.03]:
			steel.tube(MeshKit.seg(Vector3(s * b, y + h, -3.15), Vector3(s * b, y + h, 3.15)), 0.022, 8)
			rail.tube(MeshKit.seg(Vector3(s * a, y + h, -3.1), Vector3(s * b, y + h, -3.1)), 0.022, 8)
		steel.tube(MeshKit.seg(Vector3(s * a, y, -3.1), Vector3(s * a, y + 1.05, -3.1)), 0.022, 8)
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


## Das Dach ist fertig: Die Gerüste versinken im Boden. Sie tragen dabei weiter, wer noch daraufsteht, fährt mit hinunter.
func drop_scaffold() -> void:
	if _scaffold == null:
		return
	var gone := _scaffold
	_scaffold = null
	_ends = null
	var t := gone.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(gone, "position:y", gone.position.y - 3.2, SINK * 3.2 / 1.95)
	t.tween_callback(gone.queue_free)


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
