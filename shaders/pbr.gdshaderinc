#include "res://shaders/sun.gdshaderinc"
#ifdef REVEAL
#include "res://shaders/reveal.gdshaderinc"
#endif
global uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_metal : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D marble : filter_linear_mipmap_anisotropic, repeat_enable;     // R helle, G dunkle Platte, siehe tools/marble_texture.py
uniform float scale = 0.5;
uniform bool triplanar = true;      // sonst UV aus dem Modell (Holzmaserung)
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_strength = 1.0;
uniform float rough_mul = 1.0;
uniform float metal = 0.0;
uniform float age = 0.0;            // Schmutz und Verwitterung
uniform float vary = 0.12;          // Farbunterschied von Teil zu Teil
uniform bool carried = false;       // bewegt sich: Zufall nicht aus dem Ort ableiten
uniform vec3 base : source_color = vec3(1.0);   // Grundfarbe moderner, gleichmäßiger Oberflächen
uniform float calm = 0.0;           // wie stark sie die Farbe der Textur ersetzt, die Helligkeitszeichnung bleibt
uniform bool packed = false;        // neue Oberflächen: zwei Texturen statt vier, siehe tools/surface_textures.py
uniform bool turned = false;        // jede Platte dreht und verschiebt das Muster anders, siehe Mats.piece
uniform bool colored = true;        // gepackt und mit eigener Farbtextur, sonst zählt nur base
uniform float lum = 0.13;           // mittlere Helligkeit der Farbtextur
uniform float draw = 0.45;          // wie deutlich ihre Zeichnung unter der Grundfarbe bleibt
uniform float chip = 0.0;           // hell abgestoßene Kanten
uniform vec3 edge_color : source_color = vec3(0.16, 0.72, 1.0);

varying vec3 lp;
varying vec3 wp;
varying vec3 ln;
varying flat vec3 part;             // Zufallswerte je Bauteil

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = carried ? vec3(1.0, 2.0, 3.0) : MODEL_MATRIX[3].xyz;
	part = fract(sin(vec3(dot(o, vec3(12.99, 78.23, 37.72)), dot(o, vec3(39.35, 11.14, 83.16)), dot(o, vec3(73.16, 52.24, 9.15)))) * 4375.85);
}

vec3 unpack_n(vec2 uv) {
	vec3 n = texture(tex_normal, uv).xyz * 2.0 - 1.0;
	n.xy *= normal_strength;
	return n;
}

