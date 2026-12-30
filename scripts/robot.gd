class_name Robot
extends Node3D
## Die Spielfigur: ein freundliches Robo-Skelett mit Bauhelm. Blickt nach -Z, steht mit den Füßen auf 0.
## Die Bewegung ist berechnet: Füße und Hände bekommen Ziele, Knie und Ellbogen ergeben sich daraus.
## Wer die Figur steuert, setzt die Werte unten und ruft animate() auf.

const COLORS: Array[Color] = [Color(1.0, 0.68, 0.04), Color(0.90, 0.12, 0.07), Color(0.06, 0.36, 0.95), Color(0.12, 0.66, 0.20),
	Color(0.95, 0.94, 0.90), Color(0.98, 0.28, 0.62), Color(0.45, 0.17, 0.85), Color(0.04, 0.72, 0.74)]
const COLOR_NAMES: Array[String] = ["Yellow", "Red", "Blue", "Green", "White", "Pink", "Purple", "Turquoise"]

## Knochen -> Teil in Figur.blend. Arme und Beine gibt es dort einmal, sie werden auf beiden Seiten benutzt.
const BONES := {"pelvis": "Becken", "chest": "Brust", "head": "Kopf", "upper0": "Oberarm_links", "lower0": "Unterarm_links",
	"thigh0": "Oberschenkel", "thigh1": "Oberschenkel", "shin0": "Schienbein", "shin1": "Schienbein", "foot0": "Fuss", "foot1": "Fuss"}
const HIP := 0.86
const HIP_X := 0.095
const THIGH := 0.42
const SHIN := 0.40
const ANKLE := 0.07
const SHOULDER := Vector3(0.215, 0.44, 0.0)     ## vom Becken aus
const UPPER := 0.27
const LOWER := 0.27
const TOOL_SIZE := 1.2
const LEAP_READY := 0.14         ## Anteil eines Sprungs, in dem die Figur noch am Boden in die Hocke geht
const KNEEL := 0.52              ## um so viel sinken die Augen beim Knien
const HANG_ROPE := 1.985         ## Höhe des Seils über den Füßen beim Hängen
const HAUL := Vector3(0, 0.74, -0.52)    ## Ursprung einer getragenen Materialkiste im Raum der Figur

var velocity := Vector3.ZERO     ## im Raum der Figur
var grounded := true
var pitch := 0.0                 ## Blick nach oben oder unten
var stunned := false
var climbing := false            ## zieht sich gerade an einer Kante hoch
var tool := 0
var tier := 0
var action := -1                 ## -1 nichts, sonst das arbeitende Werkzeug
var talking := false
var swing := 9.0                 ## Zeit seit dem letzten Hammerschlag
var carry := false               ## hält Glas oder Stahl, setzt panes.gd
var load_kind := Site.GLASS      ## was davon
var load_hands := Panes.hands(Site.GLASS)      ## wo die Hände es halten
var pane := Transform3D()        ## wo sie gerade ist, im Raum der Figur
var hold := Transform3D(Basis(), Vector3(0, 0.22, -0.42))       ## wo sie beim Tragen hingehört
var grip_at := Vector3.INF       ## fester Platz der rechten Hand (im Raum der Figur), für den eigenen Schatten

var spot: Array[Vector3] = []    ## Arbeitsstelle, Normale und Richtung (Welt), dort liegt das Werkzeug auf
var through := false             ## Längsschnitt, das Sägeblatt steckt im Brett
var swap := 0.0                  ## Werkzeugwechsel, läuft von 1 auf 0
var jet := 0.0                   ## Schub des Jetpacks, 0 bis 1
var hover := false               ## schwebt auf der Stelle
var aloft := false               ## und zwar etwas Großes über dem Kopf
var haul := false                ## trägt eine Materialkiste vor dem Bauch, zeichnet gear.gd bei HAUL
var hang := false                ## hängt an der Seilrutsche, das Seil läuft HANG_ROPE über den Füßen
var drink := 0.0                 ## Verlauf von 0 bis 1, dazwischen ist der Becher am Mund
var unroll := -1.0               ## Verlauf der Blaupause (MapRoll.progress), solange sie daran kniet, sonst -1
var map_out := false             ## die Karte liegt am Boden, am Gürtel fehlt sie dann
var hook := Vector3.INF          ## Seilhaken in der Welt, INF ist keiner
var rifle := false               ## hält das Schubsgewehr im Anschlag
var welding := false             ## Schweiß-Set in der linken Hand, Brenner in der rechten, Visier am Helm
var arc := false                 ## der Lichtbogen brennt an spot, das Visier ist unten
var hose_end := Vector3.INF      ## eigene Figur: dort (Welt) endet der Schlauch, sonst am Brenner
var on_air := false              ## spricht ins Funkgerät: Lämpchen an, linke Hand am Gerät
var smoking := false             ## Pause: raucht eine, sobald die linke Hand frei ist
var throwing := 0.0              ## Weitwurf, läuft von 1 auf 0
var warp := 0.0                  ## Verlauf des Rückrufs, 0 bis 1
var boots := false:              ## Helfer-Robo: Düsen in den Füßen, eigene Haltung in der Luft und beim Landen
	set(v):
		if v and not boots:
			_put_boots()
		boots = v
var thrust := 0.0                ## Schub der Fußdüsen, 0 bis 1. Am Boden heißt er: gleich geht es los
var eye := Vector3(0, 1.66, 0)   ## Augen im Raum der Figur

var ledge: Array[Vector3] = []:  ## steigt gerade eine Stufe: unten, oben (Welt) und der Verlauf, siehe Field.along
	set(v):
		ledge = v
		if not v.is_empty():
			_ledge_at = v
var _ledge_at: Array[Vector3] = []
var _ledge := 0.0

