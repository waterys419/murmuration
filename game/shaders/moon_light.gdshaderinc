// The light of the ringed moon, shared by its ground, its rocks, its crystals and the wrecks:
// a far white sun, blue light from the Earth, and a warm star that flies past.
uniform vec3 sun_dir = vec3(0.840, 0.309, -0.446);
uniform vec3 sun_light = vec3(1.0, 0.95, 0.88);
uniform vec3 earth_light = vec3(0.022, 0.062, 0.145);
uniform vec3 space_light = vec3(0.010, 0.012, 0.022);
uniform vec3 star_pos = vec3(0.0, -1000.0, 0.0);
uniform float star_energy = 0.0;
uniform float clock = 0.0;
uniform float glow_scale = 1.0;
const vec3 EARTH_DIR = vec3(0.0, 0.1093, -0.9940);
const vec3 STAR_COL = vec3(1.0, 0.78, 0.46);

vec3 srgb(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

// The star you fly lights whatever it passes, up to about sixty five metres away.
vec3 star_on(vec3 p, vec3 n) {
	vec3 to = star_pos - p;
	float d = length(to);
	float reach = 1.0 - smoothstep(0.0, 65.0, d);
	float face = clamp(dot(n, to / max(d, 0.01)) * 0.75 + 0.25, 0.0, 1.0);
	float k = reach * reach * 2.6 / (1.0 + d * d * 0.0035) * face * star_energy;
	return STAR_COL * (k / (1.0 + 0.3 * k));  // close by it gets no harsher
}

vec3 all_light(vec3 p, vec3 n, float sunlit) {
	vec3 l = sun_light * max(dot(n, sun_dir), 0.0) * sunlit;
	l += earth_light * (dot(n, EARTH_DIR) * 0.5 + 0.5);
	l += space_light;
	// Cold reflected light on the underside of the Moon and its loose stones.
	l += vec3(0.042, 0.085, 0.16) * (1.0 - smoothstep(-290.0, -108.0, p.y));
	return l + star_on(p, n);
}

// Anything that comes right up to the camera melts away instead of filling the view.
bool too_close(vec3 p, vec3 eye, vec2 at, float near, float far) {
	return smoothstep(near, far, distance(p, eye)) < hash12(floor(at)) * 0.98 + 0.01;
}
