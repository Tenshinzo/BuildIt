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
uniform vec3 cloud_sun;
uniform vec3 cloud_sky;

vec3 clouds(sampler2D map, vec3 d, float r, float moved) {
	vec2 p = d.xz / max(length(d.xz), 1e-4) * r;
	p.x -= moved;
	return texture(map, dome_uv(normalize(vec3(p.x, MID - dot(p, p) / (2.0 * EARTH), p.y)))).rgb;
}

void sky() {
	float angle = acos(clamp(EYEDIR.y, -1.0, 1.0));
	float c = 1.0 - angle / (PI * 0.5);
	vec3 col = mix(horizon, top, clamp(1.0 - pow(max(1.0 - c, 0.0), 1.0 / 0.22), 0.0, 1.0));
	float to_sun = acos(clamp(dot(sun_dir, EYEDIR), -1.0, 1.0));
	if (to_sun < sun_size) col = sun_light;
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
