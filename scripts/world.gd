class_name World
extends Node3D
## Himmel, Sonne, Gelände und Grafikstufen. Die Tageszeit kommt aus dem Bauzustand.

const DAY_SECONDS := 900.0
const DEPOT := Vector3(0, 0, 22.0)      ## Weg zum Lager: hin, holen und zurück etwa 20 Sekunden
const RADIUS := 46.0

var env := Environment.new()
var sun := DirectionalLight3D.new()
var camera_attributes := CameraAttributesPractical.new()
var quality := 2

var _sky := ProceduralSkyMaterial.new()
var _bounce := OmniLight3D.new()
var _dust := FogVolume.new()
var _grass: MultiMeshInstance3D


func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)
	var sky := Sky.new()
	sky.sky_material = _sky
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

	_ground()
	_forest()


## Höhe des Geländes: flach auf der Baustelle, Hügel ringsum
static func height(x: float, z: float, nz: FastNoiseLite) -> float:
	var d := Vector2(x, z - 10.0).length()
	var out := smoothstep(RADIUS - 6.0, RADIUS + 70.0, d)
	return out * (9.0 + nz.get_noise_2d(x, z) * 16.0 + nz.get_noise_2d(x * 3.0, z * 3.0) * 3.0)


func _ground() -> void:
	var nz := FastNoiseLite.new()
	nz.frequency = 0.011
	nz.seed = 4
	var m := MeshKit.new()
	var ring := [0.0, 8.0, 18.0, 30.0, 42.0, 52.0, 62.0, 74.0, 88.0, 104.0, 124.0, 150.0, 190.0, 250.0]
	var sides := 72
	for i in ring.size() - 1:
		for s in sides:
			var p := []
			var n := []
			for q in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (s + q[1]) / sides
				var x: float = cos(a) * ring[i + q[0]]
				var z: float = sin(a) * ring[i + q[0]] + 10.0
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
	mat.set_shader_parameter("path", Vector4(0, 3.6, DEPOT.x, DEPOT.z))
	g.material_override = mat
	add_child(g)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)

	# Grasbüschel, nahe der Baustelle und nicht auf dem Weg
	var tuft := MeshKit.new()
	for k in 6:
		var a := k * 1.05
		var side := Vector3(cos(a), 0, sin(a)) * 0.008
		var at := Vector3(cos(a * 2.3), 0, sin(a * 2.3)) * 0.05
		var lean := Vector3(cos(a * 2.7), 0, sin(a * 2.7)) * 0.10
		for t in 2:
			var f0 := t / 2.0
			var f1 := (t + 1) / 2.0
			tuft.quad(at - side * (1 - f0) + lean * f0 * f0 + Vector3(0, 0.26 * f0, 0), at + side * (1 - f0) + lean * f0 * f0 + Vector3(0, 0.26 * f0, 0), at + side * (1 - f1) + lean * f1 * f1 + Vector3(0, 0.26 * f1, 0), at - side * (1 - f1) + lean * f1 * f1 + Vector3(0, 0.26 * f1, 0), Vector3(0, 0.9, 0.3).normalized(), Vector2(0, 1 - f0), Vector2(1, 1 - f0), Vector2(1, 1 - f1), Vector2(0, 1 - f1))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft.mesh()
	var spots: Array[Transform3D] = []
	var r := RandomNumberGenerator.new()
	r.seed = 3
	while spots.size() < 52000:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 44.0
		var x := cos(a) * d
		var z := sin(a) * d + 10.0
		var house := Vector2(maxf(absf(x) - 3.0, 0.0), maxf(absf(z) - 3.6, 0.0)).length()
		var way := absf(x) if z > 3.0 and z < DEPOT.z else 99.0
		if house < 2.6 + r.randf() * 2.0 or way < 1.3 + r.randf() * 0.8 or Vector2(x, z - DEPOT.z).length() < 5.0 + r.randf() * 2.0:
			continue
		var s := r.randf_range(0.35, 1.0)
		spots.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * 1.3, s, s * 1.3)), Vector3(x, -0.01, z)))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		var v := r.randf()
		mm.set_instance_color(i, Color(0.07 + 0.08 * v, 0.115 + 0.06 * v, 0.028 + 0.02 * v))
	_grass = MultiMeshInstance3D.new()
	_grass.multimesh = mm
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/grass.gdshader")
	_grass.material_override = gm
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_grass)


