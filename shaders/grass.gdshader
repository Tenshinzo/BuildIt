shader_type spatial;
render_mode cull_disabled;
// Halme je Büschel. Wo sie wachsen, wie hoch und in welcher Farbe, liest das Gras aus demselben
// Rauschen wie der Boden. So können sich alle Felder dieselben vier Muster teilen.
// UV: x quer, y 0 unten bis 1 an der Spitze. UV2.x: 1 bei Blüten.
#include "res://shaders/terrain.gdshaderinc"
uniform float reach = 60.0;         // bis hier wächst diese Schicht
uniform float height = 1.0;
uniform vec3 walker = vec3(0.0, -99.0, 0.0);
uniform vec4 flat_spots[8];           // Ort und Radius, dort liegt etwas auf dem Gras
uniform int flat_count = 0;
varying vec3 tint;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float n = textureLod(noise_tex, o.xz * 0.035, 0.0).r, f = textureLod(noise_tex, o.xz * 0.31, 0.0).r, g = textureLod(noise_tex, o.xz * 1.7, 0.0).r;
	float rnd = fract(sin(dot(o.xz, vec2(12.99, 78.23))) * 4375.85);
	float away = distance(o, CAMERA_POSITION_WORLD);
	float grow = smoothstep(0.62, 0.18, dirt_at(o.xz, n, f) + (rnd - 0.5) * 0.3);
	grow *= 1.0 - smoothstep(reach * (0.55 + rnd * 0.25), reach * (0.75 + rnd * 0.25), away);
	float tall = height * mix(0.55, 1.25, smoothstep(0.3, 0.72, n * 0.45 + f * 0.55)) * mix(0.75, 1.2, rnd);
	float up = UV.y;
	// Weit weg breiter, damit dünne Halme nicht flimmern
	VERTEX.xz *= 1.0 + smoothstep(8.0, 45.0, away) * 1.6;
	VERTEX *= vec3(1.0, tall, 1.0) * grow;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = textureLod(noise_tex, o.xz * 0.02 + vec2(TIME * 0.022, TIME * 0.009), 0.0).r;
	float bend = (0.03 + 0.20 * gust * gust + sin(TIME * 2.6 + o.x * 1.7 + o.z * 2.3) * 0.018) * up * up * tall;
	w.xz += vec2(0.92, 0.38) * bend;
	vec2 d = w.xz - walker.xz;
	float step_on = smoothstep(0.55, 0.1, length(d)) * smoothstep(0.7, 0.0, abs(walker.y - o.y));
	w.xz += normalize(d + 1e-4) * step_on * 0.13 * up;
	w.y -= step_on * 0.6 * max(w.y - o.y, 0.0);
	for (int i = 0; i < flat_count; i++)
		w.y = mix(w.y, o.y + 0.006 * up, smoothstep(0.0, 0.12, flat_spots[i].w - distance(o.xz, flat_spots[i].xz)) * step(abs(flat_spots[i].y - o.y), 0.3));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
	vec3 green = meadow(n, f, g) * mix(0.85, 1.25, rnd);
	green = mix(green, vec3(0.20, 0.17, 0.075), step(0.90, fract(rnd * 7.3)) * 0.7);   // einzelne trockene Halme
	tint = green * mix(0.45, 1.75, up);
	tint = mix(tint, mix(vec3(0.72, 0.70, 0.62), vec3(0.72, 0.48, 0.06), step(0.6, fract(rnd * 13.7))), UV2.x);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.75; SPECULAR = 0.2;
	BACKLIGHT = tint * 0.7;
	AO = mix(0.45, 1.0, UV.y); AO_LIGHT_AFFECT = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
