shader_type canvas_item;
// Buchstaben aus gebürstetem Stahl: feine waagrechte Striche, oben hell, in der Mitte die Kante des Spiegelbilds.
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap;
uniform float tall = 40.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float h = clamp(at.y / tall, 0.0, 1.0);
	float grain = texture(iron, at * vec2(0.0012, 0.022)).g;
	float sky = mix(0.98, 0.66, smoothstep(0.18, 0.60, h));
	float ground = mix(0.44, 0.84, smoothstep(0.62, 1.0, h));
	float l = mix(sky, ground, smoothstep(0.60, 0.64, h));
	l *= 0.90 + 0.45 * (grain - 0.35);
	COLOR = vec4(vec3(0.93, 0.97, 1.03) * l * COLOR.rgb, COLOR.a);
}
