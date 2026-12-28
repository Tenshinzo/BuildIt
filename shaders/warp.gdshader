shader_type spatial;
// Lichtsäule beim Rückruf. k läuft von 0 auf 1: erst wächst sie vom Boden, dann zieht sie sich zu einem Strahl zusammen.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float k = 0.0;
varying float up;
void vertex() {
	up = UV.y;
	float thin = mix(1.0, 0.05, smoothstep(0.55, 1.0, k));
	VERTEX.xz *= thin * (1.0 + 0.10 * sin(up * 9.0 - TIME * 16.0) * (1.0 - k));
	VERTEX.y *= mix(1.0, 1.5, smoothstep(0.6, 1.0, k));
}
void fragment() {
	float h = 1.0 - up;      // 0 am Boden
	float cell = floor(UV.x * 26.0);
	float rnd = fract(sin(cell * 12.9898) * 43758.5);
	float across = abs(fract(UV.x * 26.0) - 0.5) * 2.0;
	float line = (1.0 - smoothstep(0.15, 0.6, across)) * pow(fract(h * 1.3 - TIME * (1.6 + rnd) + rnd), 3.0);
	float reach = smoothstep(0.0, 0.45, k) * 1.15;
	float body = 1.0 - smoothstep(reach - 0.20, reach, h);
	float rim = smoothstep(0.10, 0.0, abs(h - reach + 0.08));
	ALBEDO = mix(vec3(0.10, 0.50, 1.0), vec3(0.75, 0.95, 1.0), clamp(line + smoothstep(0.6, 1.0, k), 0.0, 1.0)) * 1.8;
	ALPHA = clamp(body * (0.10 + line * 0.9) + rim * 0.5 + smoothstep(0.6, 1.0, k) * 0.5, 0.0, 1.0) * smoothstep(0.0, 0.1, k);
}