void fragment() {
	float front = 1.0;
#ifdef REVEAL
	front = built(lp);
	if (front < 0.0) discard;
#endif
	vec3 N = normalize(ln);
	vec3 a; vec3 o; vec3 n; float m;
	vec3 piece = COLOR.a < 0.95 ? part : fract(part + COLOR.rgb);   // Zufall je Platte, auch wenn mehrere in einem Bauteil liegen
	if (packed) {
		vec3 dx = dFdx(lp), dy = dFdy(lp);
		vec2 uv, ux, uy;
		vec3 T, B;
		if (triplanar) {      // eine Seite statt dreier: Bauteile sind fast überall eben
			vec3 q = lp + piece * 7.0, w = abs(N);
			if (w.x > w.y && w.x > w.z) { uv = q.zy; ux = dx.zy; uy = dy.zy; T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, 1.0, 0.0); }
			else if (w.y > w.z) { uv = q.xz; ux = dx.xz; uy = dy.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, 1.0); }
			else { uv = q.xy; ux = dx.xy; uy = dy.xy; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 1.0, 0.0); }
			if (turned) {
				float an = piece.z * 6.2832;
				mat2 r = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an)));
				uv = r * uv; ux = r * ux; uy = r * uy;
				vec3 T0 = T;
				T = T0 * r[0].x + B * r[1].x; B = T0 * r[0].y + B * r[1].y;
			}
			uv *= scale; ux *= scale; uy *= scale;
		} else {
			uv = UV * scale + part.xy; ux = dFdx(uv); uy = dFdy(uv);
			vec3 r1 = cross(dy, N), r2 = cross(N, dx);
			T = r1 * ux.x + r2 * uy.x; B = r1 * ux.y + r2 * uy.y;
			float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-14));
			T *= im; B *= im;
		}
		vec4 s = textureGrad(tex_normal, uv, ux, uy);
		vec4 c = colored ? textureGrad(tex_albedo, uv, ux, uy) : vec4(base, 1.0);
		vec2 t = (s.xy * 2.0 - 1.0) * normal_strength;
		n = normalize(N + T * t.x - B * t.y);
		a = c.rgb;
		o = vec3(c.a, s.b, 0.0);
		m = 0.0;
		if (calm > 0.0) {
			float l = colored ? dot(a, vec3(0.30, 0.59, 0.11)) / lum : 0.70 + 0.6 * s.b;
			a = mix(colored ? a : base, base * max(mix(1.0, l, draw), 0.15), calm);
		}
		if (chip > 0.0) {     // Wölbung aus dem Nachbarpixel: An Kanten ist Stein ausgebrochen, Lack abgerieben
			float bend = (dot(dFdx(N), dx) + dot(dFdy(N), dy)) / max(dot(dx, dx) + dot(dy, dy), 1e-10);
			float worn = smoothstep(12.0, 45.0, bend) * smoothstep(0.012, 0.004, max(length(dx), length(dy))) * smoothstep(0.35, 0.65, s.a);
			a = mix(a, a * 1.35 + 0.02, worn * chip);
		}
	} else if (triplanar) {
		vec3 q = lp + part * 7.0;
		vec3 w = pow(abs(N), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec2 ux = vec2(q.z, -q.y) * scale, uy = q.xz * scale, uz = vec2(q.x, -q.y) * scale + 0.37;
		a = texture(tex_albedo, ux).rgb * w.x + texture(tex_albedo, uy).rgb * w.y + texture(tex_albedo, uz).rgb * w.z;
		o = texture(tex_orm, ux).rgb * w.x + texture(tex_orm, uy).rgb * w.y + texture(tex_orm, uz).rgb * w.z;
		m = texture(tex_metal, ux).r * w.x + texture(tex_metal, uy).r * w.y + texture(tex_metal, uz).r * w.z;
		vec3 n1 = unpack_n(ux), n2 = unpack_n(uy), n3 = unpack_n(uz);
		n = normalize(N + w.x * vec3(0.0, n1.y, n1.x) + w.y * vec3(n2.x, 0.0, -n2.y) + w.z * vec3(n3.x, n3.y, 0.0));
	} else {
		vec2 uv = UV * scale + part.xy;
		a = texture(tex_albedo, uv).rgb; o = texture(tex_orm, uv).rgb; m = texture(tex_metal, uv).r;
		vec3 t = unpack_n(uv);
		vec3 dpx = dFdx(lp), dpy = dFdy(lp);
		vec2 dx = dFdx(UV), dy = dFdy(UV);
		vec3 r1 = cross(dpy, N), r2 = cross(N, dpx);
		vec3 T = r1 * dx.x + r2 * dy.x, B = r1 * dx.y + r2 * dy.y;
		float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
		n = normalize(N + (T * t.x - B * t.y) * im);
	}
	if (calm > 0.0 && !packed) {
		const vec3 LUM = vec3(0.30, 0.59, 0.11);
		float mid = dot(textureLod(tex_albedo, vec2(0.5), 12.0).rgb, LUM);
		a = mix(a, base * mix(1.0, dot(a, LUM) / max(mid, 0.01), 0.45), calm);
	}
	// Oberfläche aus dem Modell, siehe Mats.TONE: 1 keine, darunter Beize, Lack, Marmor und Metall
	float shine = 0.0, polish = 1.0;
	if (COLOR.a < 0.95) {
		const vec3 LUMA = vec3(0.30, 0.59, 0.11);
		vec3 c = pow(COLOR.rgb, vec3(2.2));
		float g = dot(a, LUMA) / (triplanar || calm <= 0.0 ? max(dot(base, LUMA), 0.01) : packed ? 0.068 : max(dot(textureLod(tex_albedo, vec2(0.5), 12.0).rgb, LUMA), 0.01));
		if (COLOR.a > 0.70) {     // Furnier: dunklere und hellere Wolken quer durch die Fläche
			vec2 vq = (abs(N.x) > 0.6 ? lp.zy : lp.xy) + part.xy * 5.0;
			float cloud = textureLod(noise_tex, vq * vec2(0.33, 0.13), 3.0).r;
			a = c * mix(1.0, g, 0.9) * mix(0.74, 1.18, smoothstep(0.30, 0.70, cloud));
			polish = mix(0.95, 0.75, cloud);
		}
		else if (COLOR.a > 0.50) { a = c * mix(1.0, g, 0.12); n = normalize(mix(N, n, 0.30)); polish = 0.55; }
		else if (COLOR.a > 0.30) {
			vec2 vq = abs(N.y) > 0.6 ? lp.xz : (abs(N.x) > 0.6 ? lp.zy : lp.xy);
			vec2 own = fract(vec2(COLOR.a * 91.7, COLOR.a * 57.3) + part.yz);     // jede Fliese aus einem anderen Stück Marmor
			vq = mat2(vec2(cos(own.x * 6.2832), sin(own.x * 6.2832)), vec2(-sin(own.x * 6.2832), cos(own.x * 6.2832))) * vq + (part.xy + own) * 5.0;
			vec3 px = dFdx(lp), py = dFdy(lp);
			vec2 ux = abs(N.y) > 0.6 ? px.xz : (abs(N.x) > 0.6 ? px.zy : px.xy), uy = abs(N.y) > 0.6 ? py.xz : (abs(N.x) > 0.6 ? py.zy : py.xy);
			bool night = dot(c, LUMA) < 0.15;     // dunkler Marmor mit hellen Adern, sonst heller mit grauen
			vec2 size = night ? vec2(0.40, 0.80) : vec2(0.62, 0.50);
			vec3 slab = textureGrad(marble, vq * size, ux * size, uy * size).rgb;
			if (night) a = mix(c * mix(0.35, 2.1, smoothstep(0.02, 0.55, slab.g)), vec3(0.50, 0.52, 0.47), smoothstep(0.52, 0.92, slab.g));
			else a = c * mix(vec3(0.30, 0.31, 0.335), vec3(1.10), slab.r);
			n = N; polish = 0.42;
		}
		else {                    // Metall: Anlauffarben, Putzstreifen und Griffspuren
			vec2 vq = abs(N.y) > 0.6 ? lp.xz : (abs(N.x) > 0.6 ? lp.zy : lp.xy);
			float dull = textureLod(noise_tex, vq * 0.45 + part.xy, 3.0).r * 0.7 + textureLod(noise_tex, vq * 2.6, 2.0).r * 0.3;
			float wipe = textureLod(noise_tex, vq * vec2(9.0, 1.1), 1.0).r;
			dull = smoothstep(0.36, 0.72, dull);
			a = mix(c * mix(0.88, 1.06, wipe), c * c * vec3(0.75, 0.70, 0.70), dull * 0.45);
			n = normalize(mix(N, n, 0.25)); shine = mix(0.95, 0.78, dull); polish = mix(0.42, 0.85, dull) + (wipe - 0.5) * 0.3;
		}
	}
	ALBEDO = a * tint * (1.0 + (piece.x - 0.5) * 2.0 * vary) * mix(vec3(1.0), vec3(1.05, 1.0, 0.93), (piece.y - 0.5) * vary * 4.0);
	ROUGHNESS = clamp(o.g * rough_mul * polish, 0.06, 1.0);
	METALLIC = max(m * metal, shine);
	AO = o.r; AO_LIGHT_AFFECT = 0.4; SPECULAR = 0.45;
	if (age > 0.0) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float vert = 1.0 - abs(wn.y);
		vec2 q = abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy;
		float n1 = texture(noise_tex, q * 0.11).r, st = texture(noise_tex, vec2(q.x * 0.9, q.y * 0.06)).r;
		float foot = smoothstep(0.9, 0.0, wp.y + (n1 - 0.5) * 1.4) * vert;
		float streak = smoothstep(0.52, 0.72, st) * smoothstep(0.35, 0.6, n1) * vert;
		ALBEDO *= mix(vec3(1.0), vec3(0.48, 0.45, 0.38), clamp(foot * 0.7 + streak * 0.4, 0.0, 1.0) * age);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * n), 0.0)).xyz);
