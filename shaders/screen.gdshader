shader_type spatial;
render_mode unshaded, cull_disabled;
// Bildschirm mit der Blaupause des Hauses, eine Linie tastet sie langsam ab.
uniform float energy = 1.5;

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 q = b - a;
	float d = length(p - a - q * clamp(dot(p - a, q) / dot(q, q), 0.0, 1.0));
	return 1.0 - smoothstep(0.006, 0.006 + fwidth(p.x) * 1.8, d);
}

float grid(vec2 p, float n) {
	vec2 f = abs(fract(p * n - 0.5) - 0.5) / fwidth(p * n);
	return 1.0 - clamp(min(f.x, f.y), 0.0, 1.0);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.6, 0.5 - UV.y);
	vec3 c = vec3(0.012, 0.075, 0.17) + vec3(0.05, 0.12, 0.18) * grid(p, 12.0) * 0.5;
	float l = 0.0;
	vec2 w = vec2(0.30, -0.02);
	l = max(l, seg(p, vec2(-w.x, -0.30), vec2(w.x, -0.30)));
	l = max(l, seg(p, vec2(-w.x, -0.30), vec2(-w.x, w.y)));
	l = max(l, seg(p, vec2(w.x, -0.30), vec2(w.x, w.y)));
	l = max(l, seg(p, vec2(-w.x - 0.07, w.y - 0.05), vec2(0.0, 0.27)));
	l = max(l, seg(p, vec2(w.x + 0.07, w.y - 0.05), vec2(0.0, 0.27)));
	l = max(l, seg(p, vec2(-w.x, w.y), vec2(w.x, w.y)));
	l = max(l, seg(p, vec2(-0.07, -0.30), vec2(-0.07, -0.08)));
	l = max(l, seg(p, vec2(0.07, -0.30), vec2(0.07, -0.08)));
	l = max(l, seg(p, vec2(-0.07, -0.08), vec2(0.07, -0.08)));
	l = max(l, seg(p, vec2(-0.44, -0.30), vec2(-0.44, 0.27)) * 0.7);
	l = max(l, seg(p, vec2(-0.47, -0.30), vec2(-0.41, -0.30)));
	l = max(l, seg(p, vec2(-0.47, 0.27), vec2(-0.41, 0.27)));
	float scan = fract(TIME * 0.12) * 1.3 - 0.65;
	c += vec3(0.65, 0.90, 1.0) * l * (0.75 + 0.6 * exp(-abs(p.x - scan) * 14.0));
	c += vec3(0.05, 0.22, 0.30) * exp(-abs(p.x - scan) * 40.0);
	if (p.x > 0.46 && p.x < 0.72) {      // Textzeilen am Rand
		float row = floor((p.y + 0.3) * 18.0);
		float len = fract(sin(row * 12.9) * 43758.5) * 0.18 + 0.06;
		c += vec3(0.55, 0.82, 1.0) * step(0.6, fract((p.y + 0.3) * 18.0)) * step(p.x, 0.48 + len) * step(-0.3, p.y) * step(p.y, 0.27) * 0.5;
	}
	ALBEDO = c * energy;
}
