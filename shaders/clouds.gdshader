shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Rechnet ein Stück der Wolkenkarte: R Sonnenlicht in der Wolke, G Himmelslicht, B wie viel Himmel durchscheint.
#include "res://shaders/clouds.gdshaderinc"
global uniform vec3 sun_dir;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform float side = 1024.0;        // Kantenlänge der Karte
uniform float drift = 0.0;          // Kilometer nach Osten, je Tag eine ganze Kachel
uniform float amount = 0.47;
uniform int steps = 40;
const float TILE = 12.0;

float height(vec3 p) { return (p.y + dot(p.xz, p.xz) / (2.0 * EARTH) - BASE) / THICK; }

float cloud(vec3 p, bool fine) {
	float h = height(p);
	if (h <= 0.0 || h >= 1.0) return 0.0;
	p.x -= drift;
	float w = texture(noise, vec3(p.xz / TILE, 0.37)).b;
	float cover = smoothstep(0.92 - amount, 1.32 - amount, w);
	if (cover <= 0.0) return 0.0;
	float top = mix(0.30, 1.0, cover);
	float form = smoothstep(0.0, 0.10, h) * (1.0 - smoothstep(top * 0.35, top, h));
	float d = texture(noise, p.xzy / 4.0).r * form - (1.0 - cover * 0.72);
	if (d <= 0.0) return 0.0;
	if (fine) d -= (1.0 - texture(noise, p.xzy / 0.8).g) * 0.22 * (1.0 - smoothstep(0.0, 0.45, d));
	return clamp(d * 3.2, 0.0, 1.0);
}

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void fragment() {
	vec2 at = FRAGCOORD.xy;
	vec3 d = dome_dir(at / side);
	COLOR = vec4(0.0, 0.0, 1.0, 1.0);
	if (d.y > -0.01) {
		float flat_d = length(d.xz);
		float near = reach(d, BASE), far = reach(d, BASE + THICK);
		// fast senkrecht nach oben ist die Entfernung in der Ebene null, dort zählt die Höhe
		float a = flat_d > 0.05 ? near / flat_d : BASE / d.y;
		float b = flat_d > 0.05 ? far / flat_d : (BASE + THICK) / d.y;
		b = min(b, a + 5.0);
		float stride = (b - a) / float(steps);
		float t = a + stride * hash(at);
		float through = 1.0, lit = 0.0, sky = 0.0;
		for (int i = 0; i < steps && through > 0.02; i++) {
			vec3 p = d * t;
			float n = cloud(p, true);
			if (n > 0.0) {
				float shade = 0.0, l = 0.05;
				for (int k = 0; k < 5; k++) {
					shade += cloud(p + sun_dir * l, false) * l;
					l *= 1.75;
				}
				float keep = exp(-n * stride * 16.0);
				// zweiter, flacher Anteil für das vielfach gestreute Licht, dünne Ränder bleiben etwas dunkler
				float light = (exp(-shade * 9.0) * 0.72 + exp(-shade * 2.0) * 0.28) * (1.0 - 0.45 * exp(-n * 5.0));
				lit += through * (1.0 - keep) * light;
				sky += through * (1.0 - keep) * mix(0.45, 1.0, clamp(height(p) * 1.4, 0.0, 1.0));
				through *= keep;
			}
			t += stride;
		}
		COLOR = vec4(lit, sky, through, 1.0);
	}
}
