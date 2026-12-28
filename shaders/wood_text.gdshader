shader_type canvas_item;
// Buchstaben, die aus einem Brett gesägt sind: Holzmaserung in der Schriftform.
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 offset = vec2(0.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 w = texture(wood, (at.yx + offset) * vec2(0.0030, 0.0018)).rgb;
	float l = dot(w, vec3(0.30, 0.55, 0.15));
	vec3 c = mix(vec3(0.60, 0.34, 0.14), vec3(1.0, 0.80, 0.52), clamp(l * 2.9 - 0.18, 0.0, 1.0));
	// Bretterfuge und einzelne Bretter in leicht anderem Ton
	COLOR = vec4(c * COLOR.rgb, COLOR.a);
}