func _forest() -> void:
	var nz := FastNoiseLite.new()
	nz.frequency = 0.011
	nz.seed = 4
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var m := MeshKit.new()
	m.lathe(Vector3(), [Vector2(0.22, -0.5), Vector2(0.12, 2.0)], 6)
	for k in 15:
		var y := 0.9 + k * 0.50
		var w := 2.0 * pow(1.0 - k / 15.8, 0.85)
		for i in 19:
			var a := TAU * i / 19.0 + k * 0.7
			var a2 := a + TAU / 19.0 * 1.3
			var am := (a + a2) * 0.5
			var reach := w * r.randf_range(0.62, 1.2)
			var tip := Vector3(cos(am) * reach, y - 0.45 + r.randf() * 0.25, sin(am) * reach)
			var top := Vector3(0, y + 0.75, 0)
			var n := Vector3(cos(am), 0.8, sin(am)).normalized()
			m.tri(top, Vector3(cos(a) * w * 0.62, y - 0.02, sin(a) * w * 0.55), tip, n, n, n)
			m.tri(top, tip, Vector3(cos(a2) * w * 0.62, y - 0.02, sin(a2) * w * 0.55), n, n, n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m.mesh()
	mm.instance_count = 520
	for i in mm.instance_count:
		var a := r.randf() * TAU
		var d := r.randf_range(RADIUS + 14.0, 175.0)
		var x := cos(a) * d
		var z := sin(a) * d + 10.0
		var s := r.randf_range(0.7, 1.7)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.9, 1.3), s)), Vector3(x, height(x, z, nz) - 0.2, z)))
		var v := r.randf()
		mm.set_instance_color(i, Color(0.030 + 0.03 * v, 0.060 + 0.035 * v, 0.030 + 0.012 * v))
	var t := MultiMeshInstance3D.new()
	t.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	t.material_override = mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(t)


## clock: 0 Mitternacht, 0,25 Sonnenaufgang, 0,5 Mittag, 0,75 Sonnenuntergang
static func is_night(clock: float) -> bool:
	return clock < 0.23 or clock > 0.77


func apply_time(clock: float) -> void:
	var day := clampf((clock - 0.22) / 0.56, 0.0, 1.0)
	var high := sin(day * PI)
	var night := is_night(clock)
	var az := (clock - 0.5) * TAU * 0.52
	var el := deg_to_rad(4.0 + 42.0 * high)
	if night:      # der Mond steht fest über dem Wald
		az = -0.5
		el = 0.75
	var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sun.look_at_from_position(dir * 10.0, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("sun_dir", dir)
	var warm := 1.0 - smoothstep(0.10, 0.75, high)
	var fade := smoothstep(0.0, 0.10, high)
	if night:
		var deep := smoothstep(0.0, 0.03, minf(absf(clock - 0.23), absf(clock - 0.77)))
		sun.light_color = Color(0.55, 0.68, 1.0)
		sun.light_energy = 0.75 * deep
		sun.light_volumetric_fog_energy = 2.0
	else:
		sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.62, 0.34), warm)
		sun.light_energy = 7.0 * fade * lerpf(1.0, 0.7, warm)
		sun.light_volumetric_fog_energy = 1.3
	var light := 0.0 if night else fade
	_sky.sky_top_color = Color(0.030, 0.050, 0.115).lerp(Color(0.20, 0.38, 0.66).lerp(Color(0.16, 0.24, 0.50), warm), light)
	_sky.sky_horizon_color = Color(0.085, 0.120, 0.215).lerp(Color(0.74, 0.82, 0.90).lerp(Color(1.0, 0.62, 0.42), warm), light)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color(0.05, 0.06, 0.08).lerp(Color(0.16, 0.15, 0.11), light)
	_sky.sky_curve = 0.22
	_sky.sun_angle_max = 9.0
	env.ambient_light_energy = 1.0
	_bounce.light_energy = 0.65 * light
	_bounce.visible = quality == 2 and _dust.visible and light > 0.01
	env.fog_light_color = _sky.sky_horizon_color
	env.fog_light_energy = lerpf(0.6, 0.9, light)
	RenderingServer.global_shader_parameter_set("sky_light", _sky.sky_horizon_color.lerp(Color.WHITE, 0.3) * lerpf(0.30, 1.0, light))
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
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	sun.directional_shadow_max_distance = [30.0, 45.0, 55.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_grass.multimesh.visible_instance_count = [12000, 28000, 52000][q]
	var vp := get_viewport()
	vp.use_taa = q == 2      # FSR2 glättet selbst
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if q < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.6, 0.77, 1.0][q]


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