var _arm := Arm.new()
var _left: MeshInstance3D
var _gear: Array[Node3D] = []    ## alles, was von Upgrades kommt
var _belt: Array[Node3D] = [null, null, null]
var _gear_key := ""
var _wear_wait := 0.0
var _shadow_layer := 0           ## eigene Figur: Oberkörper nur als Schatten
var _spin := 0.0
var _p := {}                     ## Name -> Node3D
var _helmet: MeshInstance3D
var _eyes: Node3D
var _dizzy: Node3D
var _mouth: Node3D
var _stars: Node3D
var _tool: Node3D
var _tool_key := -1
var _phase := 0.0
var _time := randf() * 10.0
var _walk := 0.0
var _air := 0.0
var _sit := 0.0
var _climb := 0.0
var _squash := 0.0
var _was_grounded := true
var _work := 0.0
var _hand := [Vector3.ZERO, Vector3.ZERO]
var _started := false
var _carried := false
var _tiers: Array = [0, 0, 0]
var _in_hand := 0                ## Werkzeug in der Hand, beim Wechsel erst noch das alte
var _last_tool := 0
var _old_tool := 0
var _fly := 0.0
var _hang := 0.0
var _kneel := 0.0
var _pinched := false
var _jets: Array[Node3D] = []    ## Flammen unter den Füßen
var _soar := 0.0
var _rise := 0.0                 ## 1 steigt, 0 fällt
var _crouch := 0.0
var _land := 0.0
var _landing := 0.0
var _map: Node3D                 ## Blaupause am Gürtel, solange sie nicht ausgerollt ist
var _flames: Array[Node3D] = []
var _radio_lamp: Node3D
var _radio: Array[Node3D] = []   ## Funkgerät und Lämpchen, sonst an der Brust, beim Sprechen in der linken Hand
var _talk := 0.0                 ## 0 Gerät an der Brust, 1 am Mund
var _idle := 0.0                 ## steht herum: verlagert das Gewicht und schaut sich um
var _smoke := 0.0                ## 1 heißt: Die linke Hand gehört der Zigarette
var _puff := 0.0                 ## Sekunden seit dem Anzünden
var _cig: Cigarette
var _nod := 0.0                  ## beide Hände voll: nur der Kopf neigt sich zum Gerät
var _torch := Transform3D()      ## Schweißbrenner im Raum der Figur
var _hose: Weld.Hose
var _flash: Weld.Flash
var _lid := 0.0                  ## Visier: 0 hochgeklappt, 1 vor dem Gesicht
var _gun := Transform3D()        ## Schubsgewehr im Raum der Figur
var _visor: Node3D
var _box: Node3D                 ## Schwebekiste, folgt mit etwas Abstand
var _box_at := Transform3D()
var _props := {}                 ## Name -> Node3D: Becher, Haken, Seil, Seilrolle
var _arm_shown := false


func _init(color := COLORS[0]) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for key: String in BONES:
		var n := Node3D.new()
		add_child(n)
		_p[key] = n
		_show(n, part(BONES[key]))
	_left = _show(_p.lower0, part("Hand_links"))
	add_child(_arm)
	_show(_p.pelvis, part("Guertel"))
	_helmet = _show(_p.head, part("Helm"))
	set_color(color)
	_eyes = _show(_p.head, part("Augen"))
	_mouth = _show(_p.head, part("Mund"))
	_dizzy = _show(_p.head, part("Benommen"))
	_dizzy.visible = false
	_stars = Node3D.new()
	_stars.visible = false
	add_child(_stars)
	for i in 4:
		var s := _show(_stars, part("Stern"))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 0.27


func set_color(c: Color) -> void:
	var m := Mats.paint(c, 0.28)
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	for i in _helmet.mesh.get_surface_count():
		var now := _helmet.mesh.surface_get_material(i)
		if now and now.resource_name == "Spiel_Helmfarbe":
			_helmet.set_surface_override_material(i, m)


## Die eigene Figur: Körper und linken Arm sieht man beim Blick nach unten. Der Kopf und der rechte Arm werfen
## nur Schatten, den rechten zeichnet worker.gd genau am Werkzeug.
func first_person(layer: int) -> void:
	_shadow_layer = layer
	_stars.queue_free()
	_stars = null
	_dress(self)


func _dress(n: Node) -> void:
	if _shadow_layer == 0:
		return
	var hidden: bool = _p.head.is_ancestor_of(n) or _arm.is_ancestor_of(n)
	if n is MeshInstance3D:
		n.layers = _shadow_layer
		if hidden:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for c in n.get_children():
		_dress(c)


static func _show(n: Node3D, mesh: Mesh, mat: Material = null) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.add_child(i)
	return i


# --- Modell ---

## Alle Teile der Figur stehen in blender/Figur/Figur.blend, jedes mit dem Gelenk als Ursprung.
static func part(name: String) -> Mesh:
	return Blend.parts(Blend.FIGURE)[name]


## Was Upgrades und Bewegungen dazugeben
static func gear(name: String) -> Mesh:
	return Blend.parts(Blend.GEAR)[name]


static var _fire: ShaderMaterial


static func _flame() -> ShaderMaterial:
	if _fire == null:
		_fire = ShaderMaterial.new()
		_fire.shader = load("res://shaders/flame.gdshader")
	return _fire


const BOX := Transform3D(Basis(), Vector3(0.10, 0.80, 1.05))      ## Platz der Schwebekiste

## Was man an der Figur sieht
const VISIBLE: Array[String] = ["v0", "v1", "v2", "v3", "v4", "m0", "m1", "mk", "mj", "mt", "mh", "mu", "mn", "t0", "tg", "il", "is", "ik", "rk", "rh", "wt"]


## Upgrades und Werkzeugstufen eines Spielers anziehen
func wear(site: Site, pid: int) -> void:
	if _time < _wear_wait:
		return
	_wear_wait = _time + 0.25
	var on := {}
	for u in VISIBLE:
		on[u] = u[0] != "r" and site.has(pid, u)      # Teile der Arbeits-Robos trägt kein Spieler
	equip(on, [site.tier(pid, 0), site.tier(pid, 1), site.tier(pid, 2)])


