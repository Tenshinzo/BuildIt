class_name World
extends Node3D
## Himmel, Sonne, Gelände und Grafikstufen. Die Tageszeit kommt aus dem Bauzustand.

const DAY_SECONDS := 900.0
const DEPOT := Vector3(0, 0, 22.0)      ## Weg zum Lager: hin, holen und zurück etwa 20 Sekunden
static var middle := Vector2(0, 10)     ## Mitte und Radius des ebenen Geländes, aus dem Bauplan
static var radius := 46.0
static var valley := false              ## am Bahnhof schneiden die Gleise ein flaches Tal durch die Hügel

var env := Environment.new()
var sun := DirectionalLight3D.new()
var spot := Vector4(0, 0, 3.0, 3.6)     ## Bauplatz: Mitte und halbe Größe in der Ebene
var path := Vector4(0, 3.6, DEPOT.x, DEPOT.z)
var camera_attributes := CameraAttributesPractical.new()
var quality := 2

var clouds := Clouds.new()
var _bounce := OmniLight3D.new()
var _dust := FogVolume.new()
var grass: Meadow
var _plan: Plan
var _far_shadow := 55.0
var _calm := 0.0                         ## 1 = im fertigen Saal, die Schatten reichen dann nur so weit wie der Saal
var _land: Node3D                       ## Boden, Gras und Wald dieser Baustelle


func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)
	var sky := Sky.new()
	add_child(clouds)
	sky.sky_material = clouds.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.10
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.5
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.5
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_read_sky_light = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_gi_inject = 0.4
	env.volumetric_fog_ambient_inject = 0.0

	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_angular_distance = 0.4
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0

	camera_attributes.auto_exposure_enabled = true
	camera_attributes.auto_exposure_scale = 0.34
	camera_attributes.auto_exposure_speed = 1.2
	camera_attributes.auto_exposure_min_sensitivity = 60.0
	camera_attributes.auto_exposure_max_sensitivity = 900.0

	_dust.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_dust.size = Vector3(4.6, 5.0, 5.6)
	_dust.position = Vector3(0, 2.7, 0)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/fog.gdshader")
	_dust.material = fm
	add_child(_dust)
	set_dust(0.0)
	# Vom Fensterfleck zurückgeworfenes Licht, das die Näherung in kleinen Räumen verschluckt
	_bounce.position = Vector3(0.1, 1.5, -0.6)
	_bounce.omni_range = 5.0
	_bounce.omni_attenuation = 0.6
	_bounce.light_color = Color(1.0, 0.86, 0.72)
	_bounce.light_specular = 0.0
	_bounce.light_bake_mode = Light3D.BAKE_DISABLED
	_bounce.light_volumetric_fog_energy = 0.0
	_bounce.visible = false
	add_child(_bounce)

	lay()


## Gelände für einen Bauplan. Kann später mit einem anderen neu angelegt werden.
func survey(plan: Plan) -> void:
	middle = plan.middle
	radius = plan.radius
	spot = plan.spot
	valley = not plan.tracks.is_empty()
	_plan = plan
	path = Vector4(plan.spot.x if plan.kind == Plan.BIRDHOUSE else 0.0, {Plan.BIRDHOUSE: plan.spot.y, Plan.STATION: 10.0}.get(plan.kind, 3.6), DEPOT.x, DEPOT.z)
	if is_inside_tree():
		lay()
		grass.set_quality(quality)


func lay() -> void:
	if _land:
		_land.queue_free()
	_land = Node3D.new()
	add_child(_land)
	_calm = 0.0
	grass = Meadow.new()
	grass.calmed.connect(func(to: float) -> void:
		_calm = to
		sun.directional_shadow_max_distance = lerpf(_far_shadow, minf(_far_shadow, 36.0), to))
	_ground()
	_forest()
	if valley:
		_land.add_child(FarTracks.new(_plan))


## Höhe des Geländes: flach auf der Baustelle, Hügel ringsum
static func height(x: float, z: float, nz: FastNoiseLite) -> float:
	var d := Vector2(x - middle.x, z - middle.y).length()
	var out := smoothstep(radius - 6.0, radius + 70.0, d)
	if valley and x < middle.x:
		var there := Station.TO.origin.x - Station.FROM - Station.LONG - x       # so weit hinter den Bahnsteigen
		out *= maxf(smoothstep(22.0, 52.0, absf(z - Station.TO.origin.z + 17.0)), smoothstep(Station.FAR - 15.0, Station.FAR + 60.0, there))
	return out * (9.0 + nz.get_noise_2d(x, z) * 16.0 + nz.get_noise_2d(x * 3.0, z * 3.0) * 3.0)


