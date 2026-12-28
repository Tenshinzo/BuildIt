shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley;
// Lose Glasscheibe: in der Mitte fast klar, damit man beim Tragen hindurchsieht. Kanten und flacher Blick sind grünlich.

uniform float body = 0.10;
uniform float streaks = 0.16;
varying vec3 at;
varying float face;

void vertex() {
	at = VERTEX;
	face = abs(NORMAL.z);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.3, 0.8, face);
	float flat_view = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	float d = at.x + at.y * 0.55;
	float s = smoothstep(0.30, 0.31, d) * (1.0 - smoothstep(0.44, 0.45, d)) + smoothstep(0.49, 0.50, d) * (1.0 - smoothstep(0.53, 0.54, d));
	s += smoothstep(0.86, 0.87, d) * (1.0 - smoothstep(0.93, 0.94, d));
	ALBEDO = mix(vec3(0.70, 0.90, 0.88), vec3(0.30, 0.66, 0.58), edge);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	ALPHA = clamp(body + s * streaks * face + flat_view * 0.35 + edge * 0.65, 0.0, 0.9);
}
