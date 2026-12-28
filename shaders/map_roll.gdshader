shader_type spatial;
render_mode cull_disabled;
// Papierbahn, die sich vom nahen Rand aus abrollt. Was noch nicht liegt, ist als Spirale aufgewickelt.
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_map = false;
uniform float open = 0.0;
uniform float len = 1.0;
const float CORE = 0.012;
const float THICK = 0.0024;      // dicker als Papier, sonst flimmern die Lagen

void vertex() {
	float s = len * 0.5 - VERTEX.z;
	float f = open * len;
	float y = 0.0, z = s;
	vec2 n = vec2(1.0, 0.0);      // y, vorwärts
	if (s > f) {
		float r0 = sqrt(CORE * CORE + (len - f) * THICK / PI);
		float r = sqrt(CORE * CORE + max(len - s, 0.0) * THICK / PI);
		float a = TAU / THICK * (r0 - r);
		y = r0 - cos(a) * r;
		z = f + sin(a) * r;
		n = vec2(cos(a), -sin(a));
	} else {
		y = 0.003 * sin(s * 9.0 + VERTEX.x * 4.0) * smoothstep(0.0, 0.15, f - s) + 0.014 * exp(-s * 22.0) * open;      // der Rand bleibt leicht gewölbt
	}
	VERTEX = vec3(VERTEX.x, y, -z);
	NORMAL = vec3(0.0, n.x, -n.y);
}

void fragment() {
	vec3 paper = vec3(0.80, 0.84, 0.88);
	vec3 print = has_map ? texture(map, UV).rgb : vec3(0.05, 0.17, 0.42);
	vec2 edge = min(UV, 1.0 - UV) * vec2(1.5, 1.0);
	print = mix(paper, print, step(0.014, min(edge.x, edge.y)));
	ALBEDO = FRONT_FACING ? print * 0.6 : paper * 0.9;
	EMISSION = FRONT_FACING ? print * 0.08 : vec3(0.0);      // nachts noch lesbar
	ROUGHNESS = 0.85; SPECULAR = 0.2;
}
