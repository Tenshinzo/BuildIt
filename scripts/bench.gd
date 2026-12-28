class_name Bench
extends Node3D
## Die Werkbank in fünf Ausbaustufen. Je mehr die Mitspieler im Schnitt investiert haben, desto schöner.
## Maße: 2,2 m breit entlang x, Arbeitsfläche bei TOP, Rückseite bei z = +0,4. Vorn ist -z.

const TOP := 0.925
const NAMES: Array[String] = ["Trestle table", "Steel bench", "Workstation", "Pro station", "Future lab"]
## Ab welchem Anteil aller Upgrade-Preise die Stufe erreicht ist
const SHARES: Array[float] = [0.0, 0.04, 0.20, 0.45, 0.80]

var level := -1
var _model: Node3D
var _spin: Node3D                ## Hologramm des Bauwerks, dreht sich


# --- Stufe ---

## Durchschnitt aller Ausgaben der Mitspieler
static func invested(site: Site, crew: Array) -> float:
	var sum := 0.0
	for pid: int in crew:
		for u in Upgrades.LIST:
			if site.players.has(pid) and site.has(pid, u.id):
				sum += u.price
	return sum / maxf(1.0, crew.size())


static func goal(for_level: int) -> float:
	var all := 0.0
	for u in Upgrades.LIST:
		all += u.price
	return all * SHARES[for_level]


static func level_for(site: Site, crew: Array) -> int:
	var spent := invested(site, crew)
	var l := 0
	while l < SHARES.size() - 1 and spent >= goal(l + 1) - 0.5:
		l += 1
	return l


## Eine Zeile für das Fenster der Werkbank
static func status(site: Site, crew: Array) -> String:
	var l := level_for(site, crew)
	if l == SHARES.size() - 1:
		return "Level %d  %s" % [l + 1, NAMES[l]]
	return "Level %d  %s\n%s %s of %s for the next" % [l + 1, NAMES[l], "Team average" if crew.size() > 1 else "Invested", UiKit.euro(invested(site, crew)), UiKit.euro(ceilf(goal(l + 1)))]


# --- Aufbau ---

## Die Modelle stehen in blender/Baustelle/Werkbank.blend. Jede Stufe legt ihren Teil auf die vorigen dazu,
## nur die Klappböcke der ersten Stufe verschwinden wieder. Lampen und Werkzeuge kommen von hier.
func show_level(l: int) -> void:
	l = clampi(l, 0, SHARES.size() - 1)
	if l == level:
		return
	var grew := level >= 0 and l > level
	level = l
	if _model:
		_model.queue_free()
	_model = Node3D.new()
	add_child(_model)
	_spin = null
	if l == 0:
		_part("Stufe1")
		_lamp(Vector3(0.80, TOP + 0.25, -0.05), Color(1.0, 0.86, 0.66), 1.2, 5.0)
	else:
		var steel := _part("Stufe2")
		if l >= 3:
			for s in Blend.surfaces(steel.mesh, "Spiel_Schublade"):
				steel.set_surface_override_material(s, Mats.shell())
		_part("Lochwand_Loecher", false).visibility_range_end = 14.0
		_lamp(Vector3(-0.5, 1.80, 0.02), Color(1.0, 0.92, 0.80), 0.9, 3.8)
		_lamp(Vector3(0.5, 1.80, 0.02), Color(1.0, 0.92, 0.80), 0.9, 3.8)
	_tools()
	if l >= 2:
		_part("Stufe3")
		_part("Bildschirm", false)
		_part("Matte_Raster", false).visibility_range_end = 9.0
		_lamp(Vector3(0.62, 1.40, 0.02), Color(0.35, 0.68, 1.0), 0.45, 1.8)
	if l >= 3:
		_part("Stufe4")
		_lamp(Vector3(0, 2.25, -0.25), Color(1.0, 0.93, 0.82), 1.6, 5.5)
	if l >= 4:
		_part("Stufe5")
		_spin = _part("Hologramm", false)
		_spin.position = Vector3(0.05, TOP + 0.06, -0.13)
		_lamp(Vector3(0.05, TOP + 0.25, -0.2), Color(0.30, 0.68, 1.0), 0.6, 1.8)
	if grew and is_inside_tree():
		_model.scale = Vector3(1.0, 0.86, 1.0)
		create_tween().tween_property(_model, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _spin:
		_spin.rotate_y(delta * 0.5)


func _part(name: String, shadow := true) -> MeshInstance3D:
	return Blend.put(Blend.BENCH, name, _model, Transform3D(), shadow)


func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.light_specular = 0.05       # sonst spiegelt sich die Lampe als Punkt in der Lochwand
	l.light_volumetric_fog_energy = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 25.0
	_model.add_child(l)


func _tools() -> void:
	var flat := level == 0
	var spots := [
		[Plan.HAMMER, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.55, TOP + 0.026, 0.10)) if flat else Transform3D(Basis(), Vector3(-0.78, 1.72, 0.345 if level < 3 else 0.31))],
		[Plan.SAW, Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.14, TOP + 0.018, 0.14)) if flat else Transform3D(Basis(Vector3.BACK, -0.12), Vector3(-0.42 if level < 3 else -0.22, 1.52 if level < 3 else 1.44, 0.355 if level < 3 else 0.32))],
		[Plan.SCREW, Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.40, TOP + 0.024, -0.12)) if flat else Transform3D(Basis(), Vector3(0.08, 1.52, 0.345))],
	]
	for q in spots:
		var t := ToolModels.make(q[0], maxi(0, level - 1) if level > 1 else level)
		t.transform = q[1]
		_model.add_child(t)
