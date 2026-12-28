shader_type sky;
// Deep space over the ringed moon: no clouds, no haze, no horizon. Many fine stars, the river of
// the Milky Way, and a small far sun. Nothing here turns and nothing blinks.
uniform vec3 zenith : source_color = vec3(0.012, 0.020, 0.063);
uniform vec3 mid : source_color = vec3(0.027, 0.043, 0.118);
uniform vec3 nadir : source_color = vec3(0.016, 0.027, 0.078);
uniform vec3 sun_dir = vec3(0.840, 0.309, -0.446);
uniform vec3 sun_col : source_color = vec3(1.0, 0.976, 0.922);
uniform vec3 tint = vec3(0.0);  // a breath of the mood's own colour low in the sky
uniform float stars = 1.0;
uniform float river = 0.22;
uniform float clock = 0.0;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	return noise3(p) * 0.5 + noise3(p * 2.07 + 3.1) * 0.27 + noise3(p * 4.3 + 7.7) * 0.15 + noise3(p * 9.1 + 1.3) * 0.08;
}
// Round points of light in a grid of little boxes on the sky, each somewhere in its own box.
vec3 star_layer(vec3 d, float grid, float few, float size) {
	vec3 q = d * grid;
	vec3 i = floor(q);
	float s = hash3(i);
	if (s < few) {
		return vec3(0.0);
	}
	vec3 c = i + 0.3 + 0.4 * vec3(hash3(i + 5.0), hash3(i + 11.0), hash3(i + 19.0));
	float off = length(cross(c, d)) / size;
	float bright = 0.25 + 1.0 * pow(hash3(i + 29.0), 4.0);
	float breathe = sin(clock * 0.28 + s * 6000.0) * 0.12 + 0.88;
	float k = hash3(i + 43.0);
	vec3 col = k < 0.55 ? vec3(0.62, 0.80, 1.0) : (k < 0.85 ? vec3(1.0, 0.90, 0.68) : vec3(1.0, 0.70, 0.86));
	return col * exp(-off * off * 2.2) * bright * breathe;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = d.y > 0.0 ? mix(mid, zenith, smoothstep(0.0, 0.7, d.y)) : mix(mid, nadir, smoothstep(0.0, 0.7, -d.y));
	col += tint * exp(-abs(d.y) * 4.5);
	// the river of stars, leaning across the sky
	vec3 pole = normalize(vec3(0.38, 0.88, 0.28));
	float off = dot(d, pole);
	float band = exp(-off * off * 26.0);
	float cloud = 0.0;
	if (!AT_CUBEMAP_PASS && band > 0.02) {
		float a = fbm(d * 4.2);
		float b = fbm(d * 7.5 + 13.0);
		cloud = band * smoothstep(0.30, 0.72, a);
		float lane = smoothstep(0.42, 0.62, fbm(d * 5.1 + 31.0)) * exp(-pow(off * 9.0 + (a - 0.5) * 2.0, 2.0));
		vec3 dust = mix(vec3(0.010, 0.018, 0.069), vec3(0.044, 0.014, 0.069), smoothstep(0.35, 0.65, b));
		dust = mix(dust, vec3(0.008, 0.036, 0.055), smoothstep(0.5, 0.75, a) * 0.5);
		col += dust * cloud * (1.0 - lane * 0.75) * river * 6.5;
		// the haze of stars too far to tell apart
		col += vec3(0.75, 0.82, 1.0) * cloud * (1.0 - lane) * river * 0.11;
	}
	if (!AT_CUBEMAP_PASS) {
		vec3 points = star_layer(d, 210.0, 0.972, 0.11) * 0.55;
		points += star_layer(d.zxy, 120.0, 0.984, 0.095) * 1.1;
		points += star_layer(d.yzx, 46.0, 0.989, 0.055) * 2.2;
		points += star_layer(d.yxz, 330.0, 0.95 - 0.12 * band, 0.16) * (0.28 + 0.8 * cloud);
		// The second veil comes into view as the observer crosses the
		// equator. Stars stay fixed in space even during a vertical climb.
		float veil_strength = smoothstep(0.0, 0.65, -normalize(POSITION - vec3(0.0, -142.0, 0.0)).y);
		if (veil_strength > 0.0) {
			col *= mix(vec3(1.0), vec3(0.66, 0.62, 0.83), veil_strength);
			points += star_layer(d.xzy, 245.0, 0.958, 0.13) * (0.52 * veil_strength);
		}
		col += points * stars;
	}
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	float disc = smoothstep(cos(0.021), cos(0.016), sd);
	col += sun_col * (disc * 6.0 + pow(sd, 2200.0) * 1.2 + pow(sd, 220.0) * 0.22 + pow(sd, 24.0) * 0.035);
	COLOR = col;
}