#ifdef REVEAL
	if (progress < 0.999) {
		float e = smoothstep(0.10, 0.0, front);
		EMISSION = edge_color * e * e * 2.2;
	}
#endif
}

void light() {
	vec3 L = LIGHT_COLOR * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) L *= sun_tint(wp);
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 H = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, H), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 1e-3), lh = clamp(dot(LIGHT, H), 0.0, 1.0);
	float al = max(ROUGHNESS * ROUGHNESS, 0.01), a2 = al * al, d = (nh * a2 - nh) * nh + 1.0;
	float D = a2 / (PI * d * d);
	float V = 0.5 / max(mix(2.0 * nl * nv, nl + nv, al), 1e-4);
	vec3 F0 = mix(vec3(0.036), ALBEDO, METALLIC);
	vec3 F = F0 + (1.0 - F0) * pow(1.0 - lh, 5.0);
	// Lampen haben keine Schatten: Was Boden und Wände zurückwerfen, hellt die abgewandte Seite etwas auf, sonst ist sie nachts schwarz.
	float fill = LIGHT_IS_DIRECTIONAL ? 0.0 : 0.11 * (1.0 - nl);
	DIFFUSE_LIGHT += (nl + fill) * L / PI * (1.0 - METALLIC);
	SPECULAR_LIGHT += min(D * V, 60.0) * F * nl * L * SPECULAR_AMOUNT;
}
