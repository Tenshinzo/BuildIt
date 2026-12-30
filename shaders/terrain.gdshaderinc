// Gemeinsam für Boden und Gras: wo Erde festgetreten ist und welche Farbe die Wiese hat.
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 spot = vec4(0.0, 0.0, 3.0, 3.6);    // Bauplatz: Mitte xy, halbe Größe zw
uniform vec4 path = vec4(0.0, 3.6, 0.0, 22.0);   // von xy nach zw in der Ebene

uniform vec4 pads[4];             // betonierte Flächen: kleinste Ecke xy, größte zw
uniform int pad_count = 0;
uniform vec4 gravels[4];          // Kies, genauso
uniform int gravel_count = 0;

// Abstand zur nächsten Fläche, innen negativ
float pad_far(vec2 p) {
	float d = 99.0;
	for (int i = 0; i < pad_count; i++) {
		vec2 q = max(pads[i].xy - p, p - pads[i].zw);
		d = min(d, max(q.x, q.y));
	}
	return d;
}

float gravel_far(vec2 p) {
	float d = 99.0;
	for (int i = 0; i < gravel_count; i++) {
		vec2 q = max(gravels[i].xy - p, p - gravels[i].zw);
		d = min(d, max(q.x, q.y));
	}
	return d;
}

float dirt_at(vec2 p, float n, float f) {
	vec2 q = max(abs(p - spot.xy) - spot.zw, 0.0);
	float house = smoothstep(4.0, 0.6, length(q) + (n - 0.5) * 3.5 + (f - 0.5) * 1.5);
	if (pad_count > 0)       // um den Beton nur ein schmaler Rand Erde, am Kies franst die Wiese aus
		house = max(smoothstep(0.75, 0.05, pad_far(p) + (f - 0.5) * 0.9), smoothstep(1.0, 0.0, gravel_far(p) + (f - 0.5) * 2.6 + (n - 0.5) * 2.0));
	vec2 a = path.xy, b = path.zw;
	float t = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	float way = smoothstep(1.7, 0.5, distance(p, mix(a, b, t)) + (f - 0.5) * 1.4);
	float yard = smoothstep(6.5, 3.5, distance(p, b) + (n - 0.5) * 4.0);
	return clamp(max(house, max(way, yard)), 0.0, 1.0);
}

vec3 meadow(float n, float f, float g) {
	return mix(vec3(0.050, 0.085, 0.022), vec3(0.115, 0.135, 0.040), smoothstep(0.3, 0.7, n * 0.6 + f * 0.4)) * mix(0.6, 1.3, g);
}