func _ground() -> void:
	var nz := FastNoiseLite.new()
	nz.frequency = 0.011
	nz.seed = 4
	var m := MeshKit.new()
	var ring := [0.0, 8.0, 18.0, 30.0, 42.0, 52.0, 62.0, 74.0, 88.0, 104.0, 124.0, 150.0, 190.0, 250.0]
	for i in ring.size():              # der flache Teil wächst mit
		ring[i] *= radius / 46.0
	var sides := 144 if valley else 72
	for i in ring.size() - 1:
		for s in sides:
			var p := []
			var n := []
			for q in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (s + q[1]) / sides
				var x: float = cos(a) * ring[i + q[0]] + middle.x
				var z: float = sin(a) * ring[i + q[0]] + middle.y
				var h := height(x, z, nz)
				p.append(Vector3(x, h, z))
				n.append(Vector3(h - height(x + 1.0, z, nz), 1.0, h - height(x, z + 1.0, nz)).normalized())
			m.quads(p[0], p[1], p[2], p[3], n[0], n[1], n[2], n[3])
	var g := MeshInstance3D.new()
	g.mesh = m.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	mat.set_shader_parameter("tex_albedo", Mats.tex("plain_a"))
	mat.set_shader_parameter("tex_normal", Mats.tex("plain_n"))
	for q: Array in [["albedo", "a"], ["normal", "n"], ["orm", "o"]]:
		mat.set_shader_parameter("gravel_" + q[0], Mats.tex("gravel_" + q[1]))
	mat.set_shader_parameter("spot", spot)
	mat.set_shader_parameter("path", path)
	if _plan:
		cover(mat, _plan)
		var holes := _plan.holes()
		mat.set_shader_parameter("hole_count", mini(holes.size(), 8))
		holes.resize(8)
		mat.set_shader_parameter("holes", holes)
	g.material_override = mat
	_land.add_child(g)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	_land.add_child(body)

	grass.setup(nz, spot, path, _plan)
	_land.add_child(grass)


## Beton und Kies, für Boden und Gras gleich
static func cover(mat: ShaderMaterial, plan: Plan) -> void:
	for q: Array in [["pads", "pad_count", plan.pads], ["gravels", "gravel_count", plan.gravel]]:
		var all: Array[Vector4] = q[2].duplicate()
		mat.set_shader_parameter(q[1], all.size())
		all.resize(4)
		mat.set_shader_parameter(q[0], all)


## Breite und Höhe der gebackenen Tannen in Metern, siehe tools/bake_trees.py
const FIRS: Array[Vector2] = [Vector2(7.2, 19.1), Vector2(6.5, 14.2), Vector2(5.6, 9.0), Vector2(4.7, 8.0)]


## Der Waldrand: echte Tannen, von acht Seiten gebacken. Je Baum zwei Dreiecke statt früher 570.
func _forest() -> void:
	var nz := FastNoiseLite.new()
	nz.frequency = 0.011
	nz.seed = 4
	var r := RandomNumberGenerator.new()
	r.seed = 21
	# Der Wald steht rundum. In Sektoren geteilt fällt weg, was hinter dem Betrachter oder hinter Mauern liegt.
	var sectors: Array[Array] = []
	for i in 20:
		sectors.append([])
	for i in 760:
		var a := r.randf() * TAU
		var d := r.randf_range(radius + 14.0, radius + 129.0)
		var x := cos(a) * d + middle.x
		var z := sin(a) * d + middle.y
		while valley and x < middle.x and absf(z - Station.TO.origin.z + 17.0) < 20.0:      # auf den Gleisen steht kein Baum
			a = r.randf() * TAU
			x = cos(a) * d + middle.x
			z = sin(a) * d + middle.y
		var near := d < radius + 45.0
		var v := r.randf()
		var kind := (2 if v < 0.35 else 3 if v < 0.60 else 1 if v < 0.82 else 0) if near else (0 if v < 0.40 else 1 if v < 0.72 else 2)      # vorn die kleinen, dicht bis zum Boden
		var s := r.randf_range(0.80, 1.25)
		var size: Vector2 = FIRS[kind] * s
		var tree := Transform3D(Basis.from_scale(Vector3(size.x, size.y, size.x)), Vector3(x, height(x, z, nz) - (0.50 if kind < 2 else 0.25) * s, z))
		sectors[int(fposmod(a, TAU) / TAU * 19.999)].append([tree, Color(kind, r.randf() * TAU, r.randf_range(0.50, 0.78), r.randf())])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree.gdshader")
	mat.set_shader_parameter("tex", load("res://textures/trees/firs_c.webp"))
	mat.set_shader_parameter("shape", load("res://textures/trees/firs_n.webp"))
	var mesh := QuadMesh.new()
	mesh.center_offset = Vector3(0, 0.5, 0)
	mesh.custom_aabb = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)      # der Shader dreht die Fläche
	for trees in sectors:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = trees.size()
		for i in trees.size():
			mm.set_instance_transform(i, trees[i][0])
			mm.set_instance_custom_data(i, trees[i][1])
		var t := MultiMeshInstance3D.new()
		t.multimesh = mm
		t.material_override = mat
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_land.add_child(t)


## clock: 0 Mitternacht, 0,25 Sonnenaufgang, 0,5 Mittag, 0,75 Sonnenuntergang
static func is_night(clock: float) -> bool:
	return clock < 0.23 or clock > 0.77


const RISE := 0.225              ## hier wechselt das Licht zwischen Sonne und Mond, beide sind dann ganz dunkel
const SET := 0.775


