// Shared by everything in the winter wonderland: noise, the look of snow, and soft storybook light.

float sn_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 sn_hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
// smooth noise, 0 to 1
float sn_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(sn_hash(i), sn_hash(i + vec2(1.0, 0.0)), u.x),
			mix(sn_hash(i + vec2(0.0, 1.0)), sn_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Colours are written the way a painter sees them; light needs them linear.
vec3 sn_lin(vec3 c) { return pow(c, vec3(2.2)); }

// Tiny points that catch the light. The grid grows with distance, so a point never gets smaller than
// the screen can show and nothing crawls. Returns how bright, 0 to 1.
float sn_glints(vec3 wp, vec3 wn, vec3 view, vec3 sun, float dist) {
	if (dist > 170.0) { return 0.0; }  // too far for any of it to show
	float lod = max(log2(dist * 0.2), 0.0);
	float lo = floor(lod);
	vec2 p = abs(wn.y) > 0.55 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy);
	vec3 h = normalize(view + sun);
	float sum = 0.0;
	for (int k = 0; k < 2; k++) {
		float l = lo + float(k);
		float cell = 0.05 * exp2(l);
		vec2 q = p / cell + l * 17.3;
		vec2 id = floor(q);
		vec2 r = sn_hash2(id);
		vec2 r2 = sn_hash2(id + 91.7);
		vec2 off = fract(q) - 0.25 - 0.5 * r;
		float spot = 1.0 - smoothstep(0.03, 0.22, length(off));
		vec3 face = normalize(vec3(r2.x - 0.5, 0.55, r2.y - 0.5) * vec3(1.3, 1.0, 1.3));
		float hit = pow(max(dot(face, h), 0.0), 260.0);
		sum += spot * hit * (k == 0 ? 1.0 - (lod - lo) : lod - lo);
	}
	return sum * (1.0 - smoothstep(60.0, 170.0, dist));
}

// Light that wraps softly round a shape, the way it does on snow and painted wood.
float sn_wrap(float ndl, float w) { return clamp((ndl + w) / ((1.0 + w) * (1.0 + w * 0.5)), 0.0, 1.0); }
