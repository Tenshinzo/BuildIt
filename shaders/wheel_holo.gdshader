shader_type canvas_item;
// Geräte im Auswahlrad: als Hologramm mit Blaupausen-Linien. Das gewählte wird von unten nach oben echt.
uniform vec4 items[24];             // Mitte (UV), wie echt (0 bis 1), halbe Höhe (UV)
uniform int count = 0;
uniform vec3 line : source_color = vec3(0.62, 0.90, 1.0);
uniform vec3 fill : source_color = vec3(0.10, 0.48, 0.95);

const vec3 LUM = vec3(0.30, 0.59, 0.11);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float real = 0.0, h = 0.0, best = 9.0;
	for (int i = 0; i < count; i++) {
		float d = distance(UV, items[i].xy);
		if (d < best) {
			best = d;
			real = items[i].z;
			h = (items[i].y - UV.y) / max(items[i].w, 0.001);
		}
	}
	vec2 px = TEXTURE_PIXEL_SIZE * 1.3;
	vec4 l = texture(TEXTURE, UV - vec2(px.x, 0.0)), r = texture(TEXTURE, UV + vec2(px.x, 0.0));
	vec4 u = texture(TEXTURE, UV - vec2(0.0, px.y)), d = texture(TEXTURE, UV + vec2(0.0, px.y));
	float rim = abs(l.a - r.a) + abs(u.a - d.a);                                    // Umriss
	float crease = abs(dot(l.rgb - r.rgb, LUM)) + abs(dot(u.rgb - d.rgb, LUM));      // Kanten im Modell
	float ink = clamp(rim * 1.1 + smoothstep(0.06, 0.30, crease) * 0.85, 0.0, 1.0);
	float light = dot(c.rgb, LUM);
	float rows = 0.80 + 0.20 * sin(UV.y / TEXTURE_PIXEL_SIZE.y * 1.25 - TIME * 7.0);
	vec3 holo = mix(fill * (0.55 + light * 1.7), line, ink);
	float holo_a = max(c.a * (0.34 + light * 0.45) * rows, ink * max(c.a, rim * 0.8) * 0.95);
	float edge = mix(-1.25, 1.25, real);        // Höhe, bis zu der das Gerät schon echt ist
	float built = step(h, edge);
	float scan = exp(-abs(h - edge) * 16.0) * step(0.01, real) * step(real, 0.99) * c.a;
	COLOR = mix(vec4(holo, holo_a), c, built) * vec4(1.0, 1.0, 1.0, COLOR.a);
	COLOR.rgb += line * scan;
}
