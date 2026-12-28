shader_type canvas_item;
render_mode unshaded;
// Dezenter Kameralook: Schärfe, Vignette, Korn.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float grain = 0.014;
uniform float vignette = 0.24;
uniform float sharp = 0.35;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void fragment() {
	vec2 uv = SCREEN_UV, px = SCREEN_PIXEL_SIZE, d = uv - 0.5;
	vec3 c = texture(screen, uv).rgb;
	vec3 a = texture(screen, uv + vec2(px.x, 0)).rgb, b = texture(screen, uv - vec2(px.x, 0)).rgb;
	vec3 e = texture(screen, uv + vec2(0, px.y)).rgb, f = texture(screen, uv - vec2(0, px.y)).rgb;
	vec3 mn = min(c, min(min(a, b), min(e, f))), mx = max(c, max(max(a, b), max(e, f)));
	vec3 w = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.01)), 0.0, 1.0)) * (-sharp * 0.2);
	c = (c + (a + b + e + f) * w) / (1.0 + 4.0 * w);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c += vec3(-0.010, 0.0, 0.018) * (1.0 - smoothstep(0.0, 0.35, l)) + vec3(0.014, 0.004, -0.012) * smoothstep(0.45, 1.0, l);
	c *= 1.0 - vignette * smoothstep(0.12, 0.62, dot(d, d) * 1.35);
	c += (hash(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * grain * (1.0 - l * 0.6);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
