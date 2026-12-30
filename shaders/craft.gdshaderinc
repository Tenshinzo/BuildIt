// Oberflächen für Werkzeug, Laternen und Geräte: ein Zeichenaufruf je Modell, wie bei der Lok (train.gdshader).
// Eckenfarbe: Rot = Material (Nummer / 32, siehe craft.gd), Grün = Farbe (Platz in der Palette / 32),
// Blau = wie viel angefasst wird, Alpha = wie viel Himmel die Ecke sieht (tools/bake_craft.gd).
#ifdef REVEAL
#include "res://shaders/reveal.gdshaderinc"
uniform vec3 edge_color : source_color = vec3(0.16, 0.72, 1.0);
#endif
// Normale in RG, Rauheit in B, Maske in A
uniform sampler2D cast : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brushed : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D labels : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 palette[28] : source_color;
uniform float grain = 6.0;       // wie fein die Strukturen sind: Handwerkzeug 6, Laternen 1,6
uniform float dirt = 0.5;        // Staub in Winkeln und auf allem, was nach oben zeigt
uniform float used = 0.6;        // blanke Kanten und Kratzer
uniform float stain = 1.0;       // Anlauffarben und Flecken auf blankem Stahl und Messing
uniform float foot = 0.0;        // unten kommt Spritzwasser dazu, Höhe in Metern
uniform vec4 up = vec4(0.0, 1.0, 0.0, 0.0);   // wo im Modell oben ist, w: Höhe des Nullpunkts über dem Boden

varying vec3 pos;
varying vec3 nor;
varying vec4 info;

void vertex() {
	pos = VERTEX;
	nor = NORMAL;
	info = COLOR;
}

