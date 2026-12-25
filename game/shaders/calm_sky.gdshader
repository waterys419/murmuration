shader_type sky;
// The sky of the three calm places: the same soft gradient and clouds as the others,
// plus a big soft moon, gentle stars and slow northern lights.

uniform vec3 zenith : source_color = vec3(0.16, 0.24, 0.43);
uniform vec3 mid : source_color = vec3(0.45, 0.42, 0.55);
uniform vec3 horizon : source_color = vec3(0.96, 0.70, 0.42);
uniform vec3 sun_col : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.72, 0.55);
uniform vec3 cloud_dark : source_color = vec3(0.35, 0.30, 0.40);
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform float cover = 0.4;
uniform float stars = 0.0;
uniform float clock = 0.0;
uniform float sun_glow = 1.0;
uniform float water_dim = 0.8;
uniform float sun_size = 1.0;
// the moon
uniform vec3 moon_dir = vec3(0.3, 0.45, -0.85);
uniform float moon = 0.0;
uniform vec3 moon_col : source_color = vec3(1.0, 0.95, 0.84);
// northern lights: how bright, where they lean, and their own slow clock
uniform float aurora = 0.0;
uniform float aurora_lean = 0.0;
uniform float aurora_time = 0.0;
uniform float aurora_violet = 0.0;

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

// noise read round a circle, so the sky has no seam anywhere
float ring_noise(float a, float scale, float off) {
	return vnoise(vec2(cos(a), sin(a)) * scale + vec2(off, off * 1.7));
}

vec3 northern_lights(vec3 d, float h) {
	// mostly over the north, fading out toward the south
	float north = smoothstep(-0.35, 0.55, -d.z);
	if (north <= 0.0 || h < 0.0) {
		return vec3(0.0);
	}
	float phi = atan(d.x, -d.z);
	float t = aurora_time;
	vec3 acc = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float drift = t * 0.012;
		float base = 0.1 + 0.09 * fk + 0.05 * sin(phi * 2.0 + fk * 1.9 + t * 0.05) + 0.07 * ring_noise(phi + drift, 1.6, fk * 5.3);
		float above = h - base;
		if (above < -0.08) {
			continue;
		}
		float rise = smoothstep(-0.08, 0.05, above);
		float fall = exp(-max(above, 0.0) * (4.0 + fk * 1.5));
		// the curtains lean a little with the flock: the rays tilt as they rise
		float skew = phi + aurora_lean * above * 1.6;
		float rays = 0.5 + 0.5 * ring_noise(skew + t * 0.004, 26.0, fk * 3.1);
		rays *= 0.55 + 0.45 * ring_noise(skew - t * 0.003, 7.0, fk * 8.7);
		// curtains come and go along the sky
		float here = smoothstep(0.3, 0.85, ring_noise(phi + t * 0.006 + fk, 1.4, fk * 2.0 + 11.0));
		vec3 c = mix(vec3(0.12, 0.95, 0.5), vec3(0.5, 0.3, 0.85), smoothstep(0.02, 0.32, above));
		c = mix(c, vec3(0.55, 0.3, 0.9), aurora_violet * 0.6 * (1.0 - smoothstep(0.0, 0.1, above) * 0.4));
		c = mix(c, vec3(0.2, 0.85, 0.75), 0.25 * fk);
		acc += c * rise * fall * rays * here * (1.0 - fk * 0.25);
	}
	return acc * north * 0.32;
}

void sky() {
	vec3 d = EYEDIR;
	bool below = d.y < 0.0;
	d.y = abs(d.y);
	float h = d.y;
	vec3 sdir = normalize(sun_dir);
	float sd = max(dot(d, sdir), 0.0);
	float side = max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(0.0001)), normalize(vec3(sdir.x, 0.0, sdir.z) + vec3(0.0001))), 0.0);
	vec3 hor = mix(mix(horizon, mid, 0.45), horizon, pow(side, 1.5));
	vec3 col = mix(hor, mid, smoothstep(0.0, 0.22, h));
	col = mix(col, zenith, smoothstep(0.15, 0.85, h));
	col += sun_col * (pow(sd, 5.0) * 0.35 + pow(sd, 32.0) * 0.55) * sun_glow * (1.0 - smoothstep(0.0, 0.6, h) * 0.6);

	vec3 mdir = normalize(moon_dir);
	float md = max(dot(d, mdir), 0.0);
	// moonlight lifts the sky around it
	col += moon_col * moon * (pow(md, 90.0) * 0.14 + pow(md, 12.0) * 0.03);

	float c = 0.0;
	if (!AT_CUBEMAP_PASS) {
		vec2 uv = d.xz / (h + 0.06) * 0.55 + vec2(clock * 0.003, clock * 0.001);
		float n = fbm(uv);
		float n2 = fbm(uv * 2.7 + vec2(3.1, 0.7));
		float lo = 1.0 - cover;
		c = smoothstep(lo - 0.12, lo + 0.22, n * 0.8 + n2 * 0.3);
		c *= smoothstep(0.0, 0.09, h);
		float edge = clamp((n - lo) * 3.0, 0.0, 1.0);
		float lit = clamp(pow(sd, 2.5) * 1.6 + (1.0 - edge) * 0.35, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit, lit);
		cc += sun_col * pow(sd, 12.0) * (1.0 - edge) * 0.9 * sun_glow;
		cc += moon_col * moon * pow(md, 14.0) * (1.0 - edge) * 0.35;
		col = mix(col, cc, c * 0.9);
	}
	if (stars > 0.0) {
		vec3 q = floor(d * 900.0);
		float s = hash3(q);
		// a slow, faint shimmer, never a blink
		float tw = 0.85 + 0.15 * sin(clock * 0.35 + s * 80.0);
		float bright = step(0.9991, s) * (0.35 + 0.9 * pow(hash3(q + 7.0), 3.0));
		col += vec3(0.88, 0.91, 1.0) * bright * stars * smoothstep(0.04, 0.35, h) * tw * (1.0 - c) * (1.0 - smoothstep(0.996, 0.9995, md) * moon);
	}
	if (aurora > 0.0) {
		col += northern_lights(d, h) * aurora * (1.0 - c * 0.6);
	}
	// a large, soft sun low on the horizon
	float disc = smoothstep(cos(0.0175 * sun_size), cos(0.0135 * sun_size), dot(d, sdir));
	col += sun_col * disc * 3.2 * (1.0 - c * 0.85) * sun_glow * smoothstep(-0.01, 0.01, sdir.y);
	if (moon > 0.0) {
		float r = 0.04;
		float edge_k = smoothstep(cos(r), cos(r * 0.9), dot(d, mdir));
		if (edge_k > 0.0) {
			// faint grey seas on the face of the moon
			vec3 ax = normalize(cross(mdir, vec3(0.0, 1.0, 0.0)));
			vec3 ay = cross(ax, mdir);
			vec2 face = vec2(dot(d, ax), dot(d, ay)) / r;
			float seas = smoothstep(0.45, 0.75, fbm(face * 2.2 + vec2(4.0, 1.0)));
			vec3 disc_col = moon_col * mix(1.15, 0.8, seas) * (1.0 - 0.18 * dot(face, face));
			col = mix(col, disc_col * moon * 1.6, edge_k * (1.0 - c * 0.7));
		}
	}
	if (below) {
		col *= water_dim;
	}
	COLOR = col;
}
