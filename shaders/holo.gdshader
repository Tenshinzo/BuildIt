shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, shadows_disabled, depth_draw_never, fog_disabled;
// Blaupause: leuchtende Kanten, feines Raster und Scanlinien in der Farbe der Tätigkeit.
#include "res://shaders/reveal.gdshaderinc"
instance uniform vec3 tone : source_color = vec3(0.16, 0.72, 1.0);
instance uniform float glow = 1.0;
instance uniform vec3 half_size = vec3(0.0);   // Kasten für die Kantenlinien, 0 = keine
global uniform float holo_gain;
varying vec3 lp;
varying vec3 ln;

float line(float x, float w) {
	float f = abs(fract(x - 0.5) - 0.5);
	float d = fwidth(x);
	return 1.0 - smoothstep(w, w + d * 1.5, f);
}

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	if (built(lp) > 0.0) discard;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float dist = length(VERTEX);
	vec3 an = abs(ln);
	vec2 q = an.x > an.y && an.x > an.z ? lp.zy : (an.y > an.z ? lp.xz : lp.xy);
	float grid = max(line(q.x * 5.0, 0.012), line(q.y * 5.0, 0.012)) * exp(-dist * 0.12);
	float edge = 0.0;
	if (half_size.x > 0.0) {
		vec3 e = half_size - abs(lp);                       // Abstand zu den Kastenflächen
		float second = e.x + e.y + e.z - max(e.x, max(e.y, e.z)) - min(e.x, min(e.y, e.z));
		float w = 0.010 + dist * 0.0012;
		edge = 1.0 - smoothstep(w * 0.4, w, second);
	}
	float scan = 0.5 + 0.5 * sin(wp.y * 42.0 - TIME * 2.2);
	scan = mix(scan, 0.5, smoothstep(6.0, 20.0, dist));
	float pulse = 0.9 + 0.1 * sin(TIME * 2.0);
	float a = 0.13 + 0.30 * rim + 0.12 * grid + 0.07 * scan + 0.80 * edge;
	if (!FRONT_FACING) a *= 0.35;
	ALBEDO = mix(tone, vec3(1.0), 0.15 * edge) * holo_gain * pulse * max(glow, 0.8);
	ALPHA = clamp(a * min(glow, 1.6), 0.0, 0.95);
}
