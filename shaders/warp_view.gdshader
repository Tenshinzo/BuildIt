shader_type canvas_item;
// Rückruf in der eigenen Sicht: Lichtstreifen laufen vom Rand zur Mitte und decken den Ortswechsel zu.
uniform float k = 0.0;      // 0 bis 1, bei 1 ist alles zu
uniform float side = 1.0;   // 1 beim Verschwinden, -1 beim Ankommen
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7, 1.0);
	float r = length(p), a = atan(p.y, p.x) / TAU + 0.5;
	float cell = floor(a * 90.0), rnd = fract(sin(cell * 78.233) * 43758.5);
	float across = abs(fract(a * 90.0) - 0.5) * 2.0;
	float line = (1.0 - smoothstep(0.2, 0.9, across)) * pow(fract(r * 1.4 + side * TIME * (2.0 + rnd) + rnd), 2.0) * step(0.35, rnd);
	float hole = mix(1.05, -0.15, k);
	float cover = smoothstep(hole - 0.10, hole + 0.35, r);
	COLOR = vec4(mix(vec3(0.05, 0.28, 0.62), vec3(0.70, 0.92, 1.0), clamp(line * 0.8 + k * k * 0.45, 0.0, 1.0)), clamp(cover * (0.55 + line * 0.45) + smoothstep(0.75, 1.0, k), 0.0, 1.0) * smoothstep(0.0, 0.1, k));
}
