shader_type spatial;
render_mode cull_disabled;
// Baum des Waldrands: eine Fläche, die sich um die Hochachse zur Kamera dreht und von acht gebackenen Ansichten die beiden
// nächsten zeigt (tools/bake_trees.py). INSTANCE_CUSTOM: Art, Drehung, Helligkeit, Gelbstich
uniform sampler2DArray tex : source_color, filter_linear_mipmap, repeat_disable;       // Farbe und Umriss
uniform sampler2DArray shape : filter_linear_mipmap, repeat_disable;                   // Normale aus Sicht der Kamera, Verschattung
varying flat vec3 side;
varying flat vec3 front;
varying flat vec4 kind;
varying flat vec2 cells;
varying flat float between;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	to.y = 0.0;
	front = normalize(to + vec3(1e-4, 0.0, 0.0));
	side = vec3(front.z, 0.0, -front.x);
	VERTEX = side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	kind = INSTANCE_CUSTOM;
	float turn = fract((atan(front.x, front.z) - kind.y) / TAU) * 8.0;
	cells = vec2(floor(turn), mod(floor(turn) + 1.0, 8.0));
	between = smoothstep(0.30, 0.70, fract(turn));
}

void fragment() {
	vec2 at = clamp(UV, vec2(0.004, 0.002), vec2(0.996, 0.998));
	vec2 dx = dFdx(UV) * vec2(0.25, 0.5), dy = dFdy(UV) * vec2(0.25, 0.5);
	vec3 a = vec3((at + vec2(mod(cells.x, 4.0), floor(cells.x * 0.25))) * vec2(0.25, 0.5), kind.x);
	vec3 b = vec3((at + vec2(mod(cells.y, 4.0), floor(cells.y * 0.25))) * vec2(0.25, 0.5), kind.x);
	vec4 c = mix(textureGrad(tex, a, dx, dy), textureGrad(tex, b, dx, dy), between);
	// in den kleinen Stufen wird der Umriss dünner, das gleicht die Schwelle aus
	float step_ = max(0.0, log2(max(length(dx), length(dy)) * 2048.0));
	if (c.a * (1.0 + step_ * 0.13) < 0.40) discard;
	vec3 s = mix(textureGrad(shape, a, dx, dy), textureGrad(shape, b, dx, dy), between).rgb;
	vec2 n = s.xy * 2.0 - 1.0;
	float deep = sqrt(max(1.0 - dot(n, n), 0.0));
	n += vec2((UV.x - 0.5) * 2.0, 0.30);      // der Baum im Ganzen ist rund, sonst flimmern die Nadeln
	NORMAL = normalize((VIEW_MATRIX * vec4(side * n.x + vec3(0.0, n.y, 0.0) + front * (deep * 0.8 + 0.15), 0.0)).xyz);
	ALBEDO = c.rgb * kind.z * mix(vec3(0.66, 1.0, 1.40), vec3(0.84, 1.0, 1.15), kind.w * kind.w) * mix(0.42, 1.12, smoothstep(0.15, 0.95, s.b)) * mix(1.08, 0.72, UV.y);      // innen und unten dunkler, sonst wirkt der Baum ausgeschnitten
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	AO = s.b;
	AO_LIGHT_AFFECT = 0.2;
	BACKLIGHT = c.rgb * kind.z * vec3(0.5, 0.75, 0.4);
}
