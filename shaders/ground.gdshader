shader_type spatial;
// Wiese mit festgetretener Erde, betonierte Baufläche mit Löchern für Stahlstützen und Kies unter den Gleisen.
#include "res://shaders/terrain.gdshaderinc"
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 holes[8];
uniform int hole_count = 0;
const float DEEP = 0.34;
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
	vec3 bump = texture(tex_normal, p * 0.45).xyz;
	float deep = 1.0;

	float stones = smoothstep(0.45, -0.35, gravel_far(p) + (f - 0.5) * 1.6 + (g - 0.5) * 0.8);
	if (stones > 0.0) {
		vec2 a = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p, b = mat2(vec2(0.34, -0.94), vec2(0.94, 0.34)) * p;   // gedreht, damit sich kein Muster zeigt
		float s = texture(noise_tex, a * 0.83).r, t = texture(noise_tex, b * 1.31).r;
		float grain = smoothstep(0.30, 0.70, s * 0.5 + t * 0.5);
		vec3 grit = mix(vec3(0.105, 0.098, 0.088), vec3(0.36, 0.345, 0.32), grain) * mix(0.72, 1.12, f);
		grit = mix(grit, soil * 0.8, smoothstep(0.52, 0.72, n) * 0.55);      // erdige Stellen
		ALBEDO = mix(ALBEDO, grit, stones);
		bump = mix(bump, texture(tex_normal, p * 0.93).xyz, stones);
		deep = mix(1.0, 1.8, stones);
		ROUGHNESS = mix(ROUGHNESS, 0.95, stones);
	}
	float edge = pad_far(p);
	float blur = max(fwidth(p.x) + fwidth(p.y), 0.002);
	float slab = smoothstep(blur, 0.0, edge);
	if (slab > 0.0) {
		vec3 c = mix(vec3(0.33, 0.335, 0.335), base * 0.62, 0.35) * mix(0.86, 1.10, f) * mix(0.93, 1.06, g);
		c *= mix(1.0, 0.80, smoothstep(0.55, 0.75, n * 0.6 + f * 0.4));      // noch feuchte Flecken
		vec2 j = abs(fract(p / 3.0 + 0.5) - 0.5) * 3.0;                       // Dehnfugen alle drei Meter
		float line = 1.0 - smoothstep(0.012, 0.018 + blur, min(j.x, j.y));
		c *= 1.0 - 0.55 * line * smoothstep(0.35, 0.02, blur);
		c *= mix(1.0, 0.62, smoothstep(-0.05, -0.02, edge));                 // Schalkante
		ALBEDO = mix(ALBEDO, c, slab);
		ROUGHNESS = mix(ROUGHNESS, 0.82, slab);
		deep = mix(deep, 0.35, slab);
	}
	// Löcher: Der Blick geht wirklich hinein, Wände und Boden werden ausgerechnet.
	for (int i = 0; i < hole_count; i++) {
		vec2 q = max(holes[i].xy - p, p - holes[i].zw);
		float d = max(q.x, q.y);
		if (d < 0.0) {
			vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
			vec2 wall = mix(holes[i].xy, holes[i].zw, step(0.0, ray.xz));
			vec2 t = (wall - p) / (ray.xz + sign(ray.xz + 1e-6) * 1e-5);
			float down = min(min(t.x, t.y) * -ray.y, DEEP);
			ALBEDO = vec3(0.17, 0.165, 0.155) * mix(0.75, 0.05, smoothstep(0.0, DEEP * 0.8, down));
			ROUGHNESS = 1.0; SPECULAR = 0.0; deep = 0.0;
		} else if (d < 0.02) {
			ALBEDO *= 0.7;
		}
	}
	NORMAL_MAP = bump; NORMAL_MAP_DEPTH = deep;
}
