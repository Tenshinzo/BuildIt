// Lok und Wagen, alles in einem Zeichenaufruf. Rot in der Eckenfarbe ist das Material (Nummer / 16, siehe rolling_stock.gd),
// Alpha ist, wie viel Himmel die Ecke sieht (tools/bake_train.gd), Grün, wie viel Schmutz nach der Höhe über den Schienen dazukommt, Blau, wie ölig es ist.
// Material 0 liest das Blatt mit den fertig bemalten Flächen, der Rest eine kachelbare Struktur und Masken.
shader_type spatial;

uniform sampler2D sheet_a : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sheet_n : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sheet_o : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
// Normale in RG, Rauheit in B, Maske in A
uniform sampler2D cast : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brushed : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lit = 0.0;             // nachts brennen die Laternen

varying vec3 pos;
varying vec3 nor;
varying vec4 info;

void vertex() {
	pos = VERTEX;
	nor = NORMAL;
	info = COLOR;
}

void fragment() {
	int id = int(round(info.r * 16.0));
	vec3 n0 = normalize(nor);
	// Struktur von der Seite, zu der die Fläche am meisten zeigt
	vec3 an = abs(n0);
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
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
	vec2 sx = dFdx(UV);
	vec2 sy = dFdy(UV);
	vec3 n = n0;
	vec3 color;
	float rough;
	float metal = 0.0;
	float open = info.a;
	float ao = 1.0;
	float shine = 0.5;
	if (id == 0) {
		color = textureGrad(sheet_a, UV, sx, sy).rgb;
		vec3 o = textureGrad(sheet_o, UV, sx, sy).rgb;
		ao = o.r;
		rough = o.g;
		metal = o.b;
		vec3 q = textureGrad(sheet_n, UV, sx, sy).xyz * 2.0 - 1.0;
		// Tangenten aus den Ableitungen, das Modell braucht keine
		vec3 p1 = cross(n0, dx);
		vec3 p2 = cross(dy, n0);
		float turn = sign(dot(cross(dx, dy), n0));
		vec3 tt = (p2 * sx.x + p1 * sy.x) * turn;
		vec3 bb = (p2 * sx.y + p1 * sy.y) * turn;
		float len = inversesqrt(max(max(dot(tt, tt), dot(bb, bb)), 1e-16));
		n = normalize(n0 * max(q.z, 0.2) + (tt * q.x - bb * q.y) * len);
	} else if (id == 8) {            // Kohle
		vec4 d = textureGrad(coal, uv * 1.1, ux * 1.1, uy * 1.1);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 1.3);
		color = mix(vec3(0.004), vec3(0.022, 0.023, 0.027), d.a);
		rough = d.b * 0.75;
		ao = mix(0.3, 1.0, d.a);
	} else if (id == 4 || id == 5 || id == 6) {      // blankes Gestänge, Messing, Kupfer
		vec4 d = textureGrad(brushed, uv * 1.7, ux * 1.7, uy * 1.7);
		vec4 e = textureGrad(cast, uv * 0.8, ux * 0.8, uy * 0.8);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.5);
		color = id == 4 ? vec3(0.40, 0.385, 0.36) : (id == 5 ? vec3(0.66, 0.45, 0.18) : vec3(0.50, 0.24, 0.14));
		vec3 old = id == 4 ? vec3(0.135, 0.098, 0.066) : (id == 5 ? vec3(0.21, 0.135, 0.055) : vec3(0.10, 0.060, 0.042));
		// Anlaufen und altes Fett sitzen in den Winkeln, blank ist, was frei steht
		float k = clamp(d.a * 0.45 + e.a * 0.35 + (1.0 - open) * 0.75 + (id == 5 ? -0.10 : 0.10), 0.0, 1.0);
		color = mix(color, old, k);
		metal = mix(1.0, 0.45, k);
		rough = clamp(d.b * 0.48 + k * 0.34, 0.14, 1.0);
	} else if (id == 7 || id == 12) {            // matte Rauchkammer und Guss, 12: vom Feuer verrostet
		vec4 d = textureGrad(cast, uv * 1.6, ux * 1.6, uy * 1.6);
		vec4 e = textureGrad(cast, uv * 0.37 + 0.3, ux * 0.37, uy * 0.37);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.85);
		float spot = smoothstep(0.62, 0.92, e.a * 0.62 + d.a * 0.50);
		vec3 iron = mix(vec3(0.017, 0.017, 0.019), vec3(0.038, 0.036, 0.035), e.b * 0.7 + d.b * 0.3);
		vec3 rust = mix(vec3(0.085, 0.036, 0.018), vec3(0.19, 0.085, 0.040), d.b);
		if (id == 12) {
			color = mix(rust, vec3(0.055, 0.032, 0.024), smoothstep(0.35, 0.75, e.a));
			rough = 0.82 + d.b * 0.15;
		} else {
			color = mix(iron, rust * 0.75, spot * 0.42);
			rough = clamp(0.50 + d.b * 0.30 + spot * 0.2, 0.0, 1.0);
			metal = 0.15 * (1.0 - spot);
		}
	} else if (id == 13) {           // graue Rohre und Bleche, Farbe fast weg
		vec4 d = textureGrad(cast, uv * 2.1, ux * 2.1, uy * 2.1);
		vec4 e = textureGrad(brushed, uv * 0.9, ux * 0.9, uy * 0.9);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.45);
		color = mix(vec3(0.050, 0.052, 0.056), vec3(0.150, 0.150, 0.152), e.b * 0.55 + d.b * 0.25);
		color = mix(color, vec3(0.105, 0.050, 0.026), smoothstep(0.55, 0.85, d.a) * 0.55);
		metal = 0.55;
		rough = clamp(0.30 + d.b * 0.34, 0.0, 1.0);
	} else if (id == 10) {           // Glas der Laternen: dahinter der Spiegel
		vec3 q = vec3(pos.xy, 0.0);
		float ring = 0.5 + 0.5 * sin(length(pos.xy - vec2(0.0, 3.09)) * 160.0);
		color = mix(vec3(0.20, 0.205, 0.20), vec3(0.34, 0.34, 0.32), ring * 0.5 + 0.25);
		rough = 0.07;
		metal = 0.35;
		shine = 0.8;
		EMISSION = vec3(1.0, 0.74, 0.40) * lit * (4.0 + ring * 2.0);
	} else if (id == 11) {           // Glut
		color = vec3(0.02);
		rough = 0.9;
		EMISSION = vec3(1.0, 0.25, 0.04) * 1.6;
	} else if (id == 14) {           // Scheiben: dunkel, spiegeln den Himmel, Staub in den Ecken
		vec4 d = textureGrad(paint, uv * 0.8, ux * 0.8, uy * 0.8);
		color = mix(vec3(0.010, 0.012, 0.013), vec3(0.10, 0.095, 0.080), d.a * 0.22);
		rough = 0.05 + d.a * 0.20;
		shine = 0.8;
		EMISSION = vec3(1.0, 0.62, 0.30) * lit * 0.05;
	} else if (id == 15) {
		vec4 d = textureGrad(cast, uv * 3.0, ux * 3.0, uy * 3.0);
		color = vec3(0.014) + 0.02 * d.a;
		rough = 0.62 + d.b * 0.2;
	} else {                         // Lack: 1 glänzend schwarz, 2 matter schwarz, 3 rot, 9 creme
		vec4 d = textureGrad(paint, uv * 1.3, ux * 1.3, uy * 1.3);
		vec4 e = textureGrad(paint, uv * 0.31 + 0.4, ux * 0.31, uy * 0.31);
		float gloss = id == 1 ? 1.0 : (id == 3 ? 0.55 : (id == 2 ? 0.50 : 0.0));
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * mix(0.55, 0.13, gloss));
		color = id == 1 ? vec3(0.0068, 0.0072, 0.0085) : (id == 2 ? vec3(0.0150, 0.0152, 0.0160) : (id == 3 ? vec3(0.33, 0.0165, 0.0110) : vec3(0.42, 0.36, 0.24)));
		// Blind gewordene Stellen und Schlieren brechen den Glanz
		float dull = smoothstep(0.45, 0.95, e.a * 0.6 + d.a * 0.5);
		color = id == 3 ? mix(color, vec3(0.215, 0.034, 0.024), dull * 0.7) : color + (id == 1 ? 0.003 : 0.010) * dull;
		rough = mix(mix(0.62, 0.105, gloss) + d.b * mix(0.20, 0.05, gloss), 0.48, dull * (id == 1 ? 0.14 : 0.45));
		shine = mix(0.5, 0.85, gloss);
		// Abgeplatzt wird nur stellenweise an freien Fasen
		float edge = smoothstep(0.10, 0.28, 1.0 - max(an.x, max(an.y, an.z))) * step(length(fwidth(n0)), 0.6);
		float chip = smoothstep(0.80, 0.92, d.a * 0.55 + e.a * 0.30 + edge * (id == 1 ? 0.0 : 0.24)) * open;
		color = mix(color, vec3(0.105, 0.050, 0.026), chip * 0.8);
		rough = mix(rough, 0.80, chip);
	}
	if (id != 10 && id != 11) {
		vec4 m = textureGrad(cast, uv * 0.45, ux * 0.45, uy * 0.45);
		float cloud = m.a * 0.6 + m.b * 0.4;
		float veil = mix(0.42, cloud, 0.40);         // Staub liegt als Schleier, nicht in Flecken
		// Staub vom Gleis: unten dicht, dazu in Winkeln und auf allem, was nach oben zeigt
		float low = exp(-max(pos.y - 0.30, 0.0) / 0.42) * info.g;
		float lie = smoothstep(0.35, 0.95, n0.y) * info.g;
		float dust = low * (0.10 + veil * 0.66) + lie * (0.05 + 0.26 * veil * (1.4 - open)) + (1.0 - open) * 0.14 * veil;
		dust = clamp(dust, 0.0, 0.72) * (id == 0 ? 0.5 : (id == 1 ? 0.30 : (id == 2 ? 0.50 : 1.0)));       // auf Lack hält er schlecht
		color = mix(color, vec3(0.082, 0.068, 0.053), dust);
		rough = mix(rough, 0.90, clamp(dust * 1.35, 0.0, 1.0));
		metal *= 1.0 - dust;
		shine = mix(shine, 0.4, dust);
		// Ruß unter dem Trichter und dahinter
		float soot = exp(-length(pos.xz - vec2(0.0, -2.8)) / 0.55) * smoothstep(2.3, 3.4, pos.y) * info.g * (0.25 + cloud * 0.7);
		soot = clamp(soot, 0.0, 0.7);
		color = mix(color, vec3(0.010), soot * (id == 12 ? 0.35 : 0.8));
		rough = mix(rough, 0.80, soot * 0.45);
		// Öl am Gestänge: dunkel und glänzend
		float oil = info.b * smoothstep(0.40, 0.72, cloud);
		color = mix(color, color * 0.40, oil);
		rough = mix(rough, 0.16, oil * 0.8);
	}
	ao *= open * open * (3.0 - 2.0 * open);
	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metal;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	SPECULAR = shine;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
