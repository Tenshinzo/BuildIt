// Lok und Wagen, alles in einem Zeichenaufruf. Rot in der Eckenfarbe ist das Material (Nummer / 16, siehe rolling_stock.gd),
// Grün, wie viel Schmutz nach der Höhe über den Schienen dazukommt, Blau, wie ölig es ist.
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
varying vec3 info;

void vertex() {
	pos = VERTEX;
	nor = NORMAL;
	info = COLOR.rgb;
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
	float ao = 1.0;
	if (id == 0) {
		color = 1.0 - pow(1.0 - textureGrad(sheet_a, UV, sx, sy).rgb, vec3(1.7));      // Lack leuchtet auch im Schatten noch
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
	} else if (id == 4 || id == 5 || id == 6) {      // Stahl, Messing, Kupfer
		vec4 d = textureGrad(brushed, uv * 1.7, ux * 1.7, uy * 1.7);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.7);
		color = id == 4 ? vec3(0.52, 0.53, 0.54) : (id == 5 ? vec3(0.80, 0.53, 0.20) : vec3(0.72, 0.33, 0.18));
		vec3 old = id == 4 ? vec3(0.20, 0.13, 0.085) : (id == 5 ? vec3(0.27, 0.15, 0.055) : vec3(0.20, 0.095, 0.055));
		float k = d.a * 0.75;
		color = mix(color, old, k);
		metal = mix(1.0, 0.55, k);
		rough = clamp(d.b * 0.62 + k * 0.30, 0.12, 1.0);
	} else if (id == 7) {            // Guss
		vec4 d = textureGrad(cast, uv * 1.3, ux * 1.3, uy * 1.3);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.8);
		color = mix(vec3(0.030, 0.031, 0.034), vec3(0.085, 0.036, 0.016), d.a * 0.8);
		rough = d.b + 0.08;
		metal = 0.25 * (1.0 - d.a);
	} else if (id == 10) {           // Glas der Laternen
		color = vec3(0.75, 0.72, 0.62);
		rough = 0.08;
		EMISSION = vec3(1.0, 0.74, 0.40) * (0.05 + lit * 5.0);
	} else if (id == 11) {           // Glut
		color = vec3(0.02);
		rough = 0.9;
		EMISSION = vec3(1.0, 0.25, 0.04) * 1.6;
	} else {                         // Lack: grün, schwarz, rot, creme
		vec4 d = textureGrad(paint, uv * 1.3, ux * 1.3, uy * 1.3);
		n = normalize(n0 + (t * (d.x * 2.0 - 1.0) - b * (d.y * 2.0 - 1.0)) * 0.8);
		color = id == 1 ? vec3(0.0100, 0.070, 0.028) : (id == 2 ? vec3(0.0185, 0.0188, 0.0205) : (id == 3 ? vec3(0.30, 0.0100, 0.0068) : vec3(0.52, 0.44, 0.28)));
		rough = d.b * 0.85;
		// Abgeplatzt wird an den Fasen, dort zeigt die Fläche in keine der drei Richtungen.
		float edge = smoothstep(0.03, 0.25, 1.0 - max(an.x, max(an.y, an.z)));
		float chip = smoothstep(0.55, 0.75, d.a * 0.62 + edge * 0.40);
		color = mix(color, vec3(0.095, 0.034, 0.012), chip * 0.85);
		rough = mix(rough, 0.85, chip);
	}
	if (id != 10 && id != 11) {
		vec4 m = textureGrad(cast, uv * 0.45, ux * 0.45, uy * 0.45);
		float cloud = m.a * 0.6 + m.b * 0.4;
		// Staub vom Gleis sitzt unten und auf waagerechten Flächen
		float low = clamp(exp(-max(pos.y - 0.25, 0.0) / 0.32), 0.0, 1.0) * info.g;
		float dust = clamp(low * (0.25 + cloud * 0.75) + max(n0.y, 0.0) * 0.16 * info.g * cloud, 0.0, 0.75) * (id == 0 ? 0.45 : 1.0);
		color = mix(color, vec3(0.105, 0.080, 0.055), dust);
		rough = mix(rough, 0.92, dust);
		metal *= 1.0 - dust;
		// Ruß rund um den Schornstein und nach hinten über alles, was nach oben zeigt
		vec2 far = vec2(length(pos.xz - vec2(0.0, -2.2)), pos.y - 1.9);
		float soot = (exp(-far.x / 0.45) * smoothstep(-0.5, 0.6, far.y) + max(n0.y, 0.0) * smoothstep(1.2, 2.0, pos.y) * 0.45) * info.g * (0.4 + cloud);
		soot = clamp(soot, 0.0, 0.85) * (id == 0 ? 0.4 : 1.0);
		color = mix(color, vec3(0.006), soot);
		rough = mix(rough, 0.9, soot);
		metal *= 1.0 - soot * 0.8;
		// Öl am Gestänge: dunkel und glänzend
		float oil = info.b * smoothstep(0.35, 0.75, cloud);
		color = mix(color, color * 0.35, oil);
		rough = mix(rough, 0.13, oil * 0.9);
	}
	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metal;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
