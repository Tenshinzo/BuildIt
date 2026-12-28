// Buntes Licht: Sonnenstrahlen, die durch das Fenster fallen, nehmen die Farbe des Glases an.
// Maße des Fensters wie in scripts/plan.gd (WINDOW_*).
global uniform vec3 sun_dir;            // zeigt zur Sonne
global uniform vec2 glass_on;           // linke und rechte Scheibe, 0 bis 1
global uniform sampler2D glass_tex : source_color, filter_linear_mipmap, repeat_enable;

const float WIN_Z = -2.9;
const float WIN_HALF = 0.78;
const float WIN_Y0 = 1.17;
const float WIN_Y1 = 2.93;

vec2 glass_uv(vec2 q) {   // q: x und y in der Fensterebene
	float cell = q.x < 0.0 ? 1.0 : 3.0;
	float u = fract(q.x / WIN_HALF);
	return vec2((cell + u) * 0.25, 1.0 - (q.y - WIN_Y0) / (WIN_Y1 - WIN_Y0) * 0.80);
}

vec3 sun_tint(vec3 p) {
	if (sun_dir.z > -0.02 || p.z < WIN_Z) return vec3(1.0);
	float t = (WIN_Z - p.z) / sun_dir.z;
	vec3 h = p + sun_dir * t;
	if (abs(h.x) > WIN_HALF || h.y < WIN_Y0 || h.y > WIN_Y1) return vec3(1.0);
	float on = h.x < 0.0 ? glass_on.x : glass_on.y;
	vec3 c = textureLod(glass_tex, glass_uv(h.xy), 2.0 + t * 0.12).rgb;
	c = max(mix(vec3(dot(c, vec3(0.33))), c, 1.4), vec3(0.0)) * 2.6;
	return mix(vec3(1.0), c, on);
}
