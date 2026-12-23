shader_type sky;

uniform vec3 zenith : source_color = vec3(0.16, 0.24, 0.43);
uniform vec3 mid : source_color = vec3(0.45, 0.42, 0.55);
uniform vec3 horizon : source_color = vec3(0.96, 0.70, 0.42);
uniform vec3 sun_col : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.72, 0.55);
uniform vec3 cloud_dark : source_color = vec3(0.35, 0.30, 0.40);
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform float cover = 0.4;
uniform float stars = 0.0;
uniform float flash = 0.0;
uniform float clock = 0.0;
uniform float sun_glow = 1.0;
uniform float water_dim = 0.8;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	bool below = d.y < 0.0;
	d.y = abs(d.y);
	float h = d.y;
	vec3 sdir = normalize(sun_dir);
	float sd = max(dot(d, sdir), 0.0);
	// broad warm band hugging the horizon on the sun side
	float side = max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(0.0001)), normalize(vec3(sdir.x, 0.0, sdir.z) + vec3(0.0001))), 0.0);
	vec3 hor = mix(mix(horizon, mid, 0.45), horizon, pow(side, 1.5));
	vec3 col = mix(hor, mid, smoothstep(0.0, 0.22, h));
	col = mix(col, zenith, smoothstep(0.15, 0.85, h));
	col += sun_col * (pow(sd, 5.0) * 0.35 + pow(sd, 32.0) * 0.55) * sun_glow * (1.0 - smoothstep(0.0, 0.6, h) * 0.6);

	float c = 0.0;
	if (!AT_CUBEMAP_PASS) {
		vec2 uv = d.xz / (h + 0.06) * 0.55 + vec2(clock * 0.004, clock * 0.0015);
		float n = fbm(uv);
		float n2 = fbm(uv * 2.7 + vec2(3.1, 0.7));
		float lo = 1.0 - cover;
		c = smoothstep(lo - 0.12, lo + 0.22, n * 0.8 + n2 * 0.3);
		c *= smoothstep(0.0, 0.09, h);
		float edge = clamp((n - lo) * 3.0, 0.0, 1.0);
		float lit = clamp(pow(sd, 2.5) * 1.6 + (1.0 - edge) * 0.35, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit, lit);
		cc += sun_col * pow(sd, 12.0) * (1.0 - edge) * 0.9 * sun_glow;
		col = mix(col, cc, c * 0.95);
	}
	float disc = smoothstep(0.99955, 0.99975, dot(d, sdir));
	col += sun_col * disc * 5.0 * (1.0 - c * 0.85) * sun_glow * smoothstep(-0.01, 0.01, sdir.y);

	if (stars > 0.0) {
		vec3 q = floor(d * 380.0);
		float s = hash3(q);
		float tw = 0.6 + 0.4 * sin(clock * 2.0 + s * 80.0);
		col += vec3(0.9, 0.92, 1.0) * step(0.9975, s) * stars * smoothstep(0.04, 0.35, h) * tw * (1.0 - c);
	}
	col += flash * vec3(0.55, 0.6, 0.75) * (0.4 + c);
	if (below) {
		col *= water_dim;
	}
	COLOR = col;
}
