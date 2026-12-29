shader_type sky;
render_mode use_debanding;
// Himmelsverlauf mit Sonnenscheibe wie im ProceduralSkyMaterial, davor die Wolken aus zwei Karten.
// Das Licht der Szene kennt die Wolken nicht, sonst würde es mit ihnen schwanken.
#include "res://shaders/clouds.gdshaderinc"
global uniform vec3 sun_dir;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_light;             // Farbe mal Stärke
uniform float sun_size = 0.007;
uniform sampler2D now_map : filter_linear, repeat_disable;
uniform sampler2D old_map : filter_linear, repeat_disable;
global uniform vec4 cloud_move;     // Weg seit der neuen und der alten Karte, Überblendung, 1: es gibt Karten
uniform float moon = -1.0;            // wie weit Mond und Sterne da sind, unter 0 ist Tag
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 cloud_sun;
uniform vec3 cloud_sky;

vec3 clouds(sampler2D map, vec3 d, float r, float moved) {
	vec2 p = d.xz / max(length(d.xz), 1e-4) * r;
	p.x -= moved;
	return texture(map, dome_uv(normalize(vec3(p.x, MID - dot(p, p) / (2.0 * EARTH), p.y)))).rgb;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Je Würfel, durch den die Himmelskugel geht, höchstens ein Stern. Die meisten sind schwach.
vec3 stars(vec3 d) {
	const float N = 46.0;
	vec3 cell = floor(d * N);
	vec3 h = hash3(cell + 71.0);
	vec3 at = cell + 0.25 + 0.5 * hash3(cell + 13.0);
	if (h.x > 0.24 || abs(length(at) - N) > 0.5) return vec3(0.0);
	float off = length(cross(d, normalize(at)));
	float big = h.y * h.y * h.y * h.y * h.y;
	float size = mix(0.0009, 0.0016, big);
	return mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.90, 0.76), h.z * h.z) * exp(-off * off / (size * size)) * mix(0.022, 0.34, big);
}

// Vollmond mit dunklen Flecken und einem kleinen Hof, dort, wo das Nachtlicht herkommt
vec3 moonlit(vec3 col, vec3 d) {
	const float R = 0.030;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), sun_dir));
	vec2 q = vec2(dot(d, side), dot(d, cross(sun_dir, side))) / R;
	float r = length(q);
	if (dot(d, sun_dir) < 0.0) return col;
	col += vec3(0.20, 0.30, 0.52) * 0.10 * exp(-max(r - 1.0, 0.0) * 0.9);
	float spots = smoothstep(0.42, 0.62, texture(noise_tex, q * 0.10 + 0.37).r) * 0.42 + (texture(noise_tex, q * 0.34 + 0.11).r - 0.5) * 0.22;
	vec3 face = vec3(0.80, 0.88, 1.0) * 0.36 * (1.0 - spots) * mix(0.62, 1.0, sqrt(max(1.0 - r * r, 0.0)));
	return mix(col, face, 1.0 - smoothstep(0.95, 1.0, r));
}

void sky() {
	float angle = acos(clamp(EYEDIR.y, -1.0, 1.0));
	float c = 1.0 - angle / (PI * 0.5);
	vec3 col = mix(horizon, top, clamp(1.0 - pow(max(1.0 - c, 0.0), 1.0 / 0.22), 0.0, 1.0));
	float to_sun = acos(clamp(dot(sun_dir, EYEDIR), -1.0, 1.0));
	if (moon >= 0.0 && !AT_CUBEMAP_PASS) {
		vec3 far = col + stars(EYEDIR) * smoothstep(0.02, 0.30, EYEDIR.y);
		col = mix(col, moonlit(far, EYEDIR), moon);
	} else if (to_sun < sun_size) col = sun_light;
	else if (to_sun < 0.157) {
		float c2 = (to_sun - sun_size) / (0.157 - sun_size);
		col = mix(sun_light, col, clamp(1.0 - pow(1.0 - c2, 1.0 / 0.15), 0.0, 1.0));
	}
	if (EYEDIR.y < 0.0) {
		c = (angle - PI * 0.5) / (PI * 0.5);
		col = mix(horizon, ground, clamp(1.0 - pow(1.0 - c, 1.0 / 0.02), 0.0, 1.0));
	} else if (!AT_CUBEMAP_PASS && cloud_move.w > 0.5) {
		float r = reach(EYEDIR, MID);
		vec3 m = mix(clouds(old_map, EYEDIR, r, cloud_move.y), clouds(now_map, EYEDIR, r, cloud_move.x), cloud_move.z);
		// zur Sonne hin leuchten die Ränder
		float ahead = dot(sun_dir, EYEDIR);
		float glow = 0.85 + 0.9 * pow(max(ahead, 0.0), 8.0) * m.b;
		vec3 white = cloud_sun * m.r * glow + cloud_sky * m.g;
		float haze = 1.0 - exp(-r / 11.0);
		white = mix(white, horizon * (1.0 - m.b), haze * 0.75);
		float seen = smoothstep(0.015, 0.10, EYEDIR.y);
		col = mix(col, col * m.b + white, seen);
	}
	COLOR = col;
}
