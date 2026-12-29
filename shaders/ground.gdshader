shader_type spatial;
// Wiese mit festgetretener Erde, betonierte Baufläche mit Löchern für Stahlstützen und Kies unter den Gleisen.
#include "res://shaders/terrain.gdshaderinc"
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_orm : filter_linear_mipmap_anisotropic, repeat_enable;      // R Umgebungsschatten, G Rauheit, B Höhe
const float TILE = 1.6;      // Meter je Kachel
const float TALL = 0.030;    // Höhe der Steine
uniform vec4 holes[8];
uniform int hole_count = 0;
const float DEEP = 0.34;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 0.035).r, f = texture(noise_tex, p * 0.31).r, g = texture(noise_tex, p * 1.7).r;
	float dirt = dirt_at(p, n, f);
	vec3 base = texture(tex_albedo, p * 0.45).rgb;
	vec3 soil = base * mix(vec3(0.42, 0.33, 0.24), vec3(0.62, 0.50, 0.38), f);
	ALBEDO = mix(meadow(n, f, g), soil, dirt);
	ROUGHNESS = mix(1.0, 0.86, dirt); SPECULAR = 0.25;
	vec3 bump = texture(tex_normal, p * 0.45).xyz;
	float deep = 1.0;

	float stones = smoothstep(0.45, -0.35, gravel_far(p) + (f - 0.5) * 1.6 + (g - 0.5) * 0.8);
	vec3 relief = vec3(0.0);
	float shade = 1.0;
	if (stones > 0.0) {
		vec2 px = dFdx(p), py = dFdy(p);
		vec2 q = p;
		float near = smoothstep(11.0, 5.0, distance(wp, CAMERA_POSITION_WORLD));
		if (near > 0.0) {       // aus der Nähe verdecken sich die Steine gegenseitig
			vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
			vec2 slide = ray.xz / max(-ray.y, 0.22) * TALL * near;
			float last = 0.0, d = 0.0, h = 0.0;
			for (int i = 0; i < 9; i++) {
				h = 1.0 - textureGrad(gravel_orm, (p + slide * d) / TILE, px / TILE, py / TILE).b;
				if (d >= h) break;
				last = h - d;
				d += 0.125;
			}
			float over = max(d - h, 0.0);
			d -= 0.125 * over / max(over + last, 1e-4);
			q = p + slide * clamp(d, 0.0, 1.0);
		}
		vec3 look = textureGrad(gravel_albedo, q / TILE, px / TILE, py / TILE).rgb;
		vec3 up = textureGrad(gravel_normal, q / TILE, px / TILE, py / TILE).xyz * 2.0 - 1.0;
		vec3 orm = textureGrad(gravel_orm, q / TILE, px / TILE, py / TILE).rgb;
		// Zweite Lage gedreht und in Flecken darüber, so wiederholt sich nichts sichtbar.
		const mat2 TURN = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
		vec2 q2 = TURN * q / (TILE * 1.17) + 0.31;
		vec3 orm2 = textureGrad(gravel_orm, q2, TURN * px / (TILE * 1.17), TURN * py / (TILE * 1.17)).rgb;
		float other = smoothstep(-0.12, 0.12, (texture(noise_tex, p * 0.13).r - 0.5) * 2.4 + (orm2.b - orm.b) * 0.5);
		vec3 look2 = textureGrad(gravel_albedo, q2, TURN * px / (TILE * 1.17), TURN * py / (TILE * 1.17)).rgb;
		vec3 up2 = textureGrad(gravel_normal, q2, TURN * px / (TILE * 1.17), TURN * py / (TILE * 1.17)).xyz * 2.0 - 1.0;
		vec2 flat2 = vec2(up2.x, -up2.y) * TURN;        // zurückgedreht
		look = mix(look, look2, other);
		orm = mix(orm, orm2, other);
		relief = vec3(mix(vec2(up.x, -up.y), flat2, other), 0.0).xzy * stones;
		look *= 1.45 * mix(0.80, 1.14, f) * mix(0.90, 1.08, n);
		look = mix(look, soil * 0.75, smoothstep(0.52, 0.74, n) * 0.55 * (1.0 - orm.b));      // Erde zwischen den Steinen
		// Am Rand schauen erst die hohen Steine aus der Erde.
		float cover = smoothstep(0.0, 0.25, stones * 1.25 - (1.0 - orm.b) * (1.0 - stones));
		ALBEDO = mix(ALBEDO, look, cover);
		relief *= cover;
		shade = mix(1.0, orm.r, cover);
		deep = 1.0 - cover;
		ROUGHNESS = mix(ROUGHNESS, orm.g, cover);
	}
	float edge = pad_far(p);
	float blur = max(fwidth(p.x) + fwidth(p.y), 0.002);
	float slab = smoothstep(blur, 0.0, edge);
	if (slab > 0.0) {
		vec3 c = mix(vec3(0.33, 0.335, 0.335), base * 0.62, 0.35) * mix(0.86, 1.10, f) * mix(0.93, 1.06, g);
		c *= mix(1.0, 0.80, smoothstep(0.55, 0.75, n * 0.6 + f * 0.4));      // noch feuchte Flecken
		vec2 j = abs(fract(p / 3.0 + 0.5) - 0.5) * 3.0;                       // Dehnfugen alle drei Meter
		float line = 1.0 - smoothstep(0.012, 0.018 + blur, min(j.x, j.y));
		c *= 1.0 - 0.55 * line * smoothstep(0.35, 0.02, blur);
		c *= mix(1.0, 0.62, smoothstep(-0.05, -0.02, edge));                 // Schalkante
		ALBEDO = mix(ALBEDO, c, slab);
		ROUGHNESS = mix(ROUGHNESS, 0.82, slab);
		deep = mix(deep, 0.35, slab);
		relief *= 1.0 - slab;
		shade = mix(shade, 1.0, slab);
	}
	// Löcher: Der Blick geht wirklich hinein, Wände und Boden werden ausgerechnet.
	for (int i = 0; i < hole_count; i++) {
		vec2 q = max(holes[i].xy - p, p - holes[i].zw);
		float d = max(q.x, q.y);
		if (d < 0.0) {
			vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
			vec2 wall = mix(holes[i].xy, holes[i].zw, step(0.0, ray.xz));
			vec2 t = (wall - p) / (ray.xz + sign(ray.xz + 1e-6) * 1e-5);
			float down = min(min(t.x, t.y) * -ray.y, DEEP);
			ALBEDO = vec3(0.17, 0.165, 0.155) * mix(0.75, 0.05, smoothstep(0.0, DEEP * 0.8, down));
			ROUGHNESS = 1.0; SPECULAR = 0.0; deep = 0.0;
		} else if (d < 0.02) {
			ALBEDO *= 0.7;
		}
	}
	AO = shade; AO_LIGHT_AFFECT = 0.55;
	if (dot(relief, relief) > 0.0)
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + relief * 1.25), 0.0)).xyz);
	NORMAL_MAP = bump; NORMAL_MAP_DEPTH = deep;
}
