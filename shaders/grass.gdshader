shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.6 + o.x * 0.5 + o.z * 0.7) * 0.05 + sin(TIME * 3.7 + o.x * 2.0) * 0.015;
	VERTEX.x += sway * VERTEX.y * VERTEX.y * 6.0;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.35, 1.25, clamp(1.0 - UV.y, 0.0, 1.0));
	ROUGHNESS = 0.8; SPECULAR = 0.2;
	BACKLIGHT = COLOR.rgb * 0.8;
}
