shader_type fog;
// Staub im Raum, macht die Lichtstrahlen sichtbar.
#include "res://shaders/sun.gdshaderinc"
global uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float density = 0.05;
void fog() {
	vec3 p = WORLD_POSITION;
	float n = texture(noise_tex, p.xz * 0.05 + p.y * 0.031 + TIME * 0.004).r * texture(noise_tex, p.zy * 0.08 + p.x * 0.013).r * 3.2;
	DENSITY = density * mix(0.6, 1.3, clamp(n, 0.0, 1.0));
	ALBEDO = sun_tint(p);
}
