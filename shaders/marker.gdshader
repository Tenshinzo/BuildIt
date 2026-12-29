shader_type spatial;
// Leuchtkreis am Boden und Lichtsäule darüber, zeigt im Tutorial, wo es weitergeht. UV.y = 0 ist oben.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.10);
uniform float strength = 1.0;
uniform bool ring = false;

void fragment() {
	float a;
	if (ring) {
		float r = length(UV - 0.5) * 2.0;
		float wave = fract(TIME * 0.6);
		a = smoothstep(0.80, 0.86, r) * smoothstep(1.0, 0.95, r)
			+ 0.45 * smoothstep(0.10, 0.0, abs(r - wave * 0.85)) * (1.0 - wave)
			+ 0.14 * smoothstep(0.95, 0.4, r);
	} else {
		a = pow(UV.y, 2.2) * (0.55 + 0.10 * sin(TIME * 3.0));
	}
	ALBEDO = tint * 1.7;
	ALPHA = clamp(a, 0.0, 1.0) * strength;
}