## on: Kennung -> bool für alle aus VISIBLE, tiers: Stufe je Werkzeug. Arbeits-Robos rufen das direkt auf.
func equip(on: Dictionary, tiers: Array) -> void:
	var key := str(tiers, on.values())
	if key == _gear_key:
		return
	_gear_key = key
	for n in _gear + _belt:
		if n:
			n.queue_free()
	_gear.clear()
	_flames.clear()
	_tiers = tiers
	var put := func(bone: String, piece: String) -> void: _gear.append(_show(_p[bone], part(piece)))
	var add := func(bone: String, piece: String) -> void: _gear.append(_show(_p[bone], gear(piece)))
	var rack: bool = on.v2 or on.mj
	put.call("pelvis", "Tasche_gross" if on.v0 else "Tasche_klein")
	if on.v1:
		put.call("chest", "Weste")
	if on.v3:
		add.call("chest", "Frachtrucksack")
	elif on.v2:
		put.call("chest", "Tragegestell")
	if on.mj:
		add.call("chest", "Jetpack")
		for q: Array in [["mt", "Zusatztanks"], ["mh", "Schwebeduesen"], ["mn", "Leitflossen"], ["mu", "Energiezelle"]]:
			if on[q[0]]:
				add.call("chest", q[1])
		for i in 2:
			var f := _show(_p.chest, gear("Flamme"), _flame())
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.position = Vector3(-0.190 if i == 0 else 0.190, 0.040, 0.160)
			f.visible = false
			_flames.append(f)
			_gear.append(f)
	_map = null
	if on.ik:
		add.call("pelvis", "Kartenrolle")
		_map = _gear[-1]
	_radio_lamp = null
	_radio.clear()
	if on.wt:
		add.call("chest", "Funkgeraet")
		add.call("chest", "Funklicht")
		_radio_lamp = _gear[-1]
		_radio = [_gear[-2], _gear[-1]]
		_radio_lamp.visible = false
	if on.rh:
		add.call("pelvis", "Schwebemodul")
	if on.rk:
		add.call("foot0", "Kletterfuss")
		add.call("foot1", "Kletterfuss")
	_box = null
	if on.v4:
		_box = _show(self, gear("Schwebekiste"))
		_gear.append(_box)
		_box_at = global_transform * BOX if is_inside_tree() else BOX
	for i in 2:
		if on.m0:
			put.call("foot%d" % i, "Schuh")
			put.call("shin%d" % i, "Schuhschaft")
			put.call("foot%d" % i, "Sohle")
		if on.m1:
			put.call("foot%d" % i, "Sprintstreifen")
			_gear[-2].material_override = _gear[-1].mesh.surface_get_material(0)      # Sohle in der Farbe der Streifen
	if on.il:
		put.call("head", "Stirnlampe")
	if on["is"]:
		put.call("head", "Suchantenne")
	if on.mk:
		add.call("lower0", "Klettermanschette_links")
	_left.material_override = Mats.rubber() if on.mk else Arm.leather() if on.t0 else null
	_arm.gloves(on.t0, on.mk)
	for i in 3:
		var at := _slot(i, tiers[i], 0.345 if on.v3 else 0.170 if rack else 0.115)
		var t := ToolModels.make(i, tiers[i])
		t.transform = at[1]
		for m: GeometryInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 30.0
		_p[at[0]].add_child(t)
		t.visible = i != tool
		_belt[i] = t
	for n in _gear + _belt:
		_dress(n)


## Wo ein unbenutztes Werkzeug hängt: [Knochen, Lage]
static func _slot(i: int, t: int, back: float) -> Array:
	match i * 10 + mini(t, 3):
		0, 1: return ["pelvis", Transform3D((Basis(Vector3.BACK, -0.10) * Basis(Vector3.UP, PI * 0.5)).scaled(Vector3.ONE * 0.95), Vector3(-0.145, 0.060, 0.0))]
		2: return ["pelvis", Transform3D((Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 0.8), Vector3(-0.165, -0.060, -0.010))]
		3: return ["chest", Transform3D((Basis(Vector3.BACK, 0.22) * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 0.85), Vector3(-0.075, 0.180, back + 0.055))]
		10, 11: return ["chest", Transform3D(Basis(Vector3.BACK, -2.25).scaled(Vector3.ONE * 0.9), Vector3(0.085, 0.400, back))]
		12, 13: return ["chest", Transform3D((Basis(Vector3.BACK, -0.9) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * 0.75), Vector3(0.060, 0.260, back - 0.005))]
		20, 21: return ["pelvis", Transform3D(Basis(Vector3.BACK, 0.08).scaled(Vector3.ONE * 0.9), Vector3(0.150, -0.150, -0.015))]
	return ["pelvis", Transform3D(Basis(Vector3.BACK, 0.05).scaled(Vector3.ONE * 0.8), Vector3(0.158, -0.130, -0.030))]


# --- Bewegung ---

static func _bone(from: Vector3, to: Vector3, front: Vector3) -> Transform3D:
	var y := (from - to).normalized()
	var x := y.cross(-front)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


