shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Far ranges: lit by the low sun, then washed toward the sky with distance so each range sits paler and bluer.

uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.5);
uniform vec3 sky_col : source_color = vec3(0.5, 0.5, 0.6);
uniform vec3 haze_col : source_color = vec3(0.8, 0.7, 0.7);
uniform float haze = 0.0026;
uniform float light = 1.0;
uniform float night;
uniform float snow;
uniform float flash;

varying vec3 mpos;
varying vec3 mnorm;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.91, 78.23))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	mpos = VERTEX;
	mnorm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float layer = UV.x;
	float h = clamp(mpos.y / max(UV.y, 1.0), 0.0, 1.0);
	vec3 n = normalize(mnorm);
	vec3 rock = COLOR.rgb;
	// streaks of rock and old snow down the gullies; the noise leans with height so it never smears straight down
	vec2 q = vec2(mpos.x + mpos.y * 0.7, mpos.z - mpos.y * 0.5);
	float grain = vnoise(q * 0.012) * 0.7 + vnoise(q * 0.035) * 0.3;
	rock *= 0.85 + 0.3 * grain;
	// the two far ranges keep snow up high and in the gullies; steep cliffs stay bare; fresh snow brings the line down
	float line = mix(layer > 2.5 ? 0.6 : 0.78, 0.32, snow) - (grain - 0.5) * 0.3;
	float caps = smoothstep(line, line + 0.05, h + n.y * 0.1 - (1.0 - n.y) * 0.18);
	caps *= step(1.5, layer) + snow * step(layer, 1.5) * smoothstep(0.3, 0.7, n.y) * (layer < 0.5 ? 0.35 : 1.0);
	vec3 alb = mix(rock, vec3(0.86, 0.88, 0.95), caps);
	vec3 sd = normalize(sun_dir);
	float diff = max(dot(n, sd), 0.0);
	float wrap = max(dot(n, sd) * 0.5 + 0.5, 0.0);
	vec3 col = alb * (sky_col * (0.45 + 0.35 * n.y) + sun_col * (diff * 1.15 + wrap * 0.12) * light);
	// alpenglow: lit snow glows warm in the last light
	col += sun_col * caps * diff * light * 0.2;
	col += vec3(0.05, 0.06, 0.09) * caps * night;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float a = 1.0 - exp(-dist * haze * 0.3);
	a += (1.0 - smoothstep(0.0, 0.5, h)) * 0.16 * (1.0 + layer * 0.3);
	col = mix(col, haze_col, clamp(a, 0.0, 0.96));
	col += flash * vec3(0.5, 0.58, 0.8) * (0.12 + 0.1 * layer);
	ALBEDO = col;
}
