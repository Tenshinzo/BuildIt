// Rauchfahne, Schritt für Schritt durch ein Rauschen im Raum gerechnet (Raymarching). Gezeichnet werden die Rückseiten einer
// Hülle, die der Fahne folgt. Die Fahne biegt sich mit dem Wind und bleibt hinter dem fahrenden Zug zurück.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

uniform sampler3D noise : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float tall = 7.0;            // Höhe der Fahne
uniform vec3 drift = vec3(0.5, 0.0, 0.2);       // so weit ist sie oben verweht
uniform float power = 0.5;           // 0 im Stand bis 1 unter Volldampf
uniform float time_ = 0.0;
uniform float steps = 26.0;
uniform float frame = 0.0;           // Das Muster wechselt mit jedem Bild, so verschwinden die Stufen zwischen den Schritten
uniform vec3 light = vec3(3.0);      // Sonne oder Mond
uniform vec3 sky = vec3(0.4);
global uniform vec3 sun_dir;

varying vec3 at;

float wide(float u) { return 0.30 + (1.35 + 0.55 * power) * pow(u, 0.75); }

vec3 middle(float h) {
	float u = clamp(h / tall, 0.0, 1.0);
	return vec3(drift.x, 0.0, drift.z) * pow(u, 1.45);
}

void vertex() {
	// VERTEX ist ein Zylinder mit Halbmesser 1 und Höhe 1
	float u = VERTEX.y;
	vec3 c = middle(u * tall);
	VERTEX = vec3(c.x + VERTEX.x * wide(u) * 1.12, u * tall, c.z + VERTEX.z * wide(u) * 1.12);
	at = VERTEX;
}

float thick(vec3 p, bool fine) {
	float u = p.y / tall;
	if (u <= 0.0 || u >= 1.0) {
		return 0.0;
	}
	vec3 q = p - middle(p.y);
	float w = wide(u);
	float r = length(q.xz) / w;
	if (r > 1.0) {
		return 0.0;
	}
	// Der Rauch steigt, wird dabei langsamer und wälzt sich
	float rise = time_ * (0.35 + 0.35 * power);
	// Die Zeit steht außerhalb der Division: Sonst staucht sie das Muster mit jeder Minute mehr, bis die Fahne aus Streifen besteht.
	vec3 s = vec3(q.x, p.y, q.z) / (0.62 + 0.75 * w) - vec3(0.0, rise * 1.5, 0.0);
	float a = texture(noise, s * 0.26).r;
	float d = (a - 0.5) * 1.7;
	if (fine) {
		// Ballen mit scharfen Falten dazwischen, wie Blumenkohl
		float b = abs(texture(noise, s * 0.52 + vec3(0.0, -rise * 0.10, a * 0.22)).r * 2.0 - 1.0);
		float c = abs(texture(noise, s * 1.25 + vec3(a * 0.3, -rise * 0.18, 0.0)).r * 2.0 - 1.0);
		d += (b - 0.30) * 0.75 + (c - 0.30) * 0.34;
	}
	float puff = 0.5 + 0.5 * sin(p.y * 2.1 - rise * 4.2 + a * 5.0);
	float shape = (1.0 - r * r) * 0.85 + d + (puff - 0.5) * 0.35 * (1.0 - u) - 0.36 - u * 0.16;
	return clamp(shape * 3.2, 0.0, 1.0) * mix(2.6, 0.55, sqrt(u)) * mix(0.45, 1.0, power) * smoothstep(0.0, 0.03, u) * smoothstep(1.0, 0.55, u);
}

void fragment() {
	mat4 inv = inverse(MODEL_MATRIX);
	vec3 eye = (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = at - eye;
	float far = length(dir);
	dir /= far;
	// Bis hierhin ist etwas Festes im Weg
	float z = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float solid = length(v.xyz / v.w);
	float back = far;
	far = min(far, solid);
	// Eintritt in den Kasten um die Fahne
	vec3 top = vec3(drift.x, 0.0, drift.z);
	float w = wide(1.0) * 1.12;
	vec3 lo = min(vec3(0.0), top) - vec3(w, 0.0, w);
	vec3 hi = max(vec3(0.0), top) + vec3(w, 0.0, w);
	hi.y = tall;
	vec3 t0 = (lo - eye) / dir;
	vec3 t1 = (hi - eye) / dir;
	vec3 tn = min(t0, t1);
	float near = max(max(max(tn.x, tn.y), tn.z), 0.0);
	// Die Fahne ist unten viel schmaler als der Kasten. Weiter vorn als ihre Breite an dieser Stelle ist nichts, dort wären die Schritte verschenkt.
	float flat_ = max(length(dir.xz), 0.25);
	float u0 = clamp(at.y / tall, 0.0, 1.0);
	float u1 = clamp(u0 - dir.y * 2.3 * wide(1.0) / flat_ / tall, 0.0, 1.0);
	near = max(near, back - 2.4 * wide(max(u0, u1)) / flat_);
	if (near >= far) {
		discard;
	}
	vec3 sun = normalize((inv * vec4(sun_dir, 0.0)).xyz);
	float forward = dot(dir, sun);
	float phase = 0.55 + 0.75 * pow(max(forward, 0.0), 5.0);
	float len = far - near;
	float stride = len / steps;
	float t = near + stride * fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588238 * frame, vec2(0.06711056, 0.00583715))));
	float through = 1.0;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < int(steps); i++) {
		vec3 p = eye + dir * t;
		float d = thick(p, true);
		if (d > 0.01) {
			// Zwei Proben zur Sonne: Was im eigenen Schatten liegt, wird dunkel
			float self = thick(p + sun * 0.28, false) * 0.45 + thick(p + sun * 0.80, false) * 0.75;
			float lit_ = exp(-self * 1.5) * phase + 0.10;
			float u = clamp(p.y / tall, 0.0, 1.0);
			vec3 tint = mix(vec3(0.34, 0.33, 0.33), vec3(0.80), smoothstep(0.0, 0.45, u));
			vec3 c = tint * (light * lit_ * 0.32 + sky * (0.55 + 0.45 * u));
			float a = 1.0 - exp(-d * stride * 2.2);
			sum += c * a * through;
			through *= 1.0 - a;
			if (through < 0.03) {
				break;
			}
		}
		t += stride;
	}
	ALBEDO = sum;
	ALPHA = 1.0 - through;
}