## Zwei Knochen von a zum Ziel, das Gelenk knickt Richtung pole. Liefert [Gelenk, Ende].
static func _reach(a: Vector3, goal: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := goal - a
	var far := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var side := (pole - dir * pole.dot(dir)).normalized()
	return [a + dir * x + side * h, a + dir * far]


## Fuß auf der Stufe: erst steigt der eine hinauf, dann hebt sich der Körper, dann folgt der andere. Hinunter läuft es rückwärts.
func _tread(i: int, side: float) -> Vector3:
	var low := to_local(_ledge_at[0])
	var top := to_local(_ledge_at[1])
	var v := _ledge_at[2].x
	var u := smoothstep(0.02, 0.42, v) if i == 0 else smoothstep(0.50, 0.95, v)
	var at := low.lerp(top, smoothstep(0.3, 1.0, u))
	at.x += side * HIP_X
	at.y = lerpf(low.y, top.y, smoothstep(0.0, 0.7, u)) + ANKLE + 0.10 * sin(u * PI)
	return at


func _put_boots() -> void:
	for i in 2:
		_show(_p["foot%d" % i], gear("Fussduese"))
		for x: float in [-0.052, 0.052]:
			var f := _show(_p["foot%d" % i], gear("Flamme"), _flame())
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.position = Vector3(x, -0.045, 0.030)
			f.visible = false
			_jets.append(f)


## Großer Sprung von a nach b oder Fall hinunter: [Ort, Schub] für u von 0 bis 1. Reine Rechnung ohne Szene.
## Bis LEAP_READY geht er am Boden in die Hocke, danach läuft es waagerecht gleichmäßig.
static func leap(a: Vector3, b: Vector3, u: float) -> Array:
	if u <= LEAP_READY:
		return [a, 0.8 * maxf(u, 0.0) / LEAP_READY]
	var v := minf((u - LEAP_READY) / (1.0 - LEAP_READY), 1.0)
	var top := _apex(a, b)
	var up := sqrt(top - a.y)
	var turn := up / (up + sqrt(top - b.y))
	var at := a.lerp(b, v)
	if v < turn:
		var s := v / turn
		at.y = lerpf(a.y, top, 1.0 - (1.0 - s) * (1.0 - s))
		return [at, lerpf(1.0, 0.25, s)]
	var s := (v - turn) / (1.0 - turn)
	at.y = lerpf(top, b.y, s * s * (1.6 - 0.6 * s * s))       # kurz vor dem Boden bremsen die Düsen
	return [at, 0.25 * (1.0 - smoothstep(0.0, 0.25, s)) + 0.9 * smoothstep(0.55, 0.75, s)]


static func leap_time(a: Vector3, b: Vector3) -> float:
	var top := _apex(a, b)
	var air := sqrt((top - a.y) * 0.32) + sqrt((top - b.y) * 0.32)
	return maxf(air, Vector2(b.x - a.x, b.z - a.z).length() / 5.0) / (1.0 - LEAP_READY)


static func _apex(a: Vector3, b: Vector3) -> float:
	return maxf(a.y, b.y) + 0.35 + 0.2 * absf(b.y - a.y)


func _pinch() -> void:
	if warp <= 0.0 and not _pinched:
		return
	_pinched = warp > 0.0
	var k := Warp.pinch(warp)
	scale = Vector3(lerpf(1.0, 0.04, k), lerpf(1.0, 1.4, k), lerpf(1.0, 0.04, k))
	visible = k < 0.98


func animate(delta: float) -> void:
	_pinch()
	_time += delta
	var flat := Vector3(velocity.x, 0, velocity.z)
	var speed := flat.length()
	var ease_in := func(now: float, goal: float, rate: float) -> float: return lerpf(now, goal, 1.0 - exp(-delta * rate))
	_walk = ease_in.call(_walk, clampf(speed / 2.0, 0.0, 1.0) if grounded and not stunned else 0.0, 12.0)
	_air = ease_in.call(_air, 0.0 if grounded or stunned else 1.0, 10.0)
	_sit = ease_in.call(_sit, 1.0 if stunned else 0.0, 14.0 if stunned else 5.0)
	_fly = ease_in.call(_fly, 1.0 if (jet > 0.05 or hover) and not grounded and not stunned else 0.0, 7.0)
	_hang = ease_in.call(_hang, 1.0 if hang and not stunned else 0.0, 14.0)
	_kneel = ease_in.call(_kneel, 1.0 if unroll >= 0.0 and not stunned else 0.0, 7.0)
	_climb = ease_in.call(_climb, 1.0 if climbing and not stunned else 0.0, 16.0)
	_work = ease_in.call(_work, 1.0 if action >= 0 and not (stunned or hang or haul or unroll >= 0.0) else 0.0, 12.0)
	var hands := welding or carry or rifle or hang or haul or unroll >= 0.0 or hook != Vector3.INF or throwing > 0.0 or drink > 0.0 or stunned or climbing
	_talk = move_toward(_talk, 1.0 if on_air and not hands else 0.0, delta / 0.38)
	_nod = ease_in.call(_nod, 1.0 if on_air and hands else 0.0, 10.0)
	var still := speed < 0.3 and grounded and action < 0 and thrust <= 0.0
	_idle = ease_in.call(_idle, 1.0 if still and not (carry or hang or haul or unroll >= 0.0 or stunned or climbing) else 0.0, 3.0)
	_smoke = move_toward(_smoke, 1.0 if smoking and still and not (hands or on_air) else 0.0, delta / (0.8 if smoking else 0.35))
	_puff = _puff + delta if _smoke > 0.0 else 0.0
	_soar = ease_in.call(_soar, 1.0 if boots and not grounded and not stunned else 0.0, 14.0)
	_rise = ease_in.call(_rise, clampf(velocity.y * 0.5 + 0.5, 0.0, 1.0), 9.0)
	_crouch = ease_in.call(_crouch, 1.0 if boots and grounded and thrust > 0.0 else 0.0, 18.0)
	_landing = move_toward(_landing, 0.0, delta / 0.65)
	_land = ease_in.call(_land, smoothstep(0.0, 0.5, _landing), 26.0)
	if grounded and not _was_grounded:
		_squash = 0.0 if boots else 1.0
		_landing = 1.0 if boots else 0.0
	_was_grounded = grounded
	_squash = move_toward(_squash, 0.0, delta * 4.5)
	var stride := clampf(0.30 + speed * 0.10, 0.35, 0.85)
	_phase = fmod(_phase + speed * delta * PI / stride, TAU)
	var ahead := flat / speed if speed > 0.1 else Vector3.FORWARD
	var run := clampf((speed - 3.0) / 3.5, 0.0, 1.0)

	_ledge = ease_in.call(_ledge, 0.0 if ledge.is_empty() else 1.0, 22.0)

	# Füße
	var feet: Array[Vector3] = [Vector3(), Vector3()]
	var tilt := [0.0, 0.0]
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var t := fposmod(_phase + PI * i, TAU) / PI
		var walk := Vector3(s * HIP_X, ANKLE, 0)
		if t < 1.0:
			walk += ahead * stride * (0.5 - t) * _walk
		else:
			var u := t - 1.0
			walk += ahead * stride * (smoothstep(0.0, 1.0, u) - 0.5) * _walk
			walk.y += sin(u * PI) * (0.10 + 0.10 * run) * _walk
			tilt[i] = -sin(u * PI) * 0.5 * _walk
		if _ledge > 0.01:
			walk = walk.lerp(_tread(i, s), _ledge)
		var air := Vector3(s * (HIP_X + 0.03), 0.26 if i == 0 else 0.12, -0.18 if i == 0 else 0.16)
		var sit := Vector3(s * 0.20, ANKLE + 0.01, -0.70 + 0.04 * s)
		air = air.lerp(Vector3(s * 0.085, 0.15 + 0.03 * s + 0.02 * sin(_time * 3.0 + i), 0.24 - 0.05 * s), _fly)      # Beine hängen nach hinten
		air = air.lerp(Vector3(s * 0.075, 0.13 + 0.03 * s, 0.10 + 0.10 * sin(_time * 2.6 + i * 0.5)), _hang)
		var glide := Vector3(s * 0.12, 0.30 if i == 0 else 0.10, -0.16 if i == 0 else 0.12).lerp(Vector3(s * 0.075, 0.03, 0.16 - 0.03 * s), _rise)      # steigen: gestreckt, fallen: ein Knie vorn
		air = air.lerp(glide, _soar)
		walk = walk.lerp(Vector3(s * 0.13, ANKLE, -0.20 if i == 0 else 0.26), _land)
		feet[i] = walk.lerp(air, maxf(_air, _hang)).lerp(Vector3(s * 0.12, ANKLE, 0.10), _kneel).lerp(sit, _sit)
		tilt[i] = lerpf(lerpf(lerpf(tilt[i], -0.55 * _land * i, _land), lerpf(-0.35, lerpf(-0.10, -0.75, _rise), _soar), _air), 1.15, _sit)

	# Becken, Brust, Kopf
	var bob := absf(sin(_phase)) * (0.035 + 0.02 * run) * _walk
	var breath := sin(_time * 1.9) * 0.006 * (1.0 - _walk)
	var hip := Vector3(sin(_phase) * 0.012 * _walk, HIP - 0.035 * _walk - 0.03 * run + bob + breath - _squash * sin(_squash * PI) * 0.16, 0)
	var sway := sin(_time * 0.75) * _idle       # die Füße bleiben stehen, darüber verlagert sich das Gewicht
	hip += Vector3(sway * 0.020, -0.006 * _idle * (1.0 - cos(_time * 1.5)), sin(_time * 0.53) * 0.007 * _idle)
	hip.y -= maxf(0.0, -pitch - 0.55) * 0.35 * _work        # für Arbeit am Boden in die Knie
	hip.y -= 0.24 * _crouch + 0.44 * _land * (1.0 - _soar)
	hip = hip.lerp(Vector3(0, 0.34, 0.02), _kneel).lerp(Vector3(0, 0.12, 0.05), _sit)
	var swirl := Vector2(cos(_time * 3.2), sin(_time * 3.2)) * _sit
	var lean := -(0.05 + 0.16 * run) * _walk * -ahead.z - 0.30 * _crouch - 0.80 * _land * (1.0 - _soar) - lerpf(0.02, 0.16, _rise) * _soar - 0.10 * _air * (1.0 - _hang) * (1.0 - _soar) - (0.10 + 0.03 * clampf(-velocity.z, 0.0, 9.0)) * _fly - (0.35 if _shadow_layer else 0.85) * _kneel + (0.16 + swirl.y * 0.10) * _sit + minf(0.0, pitch + 0.3) * 0.45 * _work - _far() * _work - _squash * 0.15 - (0.30 * sin(_ledge_at[2].x * PI) * _ledge if _ledge > 0.01 else 0.0)
	var turn := sin(_phase) * 0.10 * _walk + sin(_time * 0.41) * 0.045 * _idle
	var body := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, swirl.x * 0.10 - ahead.x * 0.06 * _walk + sway * 0.022)
	_p.pelvis.transform = Transform3D(Basis(Vector3.UP, -turn), hip)
	_p.chest.transform = Transform3D(body, hip)
	var look := clampf(pitch, -1.1, 0.9) * 0.8 * (1.0 - _sit)
	look = lerpf(look, -0.75, _kneel)
	var head := Basis(Vector3.RIGHT, look + swirl.y * 0.28 - 0.1 * _sit) * Basis(Vector3.BACK, swirl.x * 0.30 + sin(_time * 0.7) * 0.03)
	head = Basis(Vector3.UP, 0.30 * _nod) * head * Basis(Vector3.RIGHT, -0.22 * _nod) * Basis(Vector3.BACK, 0.26 * _nod - 0.08 * _talk)
	head = Basis(Vector3.UP, sin(_time * 0.33) * sin(_time * 0.19 + 1.0) * 0.30 * _idle * (1.0 - 0.6 * _smoke)) * head * Basis(Vector3.RIGHT, sin(_time * 0.47) * 0.035 * _idle)
	var neck := hip + body * Vector3(0, 0.525, 0)
	_p.head.transform = Transform3D(head, neck)
	_eyes.visible = not stunned
	_dizzy.visible = stunned
	_mouth.visible = not stunned
	# Beim Sprechen geht der Mund auf und zu.
	_mouth.scale.y = lerpf(_mouth.scale.y, 1.0 + (1.6 * absf(sin(_time * 11.0) * sin(_time * 4.3 + 1.0)) if talking else 0.0), 1.0 - exp(-delta * 25.0))
	_mouth.position.y = 0.080 * (1.0 - _mouth.scale.y)
	var blink := fmod(_time, 3.7)
	_eyes.scale.y = 0.12 if blink < 0.11 else 1.0
	_eyes.position.y = 0.122 * (1.0 - _eyes.scale.y)
	if _stars:
		_stars.visible = _sit > 0.35
		_stars.transform = Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.UP, _time * 3.6), neck + head * Vector3(0, 0.38, 0))
		for i in _stars.get_child_count():
			var star: Node3D = _stars.get_child(i)
			star.basis = Basis(Vector3.UP, -PI * 0.5 - TAU * i / 4.0) * Basis(Vector3.BACK, _time * 2.0 + i)

	# Beine
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var from := hip + Vector3(s * HIP_X, 0, 0)
		var pole := Vector3(s * 0.12, 0.0, -1.0).lerp(Vector3(s * 0.10, -0.6, -1.0), _kneel).lerp(Vector3(s * 0.25, 1.0, -0.2), _sit)
		var q := _reach(from, feet[i], THIGH, SHIN, pole)
		_p["thigh%d" % i].transform = _bone(from, q[0], pole)
		_p["shin%d" % i].transform = _bone(q[0], q[1], pole)
		_p["foot%d" % i].transform = Transform3D(Basis(Vector3.UP, -s * 0.10) * Basis(Vector3.RIGHT, tilt[i]), q[1])

	_arms(delta, hip, body)
	_extras(delta)


