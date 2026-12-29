shader_type spatial;
// Schweißnaht: Sie wächst mit "front" entlang der y-Achse, ist an der Spitze glühend und kühlt mit "live" ab.
instance uniform float front = 0.0;    // so viele Meter sind geschweißt
instance uniform float live = 0.0;     // 1 frisch, 0 kalt
varying float y;

void vertex() {
	y = VERTEX.y;
}

void fragment() {
	if (y > front) discard;
	float near = exp(-(front - y) * 7.0);
	float hot = live * mix(0.28, 1.0, near);
	ALBEDO = mix(vec3(0.34, 0.36, 0.40), vec3(0.30, 0.24, 0.22), hot);
	METALLIC = 0.85;
	ROUGHNESS = 0.38;
	EMISSION = mix(vec3(1.0, 0.10, 0.01), vec3(1.0, 0.62, 0.24), hot * hot) * hot * hot * 7.0;
}
