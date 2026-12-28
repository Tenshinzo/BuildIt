shader_type spatial;
// Wiese mit festgetretener Erde rund ums Haus und auf dem Weg zum Lager.
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 path = vec4(0.0, 3.0, 0.0, 22.0);   // von xy nach zw in der Ebene
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 0.035).r, f = texture(noise_tex, p * 0.31).r, g = texture(noise_tex, p * 1.7).r;
	vec2 q = max(abs(p) - vec2(3.0, 3.6), 0.0);
	float house = smoothstep(4.0, 0.6, length(q) + (n - 0.5) * 3.5 + (f - 0.5) * 1.5);
	vec2 a = path.xy, b = path.zw;
	float t = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	float way = smoothstep(1.7, 0.5, distance(p, mix(a, b, t)) + (f - 0.5) * 1.4);
	float yard = smoothstep(6.5, 3.5, distance(p, b) + (n - 0.5) * 4.0);
	float dirt = clamp(max(house, max(way, yard)), 0.0, 1.0);
	vec3 base = texture(tex_albedo, p * 0.45).rgb;
	vec3 grass = mix(vec3(0.050, 0.085, 0.022), vec3(0.115, 0.135, 0.040), smoothstep(0.3, 0.7, n * 0.6 + f * 0.4)) * mix(0.6, 1.3, g);
	vec3 soil = base * mix(vec3(0.42, 0.33, 0.24), vec3(0.62, 0.50, 0.38), f);
	ALBEDO = mix(grass, soil, dirt);
	ROUGHNESS = mix(1.0, 0.86, dirt); SPECULAR = 0.25;
	NORMAL_MAP = texture(tex_normal, p * 0.45).xyz; NORMAL_MAP_DEPTH = 1.0;
}
