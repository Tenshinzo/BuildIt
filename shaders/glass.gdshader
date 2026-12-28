shader_type spatial;
render_mode cull_disabled;
// Bleiglas: leuchtet von innen gesehen in der Farbe des Himmels dahinter.
#include "res://shaders/sun.gdshaderinc"
#include "res://shaders/reveal.gdshaderinc"
global uniform vec3 sky_light : source_color;
varying vec3 lp;
varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (built(lp) < 0.0) discard;
	vec3 c = texture(glass_tex, glass_uv(wp.xy)).rgb;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float inside = smoothstep(-0.1, 0.1, V.z);
	float toward = pow(max(dot(-V, normalize(sun_dir)), 0.0), 24.0);
	ALBEDO = c * 0.25;
	ROUGHNESS = 0.18; SPECULAR = 0.6;
	EMISSION = c * sky_light * mix(0.12, 1.5 + toward * 6.0, inside);
}