## Wie hell der Tag ist: 0 in der Nacht, 1 am Tag, dazwischen ohne Sprung
static func daylight(clock: float) -> float:
	return smoothstep(0.0, 0.25, sin(clampf((clock - RISE) / (SET - RISE), 0.0, 1.0) * PI))


## Die Sonne wandert in jedem Bild. Der Himmel ist teurer, ihn braucht es nur ein paar Mal je Sekunde.
func apply_time(clock: float, all := true) -> void:
	var day := clampf((clock - RISE) / (SET - RISE), 0.0, 1.0)
	var high := sin(day * PI)
	var night := clock < RISE or clock > SET
	var az := (clock - 0.5) * TAU * 0.52
	var el := deg_to_rad(4.0 + 42.0 * high)
	if night:      # der Mond steht fest über dem Wald
		az = -0.5
		el = 0.75
	var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sun.look_at_from_position(dir * 10.0, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("sun_dir", dir)
	clouds.set_clock(clock)
	var warm := 1.0 - smoothstep(0.10, 0.75, high)
	var light := daylight(clock)
	if night:
		var deep := smoothstep(0.0, 0.03, minf(absf(clock - RISE), absf(clock - SET)))
		sun.light_color = Color(0.55, 0.68, 1.0)
		sun.light_energy = 0.75 * deep
		sun.light_volumetric_fog_energy = 2.0
	else:
		sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.62, 0.34), warm)
		sun.light_energy = 7.0 * light * lerpf(1.0, 0.7, warm)
		sun.light_volumetric_fog_energy = 1.3
	if not all:
		return
	# Dämmerung: Wenn die Sonne weg und der Mond noch nicht da ist, leuchtet der Himmel nach.
	var dusk := 1.0 - smoothstep(0.0, 0.03, minf(absf(clock - RISE), absf(clock - SET)))
	var top := Color(0.030, 0.050, 0.115).lerp(Color(0.10, 0.13, 0.30), dusk).lerp(Color(0.20, 0.38, 0.66).lerp(Color(0.16, 0.24, 0.50), warm), light)
	var horizon := Color(0.085, 0.120, 0.215).lerp(Color(0.42, 0.33, 0.42), dusk).lerp(Color(0.74, 0.82, 0.90).lerp(Color(1.0, 0.62, 0.42), warm), light)
	clouds.paint(top, horizon, Color(0.05, 0.06, 0.08).lerp(Color(0.16, 0.15, 0.11), light), sun.light_color.srgb_to_linear() * sun.light_energy, light)
	clouds.sky.set_shader_parameter("moon", smoothstep(0.0, 0.03, minf(absf(clock - RISE), absf(clock - SET))) if night else -1.0)
	env.ambient_light_energy = 1.0 + 0.8 * dusk * (1.0 - light)
	_bounce.light_energy = 0.65 * light
	_bounce.visible = quality == 2 and _dust.visible and light > 0.01
	env.glow_intensity = lerpf(0.15, 0.45, light)      # nachts ist die Belichtung hoch, da würden Lampen sonst strahlen
	camera_attributes.auto_exposure_scale = lerpf(0.24, 0.34, light)      # die Nacht bleibt dunkler als der Tag, auch im Licht der Lampen
	env.fog_light_color = horizon
	env.fog_light_energy = lerpf(0.6, 0.9, light)
	env.fog_density = lerpf(0.006, 0.0026, light)      # am Tag klare Luft, sonst steht der Wald milchig vor dem Himmel
	RenderingServer.global_shader_parameter_set("sky_light", horizon.lerp(Color.WHITE, 0.3) * lerpf(0.30, 1.0, light))
	RenderingServer.global_shader_parameter_set("holo_gain", lerpf(0.35, 1.5, light))


## 0 niedrig, 1 mittel, 2 hoch
func set_quality(q: int) -> void:
	quality = q
	env.sdfgi_enabled = q == 2
	env.ssil_enabled = q == 2
	env.ssao_enabled = q > 0
	env.ssr_enabled = false
	env.volumetric_fog_enabled = true
	RenderingServer.environment_set_volumetric_fog_volume_size([48, 72, 96][q], [48, 64, 80][q])
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	_far_shadow = [30.0, 45.0, 55.0][q]
	sun.directional_shadow_max_distance = lerpf(_far_shadow, minf(_far_shadow, 36.0), _calm)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	grass.set_quality(q)
	clouds.set_quality(q)
	var vp := get_viewport()
	# FSR2 rechnet mit weniger Bildpunkten und glättet dabei selbst die Kanten.
	vp.use_taa = false
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = [0.5, 0.59, 0.70][q]


## Das indirekte Licht kennt neue Wände erst nach einem Neustart der Berechnung.
func rebuild_light() -> void:
	if quality < 2:
		return
	env.sdfgi_enabled = false
	await get_tree().process_frame
	env.sdfgi_enabled = quality == 2


## Staub gibt es erst, wenn Wände und Dach den Raum schließen.
func set_dust(amount: float) -> void:
	_dust.visible = amount > 0.0
	(_dust.material as ShaderMaterial).set_shader_parameter("density", 0.05 * amount)
