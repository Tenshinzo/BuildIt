// Gemeinsames der Wolkenkarte (clouds.gdshader) und des Himmels (sky.gdshader).
// Die Karte zeigt die ganze Himmelskuppel: Mitte ist oben, der Rand der Horizont.
const float EARTH = 200.0;          // Kilometer, kleiner als echt, damit ferne Wolken zum Horizont hinuntersinken
const float BASE = 1.05;            // Unterseite
const float THICK = 0.75;
const float MID = BASE + 0.25;
const float RIM = 0.97;

vec2 dome_uv(vec3 d) {
	float up = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5);
	return 0.5 + normalize(d.xz + vec2(1e-6, 0.0)) * (1.0 - up) * 0.5 * RIM;
}

vec3 dome_dir(vec2 uv) {
	vec2 q = (uv - 0.5) * 2.0 / RIM;
	float r = length(q);
	float el = (1.0 - r) * PI * 0.5;
	return vec3(q / max(r, 1e-5) * cos(el), sin(el)).xzy;
}

// Entfernung in der Ebene, in der ein Blick die Höhe h erreicht
float reach(vec3 d, float h) {
	float t = max(d.y, 0.0) / max(length(d.xz), 1e-4);
	return 2.0 * h / (t + sqrt(t * t + 2.0 * h / EARTH));
}