## Bei weiter Arbeit beugt sich die Figur vor
func _far() -> float:
	return clampf((global_position.distance_to(spot[0]) - 1.6) * 0.12, 0.0, 0.18) if spot.size() == 3 else 0.0


## Flammen und Schwebekiste
func _extras(delta: float) -> void:
	if _map:
		_map.visible = unroll < 0.0 and not map_out
	if _radio_lamp:
		_radio_lamp.visible = on_air
	var fire := maxf(jet, 0.32 if hover else 0.0)
	for i in _flames.size():
		_flames[i].visible = fire > 0.02
		_flames[i].scale = Vector3(0.8 + 0.3 * fire, maxf(fire, 0.05) * (1.45 + 0.18 * sin(_time * 41.0 + i * 2.0)), 0.8 + 0.3 * fire)
	for i in _jets.size():
		_jets[i].visible = thrust > 0.02
		_jets[i].scale = Vector3(0.75 + 0.3 * thrust, thrust * (1.7 + 0.2 * sin(_time * 43.0 + i * 2.0)) + 0.05, 0.75 + 0.3 * thrust)
	if _box:
		var goal := global_transform * BOX.translated(Vector3(0, 0.035 * sin(_time * 1.7), 0))
		if _box_at.origin.distance_to(goal.origin) > 5.0:
			_box_at = goal
		_box_at = _box_at.interpolate_with(goal, 1.0 - exp(-delta * 6.0))
		_box.global_transform = _box_at


## Gegenstände, die nur bei einer Bewegung zu sehen sind
func _prop(name: String, on: bool) -> Node3D:
	if not _props.has(name):
		if not on:
			return null
		if name == "Seil":
			_props[name] = _show(self, Arm._m.stage, Mats.dark())
		else:
			_props[name] = _show(self, gear(name))
		_dress(_props[name])
	_props[name].visible = on
	return _props[name]


