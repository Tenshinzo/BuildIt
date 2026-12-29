class_name Wheel
extends Control
## Auswahlrad für die Geräte: Mausradtaste halten, in eine Richtung ziehen, loslassen.
## Die Felder sind Platten aus Blaupause, darüber schweben die Geräte als Hologramm. Das gewählte Feld ist
## sicherheitsgelb, sein Gerät wird von unten nach oben echt, hebt sich ab und dreht sich. Benutzt wird es danach mit F.
## Alle Modelle stehen in einer gemeinsamen kleinen 3D-Szene. Sie wird schon beim Kauf gebaut und einmal gezeichnet,
## danach nur, solange das Rad offen ist. So stockt beim Öffnen nichts.

const INNER := 118.0
const OUTER := 262.0
const REACH := 90.0              ## so weit zählt eine Mausbewegung, danach dreht man nur noch
const MID := (INNER + OUTER) * 0.5
const SPAN := 720.0              ## Kantenlänge der 3D-Szene in den Maßen des Rads
const TILT := 0.42               ## Blick von schräg oben
const BLACK := Color(0.10, 0.075, 0.02)

var gadgets: Gadgets
var open := false
var pick := -1                   ## gewähltes Feld
var _all: Array[String] = []
var _pull := Vector2.ZERO
var _lean := Vector2.ZERO        ## das Rad neigt sich weich der Maus hinterher
var _show := 0.0
var _age := 0.0                  ## Sekunden seit dem Öffnen
var _glide := 0.0                ## Winkel des gelben Felds
var _glide_on := 0.0
var _beat := 0.0                 ## kurzer Schlag des Namens beim Wechsel
var _models := {}                ## Kennung -> {pivot, size, tall, yaw, turn, lift, speed, real, spin, glass}
var _view := SubViewport.new()
var _picture := TextureRect.new()
var _holo := ShaderMaterial.new()
var _look := 0.0                 ## bis zum nächsten Blick, ob etwas gekauft wurde


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.use_taa = false
	_view.positional_shadow_atlas_size = 0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	ModelIcon.light(_view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN * 0.01
	cam.position.z = 10.0
	_view.add_child(cam)
	cam.current = true
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holo.shader = preload("res://shaders/wheel_holo.gdshader")
	_picture.material = _holo
	add_child(_picture)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var px := clampi(int(SPAN * _zoom() * get_viewport().get_screen_transform().get_scale().y), 256, 1440)
	if _view.size.x != px:
		_view.size = Vector2i(px, px)


func _zoom() -> float:
	return minf(1.0, size.y / 720.0)


## false, wenn es noch nichts auszuwählen gibt
func start() -> bool:
	_all = gadgets.choices()
	if _all.is_empty():
		return false
	for id in _all:
		_build(id)
	for id: String in _models:
		_models[id].pivot.visible = id in _all
		_models[id].merge({"lift": 0.0, "speed": 0.0, "turn": 0.0, "real": 0.0}, true)
	open = true
	visible = true
	pick = _all.find(gadgets.current)
	_pull = Vector2.ZERO
	_lean = Vector2.ZERO
	_show = 0.0
	_age = 0.0
	_beat = 0.0
	_glide = _angle(maxi(pick, 0))
	_glide_on = 0.0
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_animate(0.0)
	return true


func move(by: Vector2) -> void:
	_pull = (_pull + by).limit_length(REACH)
	if _pull.length() > REACH * 0.35:
		var now := posmod(roundi((_pull.angle() + PI * 0.5) / TAU * _all.size()), _all.size())
		if now != pick:
			if pick < 0:
				_glide = _angle(now)
			pick = now
			_beat = 1.0
			gadgets.game.sounds.play("bench", 1.8)


func finish() -> void:
	if open and pick >= 0:
		gadgets.choose(_all[pick])
	cancel()


func cancel() -> void:
	open = false
	visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if open:
		_animate(minf(delta, 0.05))
		queue_redraw()
		return
	_look -= delta
	if _look < 0.0 and gadgets:
		_look = 0.25
		for id in gadgets.choices():
			if not _models.has(id):        # je Blick nur eins, damit auch das Laden nicht stockt
				_build(id)
				_view.render_target_update_mode = SubViewport.UPDATE_ONCE
				break


# --- Bewegung ---

func _angle(i: int) -> float:
	return TAU * i / _all.size() - PI * 0.5


## Die Felder springen kurz nacheinander heraus. Wählen kann man trotzdem sofort.
func _pop(i: int) -> float:
	var t := clampf((_age - 0.10 * i / _all.size()) / 0.20, 0.0, 1.0) - 1.0
	return 1.0 + 2.4 * t * t * t + 1.4 * t * t


func _animate(delta: float) -> void:
	_age += delta
	_show = move_toward(_show, 1.0, delta * 9.0)
	_beat = move_toward(_beat, 0.0, delta * 7.0)
	var soft := 1.0 - exp(-delta * 24.0)
	_lean = _lean.lerp(_pull / REACH, 1.0 - exp(-delta * 14.0))
	if pick >= 0:
		_glide = lerp_angle(_glide, _angle(pick), soft)
		_glide_on = lerpf(_glide_on, 1.0, soft)
	var n := _all.size()
	var room := minf((OUTER - INNER) * 0.80, 2.0 * MID * sin(PI / maxi(n, 2)) * 0.96)
	var where := PackedVector4Array()
	for i in n:
		var m: Dictionary = _models[_all[i]]
		var on := i == pick
		m.speed += ((1.0 if on else 0.0) - m.lift) * 420.0 * delta      # Feder mit leichtem Nachschwingen
		m.speed *= exp(-20.0 * delta)
		m.lift += m.speed * delta
		m.turn = m.turn + delta * 1.9 if on else lerp_angle(m.turn, 0.0, soft * 0.5)
		m.real = move_toward(m.real, 1.0 if on else 0.0, delta * 5.0)
		var at: Vector2 = Vector2.from_angle(_angle(i)) * (MID * _pop(i) + 9.0 * m.lift) + _lean * (9.0 + 7.0 * m.lift)
		var pivot: Node3D = m.pivot
		var big: float = room * 0.01 / m.size * maxf(0.01, _pop(i)) * (1.0 + 0.30 * m.lift)
		var yaw: float = m.yaw + m.turn + (0.0 if on else sin(_age * 1.6 + i * 1.3) * 0.10)
		pivot.basis = Basis(Vector3.RIGHT, TILT + _lean.y * 0.16) * Basis(Vector3.UP, yaw + _lean.x * 0.16) * Basis.from_scale(Vector3.ONE * big)
		pivot.position = Vector3(at.x, -at.y + 5.0 * m.lift, 0.0) * 0.01
		where.append(Vector4(0.5 + at.x / SPAN, 0.5 + (at.y - 5.0 * m.lift) / SPAN, m.real, big * m.tall * 50.0 / SPAN))
		for r: Node3D in m.spin:
			r.rotate_y(delta * (26.0 if on else 3.0))
		for g: MeshInstance3D in m.glass:
			g.material_override = Gear._glass(on)
	where.resize(24)
	_holo.set_shader_parameter("items", where)
	_holo.set_shader_parameter("count", mini(n, 24))
	var whole := SPAN * _zoom() * _grow()
	_picture.size = Vector2(whole, whole)
	_picture.position = size * 0.5 - _picture.size * 0.5
	modulate.a = _show


func _grow() -> float:
	return lerpf(0.86, 1.0, smoothstep(0.0, 1.0, _show))


# --- Zeichnung ---

func _draw() -> void:
	if not open:
		return
	var zoom := _zoom() * _grow()
	draw_set_transform(size * 0.5 + _lean * 5.0 * zoom, 0.0, Vector2.ONE * zoom)
	var n := _all.size()
	var half := PI / n
	for i in n:
		var pop := _pop(i)
		var shape := _ring(_angle(i) - half, _angle(i) + half, INNER * pop, OUTER * pop)
		draw_colored_polygon(_moved(shape, Vector2(0, 7)), Color(0.008, 0.030, 0.062, 0.92))      # Dicke der Platte
		draw_colored_polygon(shape, Color(UiKit.INK, 0.90))
		_edge(shape, Color(Sheet.LINE, 0.55), 1.5)
		var fine := _ring(_angle(i) - half, _angle(i) + half, INNER * pop + 7.0, OUTER * pop - 7.0, 9.0)
		_edge(fine, Color(Sheet.LINE, 0.16), 1.0)
		var axis := Vector2.from_angle(_angle(i))
		draw_dashed_line(axis * (INNER + 10.0) * pop, axis * (OUTER - 10.0) * pop, Color(Sheet.LINE, 0.22), 1.0, 7.0)
		for ray: float in [INNER + 36.0, MID, OUTER - 36.0]:
			draw_arc(Vector2.ZERO, ray * pop, _angle(i) - half + 0.04, _angle(i) + half - 0.04, maxi(8, int(half * 40.0)), Color(Sheet.LINE, 0.10), 1.0)
	if _glide_on > 0.01:
		var wide := minf(half, 0.62)       # bei ein, zwei Geräten nicht das halbe Rad gelb
		var out := OUTER + 14.0 * _glide_on
		var shape := _ring(_glide - wide, _glide + wide, INNER - 3.0, out)
		draw_colored_polygon(_moved(shape, Vector2(0, 8)), Color(0.36, 0.22, 0.0, 0.95 * _glide_on))
		draw_colored_polygon(shape, Color(UiKit.SAFETY, _glide_on))
		var count := maxi(3, roundi(wide * 2.0 * out / 26.0))       # Warnband am äußeren Rand
		for k in count:
			var a := _glide - wide + 2.0 * wide * (k + 0.12) / count + 4.0 / out
			var b := a + wide / count
			if b + 0.05 < _glide + wide:
				draw_colored_polygon(PackedVector2Array([Vector2.from_angle(a) * (out - 13.0), Vector2.from_angle(b) * (out - 13.0), Vector2.from_angle(b + 0.035) * (out - 1.5), Vector2.from_angle(a + 0.035) * (out - 1.5)]), Color(BLACK, _glide_on))
		_edge(shape, Color(BLACK, _glide_on), 2.5)
	for i in n:                  # unter dem Hologramm ein Lichtkreis, unter dem echten Gerät ein Schatten
		var real: float = _models[_all[i]].real
		var at := Vector2.from_angle(_angle(i)) * MID * _pop(i) + Vector2(0, 36)
		draw_set_transform(size * 0.5 + (_lean * 5.0 + at) * zoom, 0.0, Vector2(1.0, 0.32) * zoom)
		for k in 4:
			draw_circle(Vector2.ZERO, 38.0 - k * 7.0, Color(0.16, 0.55, 1.0, 0.085).lerp(Color(0, 0, 0, 0.09), real))
		draw_arc(Vector2.ZERO, 38.0, 0, TAU, 40, Color(Sheet.LINE, 0.65 * (1.0 - real)), 1.6, true)
		draw_arc(Vector2.ZERO, 27.0, _age * 1.5, _age * 1.5 + PI * 1.3, 30, Color(Sheet.LINE, 0.40 * (1.0 - real)), 1.2, true)
	draw_set_transform(size * 0.5 + _lean * 9.0 * zoom, 0.0, Vector2.ONE * zoom)
	_hub()


func _hub() -> void:
	var r := INNER - 10.0
	draw_circle(Vector2(0, 7), r, Color(0.008, 0.030, 0.062, 0.92), true, -1.0, true)
	draw_circle(Vector2.ZERO, r, Color(UiKit.INK, 0.96), true, -1.0, true)
	draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(Sheet.LINE, 0.65), 1.5, true)
	for i in 36:                 # Skala wie an einem Winkelmesser, dreht sich mit der Auswahl
		var d := Vector2.from_angle(TAU * i / 36.0 + _glide)
		draw_line(d * r, d * (r - (10.0 if i % 3 == 0 else 5.0)), Color(Sheet.LINE, 0.55), 1.2, true)
	if pick < 0:
		return
	var d := Vector2.from_angle(_glide)
	var side := d.orthogonal() * 10.0
	draw_colored_polygon(PackedVector2Array([d * (INNER + 3.0), d * (INNER - 15.0) + side, d * (INNER - 15.0) - side]), Color(UiKit.SAFETY, _glide_on))
	var none := _all[pick] == Gadgets.NONE
	var words := ("Unequip" if none else String(Upgrades.find(_all[pick]).get("name", _all[pick]))).split(" ")
	var lines := PackedStringArray([""])
	for w in words:
		if lines[-1] and (lines[-1] + " " + w).length() > 11:
			lines.append(w)
		else:
			lines[-1] = (lines[-1] + " " + w).strip_edges()
	var px := roundi(25.0 + 5.0 * _beat)
	for i in lines.size():
		draw_string(UiKit.SIGN, Vector2(-100, (i - (lines.size() - 1) * 0.5) * 28.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 200, px, UiKit.PAPER.lerp(UiKit.SAFETY, _beat))
	draw_string(ThemeDB.fallback_font, Vector2(-80, 54), ("no gadget on %s" if none else "then press %s") % Keys.label("use"), HORIZONTAL_ALIGNMENT_CENTER, 160, 15, UiKit.MUTED)


func _edge(shape: PackedVector2Array, color: Color, width: float) -> void:
	shape.append(shape[0])
	draw_polyline(shape, color, width, true)


static func _moved(shape: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * shape


## Ringstück mit einer Fuge, die innen und außen gleich breit ist
static func _ring(from: float, to: float, r0: float, r1: float, gap := 3.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	r0 = maxf(r0, 1.0)
	r1 = maxf(r1, r0 + 1.0)
	var n := maxi(4, int((to - from) * 24.0))
	var g := minf(gap / r1, (to - from) * 0.3)
	for i in n + 1:
		p.append(Vector2.from_angle(lerpf(from + g, to - g, float(i) / n)) * r1)
	g = minf(gap / r0, (to - from) * 0.3)
	for i in n + 1:
		p.append(Vector2.from_angle(lerpf(to - g, from + g, float(i) / n)) * r0)
	return p


# --- Modelle ---

func _build(id: String) -> void:
	if _models.has(id):
		return
	var made := model(id)
	var node: Node3D = made[0]
	var pivot := Node3D.new()
	pivot.add_child(node)
	_view.add_child(pivot)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b := ModelIcon.v_transform(m, pivot) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	node.position -= box.get_center()
	var wide := Vector2(box.size.x, box.size.z).length() * 0.90       # passt auch beim Drehen
	var spin := node.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.is_in_group("rotor"))
	var glass := node.find_children("Glass", "MeshInstance3D", true, false)
	for r: Node3D in spin:
		r.remove_from_group("rotor")       # die Drohnen im Spiel gehen das Rad nichts an
	_models[id] = {"pivot": pivot, "size": maxf(wide, box.size.y * 0.95 + wide * 0.15), "yaw": made[1], "turn": 0.0, "lift": 0.0, "speed": 0.0, "real": 0.0, "tall": box.size.y * cos(TILT) + wide * sin(TILT), "spin": spin, "glass": glass}


## Modell und Grunddrehung zu einem Gerät. Ein neues Gerät braucht hier nur einen Eintrag,
## ohne Eintrag steht auf dem Feld eine Schraubenmutter.
static func model(id: String) -> Array:
	var n := Node3D.new()
	match id:
		Gadgets.NONE:            # Verbotszeichen
			_part(n, Mats.coat(Color(0.80, 0.035, 0.025), 0.28), func(m: MeshKit) -> void:
				var p := PackedVector3Array()
				for j in 40:
					p.append(Vector3(cos(TAU * j / 40.0), sin(TAU * j / 40.0), 0) * 0.20)
				m.tube(p, 0.032, 12, true)
				m.tube(MeshKit.seg(Vector3(-0.14, 0.14, 0), Vector3(0.14, -0.14, 0)), 0.028, 12))
			return [n, 0.0]
		"vk": return [Gear._crate(), 0.55]
		"vd": return [Gear._drone(), 0.5]
		"wl": return [Gear._cart(), 0.7]
		"wk":
			_part(n, Mats.safety(), func(m: MeshKit) -> void:
				m.box(Vector3(-0.35, 0.65, 0), Vector3(0.12, 1.3, 0.12), Basis(), 0.01)
				m.box(Vector3(0.10, 1.30, 0), Vector3(1.40, 0.11, 0.11), Basis(), 0.01)
				m.tube(MeshKit.seg(Vector3(-0.35, 1.62, 0), Vector3(0.62, 1.34, 0)), 0.022, 8)
				m.tube(MeshKit.seg(Vector3(-0.35, 1.30, 0), Vector3(-0.35, 1.64, 0)), 0.04, 8))
			_part(n, Mats.graphite(), func(m: MeshKit) -> void:
				m.box(Vector3(-0.35, 0.05, 0), Vector3(0.62, 0.10, 0.50), Basis(), 0.02)
				m.box(Vector3(-0.56, 1.16, 0), Vector3(0.20, 0.22, 0.20), Basis(), 0.02)
				m.tube(MeshKit.seg(Vector3(0.52, 1.26, 0), Vector3(0.52, 0.72, 0)), 0.018, 8)
				m.box(Vector3(0.52, 0.66, 0), Vector3(0.40, 0.14, 0.14), Basis(), 0.01))
			return [n, 0.45]
		"ms":
			Blend.put(Blend.GEAR, "Haken", n, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO))
			return [n, 0.4]
		"mz":
			Blend.put(Blend.GEAR, "Seilrolle", n)
			_part(n, Mats.dark(), func(m: MeshKit) -> void: m.tube(MeshKit.seg(Vector3(0, -0.002, -0.24), Vector3(0, -0.002, 0.24)), 0.010, 10))
			return [n, 0.9]
		"mr":                    # Druckknopf im Gehäuse
			_part(n, Mats.safety(), func(m: MeshKit) -> void: m.box(Vector3(0, 0.05, 0), Vector3(0.34, 0.10, 0.34), Basis(), 0.03))
			_part(n, Mats.graphite(), func(m: MeshKit) -> void: m.lathe(Vector3(0, 0.10, 0), [Vector2(0.145, 0.0), Vector2(0.145, 0.03), Vector2(0.125, 0.045), Vector2(0.0, 0.045)], 36))
			_part(n, Mats.coat(Color(0.80, 0.035, 0.025), 0.28), func(m: MeshKit) -> void: m.lathe(Vector3(0, 0.145, 0), [Vector2(0.105, 0.0), Vector2(0.105, 0.045), Vector2(0.085, 0.075), Vector2(0.045, 0.092), Vector2(0.0, 0.096)], 36))
			return [n, 0.6]
		"ro":                    # Kopf eines Robos
			for q: Array in [["Kopf", Vector3.ZERO], ["Augen", Vector3.ZERO], ["Mund", Vector3.ZERO], ["Helm", Vector3.ZERO]]:
				Blend.put(Blend.FIGURE, q[0], n, Transform3D(Basis(), q[1]))
			return [n, PI + 0.45]
		"sn":
			Blend.put(Blend.GEAR, "Schubsgewehr", n)
			return [n, PI * 0.5 + 0.35]
		"ia": return [Gear._lamp(), PI + 0.5]
		"im":                    # kurzer Mast, der echte wäre auf dem Feld nur ein Strich
			_part(n, Mats.graphite(), func(m: MeshKit) -> void:
				m.tube(MeshKit.seg(Vector3(0, 0.10, 0), Vector3(0, 1.30, 0)), 0.045, 12)
				for k in 4:
					m.tube(MeshKit.seg(Vector3(0, 0.45, 0), Vector3(cos(k * PI * 0.5 + 0.8) * 0.42, 0.03, sin(k * PI * 0.5 + 0.8) * 0.42)), 0.026, 8))
			_part(n, Mats.safety(), func(m: MeshKit) -> void:
				m.box(Vector3(0, 1.30, 0), Vector3(0.95, 0.07, 0.07), Basis(), 0.01)
				for x: float in [-0.25, 0.25]:
					for y: float in [1.14, 1.47]:
						m.box(Vector3(x, y, -0.02), Vector3(0.44, 0.28, 0.16), Basis(), 0.03))
			_part(n, Mats.shell(), func(m: MeshKit) -> void:
				for x: float in [-0.25, 0.25]:
					for y: float in [1.14, 1.47]:
						m.box(Vector3(x, y, -0.105), Vector3(0.37, 0.21, 0.02), Basis(), 0.01)).name = "Glass"
			return [n, PI + 0.5]
		"iv":                    # halb gebautes Haus, das Dach ist noch Hologramm
			_part(n, Mats.shell(), func(m: MeshKit) -> void: m.box(Vector3(0, 0.20, 0), Vector3(0.62, 0.36, 0.78), Basis(), 0.012))
			_part(n, Mats.graphite(), func(m: MeshKit) -> void:
				m.box(Vector3(0, 0.0, 0), Vector3(0.78, 0.05, 0.94), Basis(), 0.012)
				m.box(Vector3(0, 0.155, -0.392), Vector3(0.17, 0.27, 0.02), Basis(), 0.004)
				for z: float in [-0.18, 0.18]:
					m.box(Vector3(0.312, 0.23, z), Vector3(0.02, 0.14, 0.17), Basis(), 0.004))
			_part(n, Mats.glowing(Color(0.25, 0.70, 1.0), 1.7), func(m: MeshKit) -> void:
				for z: float in [-0.45, -0.15, 0.15, 0.45]:
					for s: float in [-1.0, 1.0]:
						m.tube(MeshKit.seg(Vector3(s * 0.40, 0.36, z), Vector3(0, 0.74, z)), 0.013, 6)
				for q: Vector2 in [Vector2(-0.40, 0.36), Vector2(-0.20, 0.55), Vector2(0, 0.74), Vector2(0.20, 0.55), Vector2(0.40, 0.36)]:
					m.tube(MeshKit.seg(Vector3(q.x, q.y, -0.45), Vector3(q.x, q.y, 0.45)), 0.013, 6))
			return [n, PI - 0.65]
		"if":                    # drei Farbscheiben in den Farben der Werkzeuge
			for k in 3:
				var at := Vector3(0, 0.17, 0).rotated(Vector3.BACK, TAU * k / 3.0) + Vector3(0, 0, (k - 1) * 0.055)
				_part(n, Mats.dark(), func(m: MeshKit) -> void:
					var p := PackedVector3Array()
					for j in 32:
						p.append(at + Vector3(cos(TAU * j / 32.0), sin(TAU * j / 32.0), 0) * 0.20)
					m.tube(p, 0.020, 8, true))
				var glass := StandardMaterial3D.new()
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.albedo_color = Color(Mats.TONES[k], 0.72)
				glass.roughness = 0.08
				glass.cull_mode = BaseMaterial3D.CULL_DISABLED
				glass.emission_enabled = true
				glass.emission = Mats.TONES[k] * 0.35
				var disc := MeshInstance3D.new()
				var c := CylinderMesh.new()
				c.top_radius = 0.195
				c.bottom_radius = 0.195
				c.height = 0.012
				disc.mesh = c
				disc.material_override = glass
				disc.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
				n.add_child(disc)
			return [n, 0.35]
	_part(n, Mats.bright(), func(m: MeshKit) -> void:
		m.lathe(Vector3.ZERO, [Vector2(0.10, -0.07), Vector2(0.17, -0.07), Vector2(0.20, -0.05), Vector2(0.20, 0.05), Vector2(0.17, 0.07), Vector2(0.10, 0.07), Vector2(0.10, -0.07)], 6))
	return [n, 0.3]


static func _part(to: Node3D, mat: Material, make: Callable) -> MeshInstance3D:
	var m := MeshKit.new()
	make.call(m)
	var i := MeshInstance3D.new()
	i.mesh = m.mesh()
	i.material_override = mat
	to.add_child(i)
	return i
