// Dampfwolke: ein Bild zum Betrachter gedreht, der Rand kommt aus Rauschen. Jede Wolke liest eine andere Stelle.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying float age;
varying vec2 seed;

void vertex() {
	mat4 turned = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	turned = turned * mat4(vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	age = INSTANCE_CUSTOM.y;
	seed = fract(vec2(float(INSTANCE_ID) * 0.618, float(INSTANCE_ID) * 0.381));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = texture(noise, UV * 0.55 + seed).r;
	float b = texture(noise, UV * 1.3 + seed.yx + age * 0.12).r;
	float shape = 1.0 - length(q) + (a - 0.5) * 0.85 + (b - 0.5) * 0.28;
	float body = smoothstep(0.10 + age * 0.20, 0.70 + age * 0.20, shape) * smoothstep(1.0, 0.72, length(q));
	ALBEDO = mix(vec3(0.52, 0.55, 0.60), vec3(0.93, 0.94, 0.96), clamp(0.35 + shape * 0.5 + (b - 0.5) - q.y * -0.2, 0.0, 1.0));
	NORMAL = normalize(vec3(q.x + (a - 0.5), -q.y + (b - 0.5), 0.75));
	ROUGHNESS = 1.0;
	ALPHA = body * 0.72 * smoothstep(0.0, 0.06, age) * (1.0 - age) ;
}