## Eigene Figur: den rechten Arm zeichnet sonst worker.gd, beim Tragen und Hängen aber die Figur
func _show_arm(on: bool) -> void:
	if _shadow_layer == 0 or on == _arm_shown:
		return
	_arm_shown = on
	for m: MeshInstance3D in _arm.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _arms(delta: float, hip: Vector3, body: Basis) -> void:
	var aim := Vector3(0, sin(pitch), -cos(pitch))
	var ease_hand := 1.0 - exp(-delta * 28.0)
	_spin += delta * (26.0 if tier > 1 else 13.0) * _work
	if tool != _last_tool:
		_old_tool = _last_tool
		_last_tool = tool
	_in_hand = _old_tool if swap > 0.5 else tool
	var both := hang or haul or unroll >= 0.0         # beide Hände belegt, alle Werkzeuge am Gürtel
	for i in 3:
		if _belt[i]:
			_belt[i].visible = i != _in_hand or carry or both or rifle or welding
	# Linke Hand: schwingt mit, hilft bei der Arbeit, geht beim Sturz an den Helm
	var from := hip + body * Vector3(-SHOULDER.x, SHOULDER.y, 0)
	var free := Vector3(-0.05, -0.47 + 0.10 * _walk, -0.05 - sin(_phase) * 0.24 * _walk)
	free = free.lerp(aim * 0.36 + Vector3(0.12, -0.14, 0), _work * 0.8)
	free = free.lerp(Vector3(-0.07, -0.44, 0.22), _crouch).lerp(Vector3(0.10, -0.50, -0.16), _land)
	free = free.lerp(Vector3(-0.34, 0.10 + 0.08 * sin(_time * 14.0), -0.12).lerp(Vector3(-0.36, -0.10, 0.06).lerp(Vector3(-0.15, -0.46, 0.14), _rise), _soar), _air).lerp(Vector3(0.09, 0.22, -0.06), _sit).lerp(Vector3(0.02, 0.18, -0.42), _climb)
	hold = Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, hip.y - HIP + 0.24, -0.42 + minf(0.0, body.z.y) * 0.3))
	if load_kind != Site.GLASS:
		hold = Panes.before(load_kind, Vector3(0, hip.y - HIP + 1.02, -0.36))
	var goal := from + free
	if carry:
		goal = pane * (load_hands[1] as Vector3)
	var gun := _prop("Schubsgewehr", rifle)
	if rifle:
		_gun = Transform3D(Basis(Vector3.RIGHT, pitch), hip + body * SHOULDER + Vector3(-0.085, 0.045, 0) + aim * 0.30)
		gun.transform = _gun
		if _shadow_layer:        # das eigene zeichnet prank.gd, hier zählt nur der Schatten
			(gun as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		goal = _gun * Prank.FORE
	if welding:                  # das Set hängt am Arm
		goal = from + Vector3(-0.085, -0.475, -0.05 - sin(_phase) * 0.05 * _walk)
	goal = _left_job(goal, from, body)
	goal.y = maxf(goal.y, 0.05)
	_hand[0] = goal if not _started else (_hand[0] as Vector3).lerp(goal, ease_hand)
	var pole := Vector3(-0.55, -0.6, 0.6)
	var lower := maxf(LOWER, from.distance_to(_hand[0]) - UPPER * 0.98) if hang or haul or unroll >= 0.0 or _talk > 0.0 or _smoke > 0.0 else LOWER      # beim Hängen und Ausrollen streckt sich der Arm
	var q := _reach(from, _hand[0], UPPER, lower, pole)
	var front := aim.lerp(Vector3.FORWARD, 0.5)
	_p.upper0.transform = _bone(from, q[0], front)
	_p.lower0.transform = _bone(q[0], q[1], front) * Transform3D(Basis().scaled(Vector3(1, lower / LOWER, 1)), Vector3.ZERO)
	var drawn := carry or rifle
	if _shadow_layer and _carried != drawn:      # eigene Figur: beim Tragen zeichnet panes.gd auch den linken Arm
		_carried = drawn
		for m: GeometryInstance3D in _p.upper0.find_children("*", "MeshInstance3D", true, false) + _p.lower0.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if drawn else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_left_props(q[1])
	_show_arm(both)
	# Rechte Hand: trägt das Werkzeug. Bei der Arbeit liegt es an der Arbeitsstelle und der Arm fährt aus.
	from = hip + body * SHOULDER
	pole = Vector3(0.55, -0.6, 0.6)
	if both:
		if _tool:
			_tool.visible = false
		goal = _busy(1.0)
		_hand[1] = goal if not _started else (_hand[1] as Vector3).lerp(goal, ease_hand)
		_arm.pose(from, _hand[1], Vector3.LEFT if hang or unroll >= 0.0 else Vector3.FORWARD, pole)
		_started = true
		return
	_weld(delta, from, aim)
	if grip_at != Vector3.INF:
		_arm.pose(from, grip_at, Vector3.UP, pole)
		_started = true
		return
	var t := tier if swap <= 0.0 else int(_tiers[_in_hand])
	var grip := ToolModels.grip(_in_hand, t)
	free = Vector3(0.05, -0.34, -0.24 - sin(_phase + PI) * 0.08 * _walk)
	free = free.lerp(Vector3(0.34, 0.10 + 0.08 * sin(_time * 14.0 + 2.0), -0.12).lerp(Vector3(0.18, -0.42, 0.10), _soar), _air * lerpf(0.35, 1.0, _soar)).lerp(Vector3(0.16, -0.40, 0.24), _sit).lerp(Vector3(-0.02, 0.18, -0.42), _climb)
	var turn := _hold(_in_hand, t)
	goal = from + free
	goal.y = maxf(goal.y, 0.05)
	_hand[1] = goal if not _started else (_hand[1] as Vector3).lerp(goal, ease_hand)
	var x := Transform3D(turn.scaled(Vector3.ONE * TOOL_SIZE), _hand[1] - turn * grip[0] * TOOL_SIZE)
	if _work > 0.01:
		x = _mix(x, _at_work(aim, from), _work)
	if swap > 0.0 and _belt[_in_hand]:       # in der Mitte des Wechsels ist die Hand am Gürtel
		var there := global_transform.affine_inverse() * _belt[_in_hand].global_transform
		var k := smoothstep(0.0, 1.0, 1.0 - absf(swap * 2.0 - 1.0))
		x = x.interpolate_with(there, k)
	if _tool_key != _in_hand * 10 + t:
		_tool_key = _in_hand * 10 + t
		if _tool:
			_tool.queue_free()
		_tool = ToolModels.make(_in_hand, t)
		add_child(_tool)
	_tool.visible = not carry and not rifle and not welding
	if welding:
		_hand[1] = _torch * Weld.GRIP
		_arm.pose(from, _hand[1], _torch.basis * -Weld.AXIS, pole)
		_started = true
		return
	if rifle:
		_hand[1] = _gun * Vector3(0, -0.03, 0.012)
		_arm.pose(from, _hand[1], _gun.basis.y, pole)
		_started = true
		return
	if carry:
		_hand[1] = pane * (load_hands[0] as Vector3)
		_arm.pose(from, _hand[1], pane.basis * (load_hands[2] as Vector3), pole)
		_started = true
		return
	_tool.transform = x
	ToolPose.run(_tool, _in_hand, t, _time * 9.5 * _work, _spin, swing)
	_arm.pose(from, x * grip[0], ToolPose.axis(_in_hand, t, x.basis), pole, 1.0, ToolPose.twist(_in_hand, t, _spin, x.basis) * _work)
	_started = true


## Schweiß-Set in der linken Hand, Brenner, Schlauch, Visier und Lichtbogen
func _weld(delta: float, from: Vector3, aim: Vector3) -> void:
	var kit := _prop("Schweissset", welding)
	var torch := _prop("Schweissbrenner", welding)
	if not welding:
		if _hose:
			_hose.visible = false
		if _flash:
			_flash.burn(false, Vector3.ZERO, Vector3.UP, delta)
		_lid = 0.0
		if _visor:
			_visor.visible = false
		return
	if _visor == null:
		_visor = _show(_p.head, gear("Visier"))
		_visor.position = Vector3(0, 0.200, 0)
		_dress(_visor)
		_hose = Weld.Hose.new()
		add_child(_hose)
		_dress(_hose)
		if _shadow_layer == 0:   # in der eigenen Sicht zeichnet weld.gd Licht und Funken
			_flash = Weld.Flash.new()
			add_child(_flash)
	_visor.visible = true
	_lid = move_toward(_lid, 1.0 if arc else 0.0, delta * 5.0)
	_visor.rotation.x = lerpf(1.35, 0.0, smoothstep(0.0, 1.0, _lid))
	var down: Vector3 = _hand[0]
	kit.transform = Transform3D(Basis(Vector3.UP, 0.04), down - Vector3(0, Weld.HANDLE.y, 0))
	var rest := Weld.resting(from + Vector3(0.03, -0.20, -0.42) + aim * 0.06, pitch * 0.5)
	if arc and spot.size() == 3:
		var to := global_transform.affine_inverse()
		rest = Weld.torch(to * spot[0], (to.basis * spot[1]).normalized(), (to.basis * spot[2]).normalized(), eye, Vector3.RIGHT, _time, TOOL_SIZE)
	_torch = rest if not _hose.visible else _torch.interpolate_with(rest, 1.0 - exp(-delta * 18.0))
	torch.transform = _torch
	_hose.visible = true
	var tail := _torch * Weld.TAIL if hose_end == Vector3.INF else to_local(hose_end)
	_hose.lay(kit.transform * Weld.SOCKET, Vector3(0, 0, -1), tail, _torch.basis.z.normalized() if hose_end == Vector3.INF else Vector3(0, -0.5, 1).normalized())
	if _shadow_layer:            # den eigenen Brenner zeichnet weld.gd
		(torch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif _flash:
		_flash.burn(arc and spot.size() == 3, spot[0] if spot.size() == 3 else Vector3.ZERO, spot[1] if spot.size() == 3 else Vector3.UP, delta)


## Mündung des Schubsgewehrs in der Welt
func muzzle() -> Vector3:
	return global_transform * _gun * Prank.MUZZLE


## Wo die Hände beim Tragen und Hängen zufassen, side ist -1 für links
func _busy(side: float) -> Vector3:
	if unroll >= 0.0:
		return MapRoll.grip(unroll, side) - Vector3(0, 0, position.z if _shadow_layer else 0.0)      # die eigene Figur steht etwas hinter den Augen
	if hang:
		return Vector3(side * 0.13, HANG_ROPE - 0.185, _ahead())
	if aloft:
		return Vector3(side * 0.40, 1.95, -0.02)
	return HAUL + Vector3(side * 0.40, 0.20, 0.10)


## In der eigenen Sicht hängt man etwas hinter der Seilrolle, sonst sieht man die Hände nicht
func _ahead() -> float:
	return -0.42 if _shadow_layer else 0.0


## Was die linke Hand außer der Reihe tut
func _left_job(goal: Vector3, from: Vector3, body: Basis) -> Vector3:
	if hang or haul or unroll >= 0.0:
		return _busy(-1.0)
	if hook != Vector3.INF:
		return from + (to_local(hook) - from).normalized() * 0.50
	if throwing > 0.0:
		var t := 1.0 - throwing
		var back := from + body * Vector3(0.02, 0.26, 0.22)
		return back.lerp(from + Vector3(0.10, 0.16, -0.50), smoothstep(0.35, 0.60, t)) if t > 0.35 else goal.lerp(back, smoothstep(0.0, 0.30, t))
	if drink > 0.0 and drink < 1.0:
		var up := smoothstep(0.0, 0.25, drink) - smoothstep(0.78, 1.0, drink)
		var mouth: Vector3 = _p.head.position + Vector3(-0.06, 0.02, -0.27)
		if _shadow_layer:       # in der eigenen Sicht weiter vorn, sonst sieht man den Becher nicht
			mouth += Vector3(0.02, -0.02, -0.17)
		return goal.lerp(mouth, up)
	if _talk > 0.0:              # erst zum Gerät an der Brust greifen, dann damit zum Mund
		var back := Vector3(0, -0.03, 0.02)
		return goal.lerp(_p.chest.transform * RADIO + back, smoothstep(0.0, 0.4, _talk)).lerp(_mouthpiece().origin + back, smoothstep(0.4, 1.0, _talk))
	if _smoke > 0.0:
		var held := from + Vector3(-0.03, -0.27 + 0.012 * sin(_time * 0.9), -0.24)
		return goal.lerp(held.lerp(_at_lips() * Vector3(-0.012, -0.030, -0.062), _lifted()), smoothstep(0.0, 1.0, _smoke))
	return goal


const LIGHT_UP := 2.4            ## so lange dauert das Anzünden
const ROUND := 8.5               ## so lange von einem Zug zum nächsten

## Wie weit die Zigarette am Mund ist, 0 bis 1
func _lifted() -> float:
	if _puff < LIGHT_UP + 0.9:
		return 1.0 - smoothstep(LIGHT_UP, LIGHT_UP + 0.9, _puff)
	var c := fmod(_puff - LIGHT_UP, ROUND)
	return smoothstep(4.4, 5.3, c) - smoothstep(6.9, 7.7, c)


## Die Zigarette zwischen den Lippen, der Filter ist am Ursprung
func _at_lips() -> Transform3D:
	var h: Transform3D = _p.head.transform
	var x := h * Transform3D(Basis(Vector3.UP, 0.40) * Basis(Vector3.RIGHT, -0.10), Vector3(-0.022, 0.075, -0.168))
	if _shadow_layer:            # in der eigenen Sicht weiter vorn, wie der Kaffeebecher
		x.origin += Vector3(0.02, -0.06, -0.20)
	return x


func _show_cigarette(palm: Vector3) -> void:
	if _smoke <= 0.0:
		if _cig and _cig.visible:
			_cig.burn(false, 0.0, false)
			_cig.breath.emitting = false
			_cig.visible = false
		return
	if _cig == null:
		_cig = Cigarette.new()
		add_child(_cig)
		add_child(_cig.breath)
		_dress(_cig)
	_cig.visible = _smoke > 0.6
	var c := fmod(_puff - LIGHT_UP, ROUND) if _puff > LIGHT_UP else -1.0
	var lips := _at_lips()
	var hand := Transform3D(Basis(Vector3.UP, 0.55) * Basis(Vector3.RIGHT, 0.35), palm + Vector3(0.012, 0.024, 0.030))
	_cig.transform = hand.interpolate_with(lips, smoothstep(0.55, 1.0, _lifted()))
	_cig.burn(_puff > 1.7, smoothstep(5.3, 5.8, c) - smoothstep(6.4, 6.9, c), _puff > 0.9 and _puff < 1.9)
	_cig.breath.transform = _p.head.transform * Transform3D(Basis(), Vector3(0, 0.075, -0.19))
	_cig.breath.emitting = c > 7.3 and c < 8.3 or _puff > LIGHT_UP + 0.5 and _puff < LIGHT_UP + 1.3


const RADIO := Vector3(-0.078, 0.340, -0.153)      ## Mitte des Funkgeräts an der Brust

## Wo das Funkgerät beim Sprechen ist: schräg vor dem Mund, der Lautsprecher zeigt zum Gesicht.
## In der eigenen Sicht bleibt es unten links im Bild, damit es weder Fadenkreuz noch Arbeit verdeckt.
func _mouthpiece() -> Transform3D:
	if _shadow_layer:
		var view := Basis(Vector3.RIGHT, pitch)
		return Transform3D(view * Basis(Vector3.UP, PI - 0.55) * Basis(Vector3.BACK, 0.20), eye - Vector3(0, 0, position.z) + view * Vector3(-0.20, -0.165, -0.40))
	var h: Transform3D = _p.head.transform
	return h * Transform3D(Basis(Vector3.BACK, 0.45) * Basis(Vector3.UP, PI - 0.35) * Basis(Vector3.RIGHT, 0.25), Vector3(-0.065, 0.0, -0.215))


func _hold_radio(palm: Vector3) -> void:
	var k := smoothstep(0.4, 1.0, _talk)
	if _talk < 0.4:
		for n in _radio:
			n.transform = Transform3D()
		return
	var to := _mouthpiece()
	var turn: Basis = Basis(_p.chest.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k))
	var at: Vector3 = (_p.chest.transform * RADIO).lerp(palm, smoothstep(0.0, 0.3, k)).lerp(to.origin, smoothstep(0.7, 1.0, k) * 0.6)
	for n in _radio:
		n.transform = _p.chest.transform.affine_inverse() * Transform3D(turn, at - turn * RADIO)


func _left_props(hand: Vector3) -> void:
	var out: Vector3 = -_p.lower0.basis.y      # vom Ellbogen zur Hand
	var palm := hand + out * 0.03
	_hold_radio(palm)
	_show_cigarette(palm)
	var cup := _prop("Kaffeebecher", drink > 0.0 and drink < 1.0)
	if cup and cup.visible:
		var tip := smoothstep(0.25, 0.40, drink) - smoothstep(0.65, 0.80, drink)
		cup.transform = Transform3D(Basis(Vector3.RIGHT, 0.75 * tip), palm + Vector3(0.035, 0.03, -0.02))
	var on := hook != Vector3.INF
	var claw := _prop("Haken", on)
	var rope := _prop("Seil", on)
	if on:
		var to := to_local(hook)
		var line := palm - to
		var front := Vector3.UP if absf(line.normalized().y) < 0.9 else Vector3.RIGHT
		claw.transform = _bone(palm, to, front)
		claw.position = to
		rope.transform = _bone(palm, to, front) * Transform3D(Basis().scaled(Vector3(0.0045, maxf(line.length(), 0.01), 0.0045)), Vector3.ZERO)
	var trolley := _prop("Seilrolle", hang)
	if hang:
		trolley.position = Vector3(0, HANG_ROPE, _ahead())


## Werkzeug locker in der Hand
func _hold(which: int, t: int) -> Basis:
	if t > 1:
		return Basis(Vector3.RIGHT, -0.35) * ToolPose.carried(which, t)
	match which:
		Plan.HAMMER: return Basis(Vector3.RIGHT, -0.45) * Basis(Vector3.UP, -PI * 0.5)
		Plan.SAW: return Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.UP, PI * 0.5)
	return Basis(Vector3.RIGHT, 0.9)


func _at_work(aim: Vector3, from: Vector3) -> Transform3D:
	var to := global_transform.affine_inverse()
	var at := from + aim * 0.75
	var n := -aim
	var along := Vector3.UP
	if spot.size() == 3:
		at = to * spot[0]
		n = (to.basis * spot[1]).normalized()
		along = (to.basis * spot[2]).normalized()
	elif tool == Plan.SAW:       # ohne bekannte Stelle: vor sich hin arbeiten
		n = Vector3.UP
		along = Vector3.FORWARD
	match tool:
		Plan.HAMMER: return ToolPose.hammer(tier, at, n, eye, Vector3.RIGHT, swing, TOOL_SIZE)
		Plan.SAW: return ToolPose.saw(tier, at, n, along, eye, _time * 9.5, TOOL_SIZE, through)
	return ToolPose.screw(tier, at, n, eye, Vector3.RIGHT, _spin, TOOL_SIZE)


static func _mix(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	if k > 0.98:
		return b
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)
	return Transform3D(Basis(q).scaled(Vector3.ONE * TOOL_SIZE), a.origin.lerp(b.origin, k))