void fragment() {
#ifdef REVEAL
	float front = built(pos);
	if (front < 0.0) discard;
#endif
	int id = int(round(info.r * 32.0));
	int slot = int(round(info.g * 32.0));
	vec3 tint = palette[slot];
	bool label = id == 12;
	if (label) id = slot == 1 ? 1 : slot == 2 ? 2 : 4;
	vec3 n0 = normalize(nor);
	vec3 an = abs(n0);
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	// Struktur von der Seite, zu der die Fläche am meisten zeigt
	vec2 uv;
	vec2 ux;
	vec2 uy;
	vec3 t;
	vec3 b;
	if (an.x > an.y && an.x > an.z) {
		uv = pos.zy; ux = dx.zy; uy = dy.zy; t = vec3(0, 0, 1); b = vec3(0, 1, 0);
	} else if (an.y > an.z) {
		uv = pos.zx; ux = dx.zx; uy = dy.zx; t = vec3(0, 0, 1); b = vec3(1, 0, 0);
	} else {
		uv = pos.xy; ux = dx.xy; uy = dy.xy; t = vec3(1, 0, 0); b = vec3(0, 1, 0);
	}
	uv *= grain; ux *= grain; uy *= grain;
	// Wie stark die Fläche nach außen gewölbt ist, 1 / Radius: An Fasen reibt sich zuerst etwas ab.
	vec3 nx = dFdx(n0);
	vec3 ny = dFdy(n0);
	float pixel = max(length(dx), length(dy));
	float bend = (dot(nx, dx) + dot(ny, dy)) / max(dot(dx, dx) + dot(dy, dy), 1e-12);
	float edge = smoothstep(25.0 * grain, 95.0 * grain, bend) * smoothstep(0.020 / grain, 0.005 / grain, pixel);

	float open = info.a;
	vec4 big = textureGrad(cast, uv * 0.31 + 0.37, ux * 0.31, uy * 0.31);
	vec3 n = n0;
	vec3 color = tint;
	float rough = 0.5;
	float metal = 0.0;
	float shine = 0.5;
	float hold = 1.0;                // wie gut Staub hält
	float grip = info.b;
	vec3 glow = vec3(0.0);
	if (id == 1 || id == 3) {        // blanker Stahl, Messing
		vec4 d = textureGrad(brushed, uv * 1.4, ux * 1.4, uy * 1.4);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.45);
		float k = clamp((d.a * 0.50 + big.a * 0.30) * stain * (1.0 - grip * 0.8) + (1.0 - open) * 0.80 - edge * 0.5 - 0.05, 0.0, 1.0);
		vec3 old = id == 1 ? tint * vec3(0.42, 0.34, 0.27) : tint * vec3(0.34, 0.31, 0.32);
		color = mix(tint, old, k);
		metal = mix(1.0, 0.55, k);
		rough = clamp(d.b * 0.55 + k * 0.30 - edge * 0.08, 0.16, 1.0);
		hold = 0.5;
	} else if (id == 2) {            // brünierter, geschmiedeter Stahl, an den Kanten blank
		vec4 d = textureGrad(cast, uv * 1.5, ux * 1.5, uy * 1.5);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.50);
		color = tint * mix(0.75, 1.35, d.b * 0.6 + big.b * 0.4);
		metal = 0.80;
		rough = clamp(0.32 + d.b * 0.30, 0.0, 1.0);
		float bare = clamp(edge * used * (0.55 + big.b) * 1.2, 0.0, 1.0);
		color = mix(color, vec3(0.46, 0.45, 0.43), bare);
		rough = mix(rough, 0.30, bare);
		metal = mix(metal, 1.0, bare);
		float spot = smoothstep(0.66, 0.95, d.a * 0.5 + big.a * 0.55) * (1.0 - bare);
		color = mix(color, vec3(0.13, 0.062, 0.032), spot * 0.45);
		metal *= 1.0 - spot * 0.45;
		hold = 0.6;
	} else if (id == 4 || id == 9) { // Kunststoff mit Narbung, 9: glatter und heller, die Knochen der Robos
		vec4 d = textureGrad(cast, uv * 5.5, ux * 5.5, uy * 5.5);
		vec4 e = textureGrad(paint, uv * 0.55, ux * 0.55, uy * 0.55);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * (id == 4 ? 0.55 : 0.20) * (1.0 - edge * 0.7));
		color = tint * mix(0.90, 1.06, d.b);
		rough = (id == 4 ? 0.47 : 0.36) + d.b * 0.14 + (e.b - 0.4) * 0.2;
		// Kanten sind blankgerieben und heller, dazu feine Schrammen
		float rub = clamp(edge * used * (0.35 + big.b), 0.0, 1.0);
		color = mix(color, color * 1.28 + 0.030, rub * 0.75);
		rough = mix(rough, 0.33, rub * 0.7);
		float scuff = smoothstep(0.42, 0.74, e.a * 0.6 + big.a * 0.45) * used;
		color = mix(color, color * 0.66 + 0.018, scuff * 0.65);
		color *= mix(1.0, 0.80 + 0.4 * big.b, 0.7);
		rough = mix(rough, 0.66, scuff * 0.6);
	} else if (id == 5) {            // Gummi und weicher Griff
		vec4 d = textureGrad(cast, uv * 7.0, ux * 7.0, uy * 7.0);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.55);
		color = tint * mix(0.75, 1.30, d.b);
		rough = 0.78 + d.b * 0.12;
		float rub = clamp(edge * used + grip * 0.55, 0.0, 1.0);
		color = mix(color, color * 1.5 + 0.006, rub * 0.5);
		rough = mix(rough, 0.52, rub * 0.7);
		shine = 0.35;
		hold = 1.4;
	} else if (id == 6) {            // geöltes Holz, Maserung läuft entlang V
		vec2 q = UV * 3.4 + 0.21;
		vec3 a = texture(wood_a, q).rgb;
		vec3 w = texture(wood_n, q).xyz * 2.0 - 1.0;
		vec2 sx = dFdx(UV);
		vec2 sy = dFdy(UV);
		vec3 p1 = cross(n0, dx);
		vec3 p2 = cross(dy, n0);
		float turn = sign(dot(cross(dx, dy), n0));
		vec3 tt = (p2 * sx.x + p1 * sy.x) * turn;
		vec3 bb = (p2 * sx.y + p1 * sy.y) * turn;
		float len = inversesqrt(max(max(dot(tt, tt), dot(bb, bb)), 1e-16));
		n = normalize(n0 + (tt * w.x - bb * w.y) * len * 0.55);
		float g = dot(a, vec3(0.30, 0.59, 0.11)) * 4.2;
		color = tint * mix(0.45, 1.25, clamp(g, 0.0, 1.3));
		// Griffspuren: dunkel und speckig, wo die Hand sitzt, hell abgerieben an den Kanten
		float hand = grip * (0.55 + 0.6 * big.b);
		color = mix(color, color * vec3(0.58, 0.52, 0.48), clamp(hand, 0.0, 1.0) * 0.55);
		rough = mix(0.52, 0.30, clamp(hand, 0.0, 1.0)) + (1.0 - clamp(g, 0.0, 1.0)) * 0.14;
		color = mix(color, tint * 1.9 + 0.02, edge * used * 0.35);
		hold = 0.6;
	} else if (id == 7 || id == 0) { // 7: Lack auf Blech, 0: Farbe auf Gusseisen
		vec4 d = id == 0 ? textureGrad(cast, uv * 1.5, ux * 1.5, uy * 1.5) : textureGrad(paint, uv * 1.0, ux * 1.0, uy * 1.0);
		vec4 e = textureGrad(paint, uv * 0.27 + 0.4, ux * 0.27, uy * 0.27);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * (id == 0 ? 0.42 : 0.16));
		float dull = smoothstep(0.42, 0.92, e.a * 0.55 + big.b * 0.5);
		color = mix(tint, tint * 0.80 + 0.012, dull * 0.7);
		rough = mix(id == 0 ? 0.28 : 0.24, 0.50, dull * 0.55) + d.b * 0.12;
		shine = 0.62;
		// Abgeplatzt: erst Grundierung, in der Mitte Rost oder blankes Blech
		float worn = d.a * 0.30 + big.a * 0.42 + edge * 0.42 * (0.4 + used);
		float chip = smoothstep(0.64, 0.70, worn) * used * smoothstep(0.15, 0.5, open);
		float bare = smoothstep(0.72, 0.80, worn) * used;
		color = mix(color, tint * 0.45 + vec3(0.040, 0.036, 0.032), chip);
		color = mix(color, mix(vec3(0.17, 0.075, 0.036), vec3(0.30, 0.285, 0.27), edge * (id == 7 ? 0.9 : 0.35)), bare);
		rough = mix(rough, 0.66, chip);
		metal = bare * edge * 0.6;
	} else if (id == 8) {            // leuchtet: Anzeigen und LEDs
		glow = tint * 3.0;
		color = tint * 0.2;
		rough = 0.25;
	} else if (id == 10) {           // Stoff und Gurtband
		float fine = 240.0 / grain;  // ein Faden ist überall gut 4 mm breit
		vec2 q = uv * fine;
		float fade = smoothstep(0.9, 0.25, max(length(ux), length(uy)) * fine);
		vec2 s = sin(q * 6.2832) * fade;
		n = normalize(n0 + (t * s.x + b * s.y) * 0.22);
		color = tint * (0.90 + 0.10 * s.x * s.y) * mix(0.80, 1.10, big.b);
		rough = 0.92;
		shine = 0.25;
		hold = 1.3;
	} else if (id == 11) {           // Glas und Linsen
		color = tint * 0.35;
		rough = 0.05;
		shine = 0.8;
		hold = 0.35;
	}
	if (label) {                     // Aufkleber, wo er durchsichtig ist, bleibt das Gehäuse. Auf Stahl ist es eingeschlagen.
		vec4 l = texture(labels, UV);
		float ink = l.a * (1.0 - 0.8 * used * smoothstep(0.60, 0.72, textureGrad(paint, uv * 0.9, ux * 0.9, uy * 0.9).a * 0.55 + big.a * 0.40));
		color = mix(color, id == 4 ? l.rgb : color * 0.12, ink);
		rough = mix(rough, id == 4 ? 0.36 : 0.75, ink);
		metal *= 1.0 - ink;
	}
	// Staub in Winkeln und auf dem, was nach oben zeigt, dazu dunkler Schmutz in engen Fugen
	vec4 m = textureGrad(cast, uv * 0.45, ux * 0.45, uy * 0.45);
	float cloud = m.a * 0.5 + m.b * 0.5;
	float seam = smoothstep(0.62, 0.20, open);
	float dust = (seam * 0.45 + smoothstep(0.30, 0.95, dot(n0, up.xyz)) * 0.16 * (1.35 - open)) * (0.35 + cloud) * dirt * hold;
	if (foot > 0.0)
		dust += exp(-max(dot(pos, up.xyz) + up.w, 0.0) / foot) * (0.20 + 0.65 * cloud) * dirt;
	dust = clamp(dust, 0.0, 0.75) * (id == 8 ? 0.0 : 1.0);
	color = mix(color, vec3(0.105, 0.086, 0.066), dust);
	rough = mix(rough, 0.90, dust);
	metal *= 1.0 - dust;
	shine = mix(shine, 0.4, dust);
	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metal;
	AO = open * open * (3.0 - 2.0 * open);
	AO_LIGHT_AFFECT = 0.25;
	SPECULAR = shine;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * n), 0.0)).xyz);
	EMISSION = glow;
#ifdef REVEAL
	if (progress < 0.999) {
		float e = smoothstep(0.10, 0.0, front);
		EMISSION += edge_color * e * e * 2.2;
	}
#endif
}
