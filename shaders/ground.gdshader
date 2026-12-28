shader_type spatial;
// Wiese mit festgetretener Erde rund ums Haus und auf dem Weg zum Lager.
#include "res://shaders/terrain.gdshaderinc"
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 0.035).r, f = texture(noise_tex, p * 0.31).r, g = texture(noise_tex, p * 1.7).r;
	float dirt = dirt_at(p, n, f);
	vec3 base = texture(tex_albedo, p * 0.45).rgb;
	vec3 soil = base * mix(vec3(0.42, 0.33, 0.24), vec3(0.62, 0.50, 0.38), f);
	ALBEDO = mix(meadow(n, f, g), soil, dirt);
	ROUGHNESS = mix(1.0, 0.86, dirt); SPECULAR = 0.25;
	NORMAL_MAP = texture(tex_normal, p * 0.45).xyz; NORMAL_MAP_DEPTH = 1.0;
}
