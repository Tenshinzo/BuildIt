class_name Smoke
extends Node3D
## Rauch aus dem Schornstein. Auf mittlerer und hoher Grafik wird die Fahne durch den Raum gerechnet (shaders/smoke.gdshader),
## auf niedriger sind es Wolkenbilder. In der Ferne und bei mehreren Zügen reichen weniger Schritte.

const TALL := 7.0
const WIND := Vector3(0.9, 0.0, 0.5)             ## so weit trägt der Wind die Fahne oben, in der Welt
const STEPS: Array[float] = [0.0, 18.0, 26.0]    ## je Grafikstufe, 0 = Wolkenbilder

static var _noise: NoiseTexture3D
static var _hull: ArrayMesh
static var _puff: ShaderMaterial
static var _shown := 0                           ## so viele Fahnen rechnen gerade

var world: World
var _mat := ShaderMaterial.new()
var _cloud := MeshInstance3D.new()
var _bits: GPUParticles3D
var _drift := Vector3.ZERO
var _power := 0.35
var _time := 0.0


func _init() -> void:
	if _noise == null:
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_PERLIN
		nz.frequency = 0.045
		nz.fractal_octaves = 3
		nz.seed = 12
		_noise = NoiseTexture3D.new()
		_noise.width = 64
		_noise.height = 64
		_noise.depth = 64
		_noise.seamless = true
		_noise.noise = nz
		_hull = _shell()
	_mat.shader = load("res://shaders/smoke.gdshader")
	_mat.set_shader_parameter("noise", _noise)
	_mat.set_shader_parameter("tall", TALL)
	_cloud.mesh = _hull
	_cloud.material_override = _mat
	_cloud.custom_aabb = AABB(Vector3(-13, -0.5, -13), Vector3(26, TALL + 1.0, 26))
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_cloud)
	_bits = _particles()
	add_child(_bits)


func _enter_tree() -> void:
	_shown += 1


func _exit_tree() -> void:
	_shown -= 1


## forward: Tempo der Lok in m/s in Fahrtrichtung vorwärts (nach -z), rückwärts negativ
func run(forward: float, delta: float) -> void:
	var q := world.quality if world else 2
	_cloud.visible = q > 0
	_bits.emitting = q == 0
	_bits.visible = q == 0
	var speed := absf(forward)
	_power = move_toward(_power, clampf(0.35 + speed * 0.09, 0.0, 1.0), delta * 0.5)
	if q == 0:
		_bits.amount_ratio = clampf(0.25 + speed * 0.12, 0.0, 1.0)
		return
	_time += delta
	var to := (global_basis.inverse() * WIND).normalized() * WIND.length() + Vector3(0, 0, clampf(forward * 1.1, -9.0, 9.0))
	_drift = _drift.lerp(to, 1.0 - exp(-delta * 1.4))
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	var steps := STEPS[q] * lerpf(1.0, 0.40, smoothstep(14.0, 60.0, far)) / (1.0 + 0.25 * (_shown - 1))
	# Mitten in der Fahne füllt sie das ganze Bild, dort sieht man die gröberen Schritte nicht.
	if cam:
		var q2 := global_transform.affine_inverse() * cam.global_position
		var u := clampf(q2.y / TALL, 0.0, 1.0)
		steps *= lerpf(0.65, 1.0, smoothstep(1.5, 4.5, q2.distance_to(Vector3(_drift.x, 0, _drift.z) * pow(u, 1.45) + Vector3.UP * u * TALL)))
	_mat.set_shader_parameter("steps", maxf(8.0, roundf(steps)))
	_mat.set_shader_parameter("frame", float(Engine.get_process_frames() % 64))
	_mat.set_shader_parameter("drift", _drift)
	_mat.set_shader_parameter("power", _power)
	_mat.set_shader_parameter("time_", _time)
	if world:
		var c := world.sun.light_color.srgb_to_linear() * world.sun.light_energy
		_mat.set_shader_parameter("light", Vector3(c.r, c.g, c.b))
		var s := world.env.fog_light_color.srgb_to_linear() * world.env.fog_light_energy
		_mat.set_shader_parameter("sky", Vector3(s.r, s.g, s.b) * 0.75)


## Geschlossener Zylinder mit Ringen, den der Shader der Fahne nach biegt
static func _shell() -> ArrayMesh:
	var k := MeshKit.new()
	var at := func(i: int, j: int) -> Vector3: return Vector3(cos(TAU * i / 16.0), j / 9.0, sin(TAU * i / 16.0))
	for i in 16:
		for j in 9:
			var n: Vector3 = at.call(i, 0)
			var m: Vector3 = at.call(i + 1, 0)
			k.quads(at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1), n, m, m, n)
		for j: int in [0, 9]:
			var up := Vector3(0, -1.0 if j == 0 else 1.0, 0)
			k.tri(Vector3(0, j / 9.0, 0), at.call(i, j), at.call(i + 1, j), up, up, up)
	return k.mesh()


## Für niedrige Grafik: viele ungleiche Wolkenbilder, die drehen, zerfasern und verwehen
static func _particles() -> GPUParticles3D:
	if _puff == null:
		_puff = ShaderMaterial.new()
		_puff.shader = load("res://shaders/steam.gdshader")
		var nz := FastNoiseLite.new()
		nz.frequency = 0.013
		nz.fractal_octaves = 5
		nz.seed = 8
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.generate_mipmaps = true
		t.noise = nz
		_puff.set_shader_parameter("noise", t)
	var p: GPUParticles3D = Cigarette._smoke(56, 3.0, 0.30, 2.1, Vector2(1.3, 2.7), 13.0)
	p.local_coords = false
	p.emitting = true
	p.randomness = 0.6
	p.lifetime = 3.0
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.visibility_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 16, 40))
	(p.draw_pass_1 as QuadMesh).material = _puff
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.gravity = Vector3(0.45, 0.35, 0.2)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -22.0
	m.angular_velocity_max = 22.0
	m.scale_min = 0.6
	m.scale_max = 1.5
	(m.scale_curve as CurveTexture).curve.set_point_value(0, 0.24)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.07
	return p
