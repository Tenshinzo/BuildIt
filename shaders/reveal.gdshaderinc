// Baufortschritt je Bauteil: Alles, was näher an "origin" liegt als die Baufront, ist schon echt.
instance uniform float progress = 1.0;
instance uniform vec3 reveal_origin = vec3(0.0);
instance uniform vec2 reveal_span = vec2(0.0, 1.0);

float cell_noise(vec3 p) {
	vec3 c = fract(floor(p) * 0.1031);
	c += dot(c, c.zyx + 31.32);
	return fract((c.x + c.y) * c.z);
}

// > 0: gebaut
float built(vec3 local) {
	float d = (distance(local, reveal_origin) - reveal_span.x) / max(reveal_span.y - reveal_span.x, 0.001);
	float n = (cell_noise(local * 28.0 + 40.0) - 0.5) * 0.10;
	return progress * 1.12 - 0.06 - d + n;
}
