shader_type spatial;
// Flamme des Jetpacks: innen weiß und blau, nach unten orange auslaufend
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
varying float down;
void vertex() {
	down = clamp(-VERTEX.y / 0.34, 0.0, 1.0);
	float t = TIME * 34.0;
	VERTEX.xz *= 1.0 + 0.16 * sin(t + VERTEX.y * 46.0) * down;
}
void fragment() {
	float core = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	vec3 hot = mix(vec3(0.45, 0.75, 1.0), vec3(1.0, 0.42, 0.08), smoothstep(0.05, 0.6, down));
	ALBEDO = (hot + vec3(core * 0.5)) * (2.4 - 1.4 * down);
	ALPHA = core * (1.0 - smoothstep(0.55, 1.0, down)) * 0.85;
}
