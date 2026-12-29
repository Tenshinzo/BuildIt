class_name ModelIcon
extends TextureRect
## Zeigt ein 3D-Modell als kleines Bild in der Oberfläche. Gezeichnet wird nur einmal je Modell.

const WARM := Color(1.0, 0.93, 0.82)

static var _done := {}      ## Schlüssel -> fertiges Bild, von allen Fenstern gemeinsam benutzt

var _key := ""


func _init(px := Vector2(96, 72)) -> void:
	custom_minimum_size = px
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## make liefert das Modell (Node3D). Gleicher Schlüssel heißt gleiches Bild.
func show_model(key: String, make: Callable, turn := Vector3(0.0, 0.0, 0.0)) -> void:
	if key == _key:
		return
	_key = key
	if _done.has(key):
		texture = _done[key]
		return
	if DisplayServer.get_name() == "headless":
		return
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.size = Vector2i(custom_minimum_size * 2.0)
	v.msaa_3d = Viewport.MSAA_4X
	v.use_taa = false
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var model: Node3D = make.call()
	var pivot := Node3D.new()
	pivot.basis = Basis.from_euler(turn)
	pivot.add_child(model)
	v.add_child(pivot)
	light(v)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	v.add_child(cam)
	add_child(v)
	# Ausschnitt passend zum Modell
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var b := v_transform(m, v) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var mid := box.get_center()
	cam.position = mid + Vector3(0, 0, 5)
	cam.size = maxf(box.size.y, box.size.x * v.size.y / v.size.x) * 1.10
	cam.current = true
	texture = v.get_texture()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(v):
		return
	var im := v.get_texture().get_image()
	if im == null or im.is_empty():
		return
	_done[key] = ImageTexture.create_from_image(im)
	if _key == key:
		texture = _done[key]
	v.queue_free()


## Himmel und Licht für kleine Modellszenen, auch fürs Auswahlrad
static func light(v: SubViewport) -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0, 0, 0, 0)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.75, 0.86, 1.0)
	e.environment.ambient_light_energy = 0.55
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.9, 0.95, 1.0)
	sm.sky_horizon_color = Color(0.55, 0.60, 0.66)
	sm.ground_bottom_color = Color(0.10, 0.11, 0.13)
	sm.ground_horizon_color = Color(0.30, 0.31, 0.33)
	sky.sky_material = sm
	e.environment.sky = sky
	e.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.environment.tonemap_exposure = 1.35
	v.add_child(e)
	for q in [[Vector3(-0.6, -0.8, -0.9), 2.4, WARM], [Vector3(0.9, -0.1, -0.5), 1.0, Color(0.6, 0.8, 1.0)]]:
		var l := DirectionalLight3D.new()
		l.basis = Basis.looking_at(q[0])
		l.light_energy = q[1]
		l.light_color = q[2]
		v.add_child(l)


static func v_transform(n: Node3D, stop: Node) -> Transform3D:
	var x := Transform3D()
	var at: Node = n
	while at and at != stop:
		if at is Node3D:
			x = (at as Node3D).transform * x
		at = at.get_parent()
	return x


## Werkzeug in der Stufe, die der Spieler gerade hat
func show_tool(act: int, tier: int) -> void:
	show_model("tool%d_%d" % [act, tier], func() -> Node3D: return ToolModels.make(act, tier), [Vector3(0.0, 0.35, -0.75), Vector3(0.35, 0.0, 0.10), Vector3(0.25, 0.0, -2.2)][act])
