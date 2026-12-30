// What every piece of the film set shares: the film clock, when each cell caught fire, where the
// moving parts are, how the wind has blown, and the light of the fire, seen from above.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D movers : filter_nearest, repeat_disable;
uniform sampler2D glow_map : filter_linear, repeat_disable;
uniform float now = 0.0;  // the clock of the night
uniform float flick = 0.0;  // the clock of the flames themselves
uniform vec4 drift[24];  // how far the air has moved since half a second ago, a second ago, ...
uniform float quiet = 0.0;  // less motion
uniform float rush = 0.0;  // you go fast: what you pass close by is painted softer, so that nothing flickers
uniform float hush = 0.0;  // the Phoenix is near: the flames lie down and only the ashes glow
const float MEND = 2.4;  // seconds for her light to go over one piece; see lot_fire.gd
uniform vec3 me = vec3(0.0, -900.0, 0.0);
const float SPAN = 512.0;  // metres of ground in the light map

// 0: caught, put out, seconds it burns, kind   1: where it started, how fast it walks
// 2: mover, colour, size, how long it burns altogether   3: where her light reached it, and when
vec4 cell(int id, int part) {
	return texelFetch(cells, ivec2((id % 64) * 4 + part, id / 64), 0);
}
// how far the light has gone over a place on it: 0 burned, 1 as if it had never burned
float mended(vec4 d, vec3 p) {
	return smoothstep(0.0, MEND, now - d.w - distance(p, d.xyz) * 0.10);
}
vec3 moved(int m, vec3 p) {
	vec4 q = vec4(p, 1.0);
	return vec3(dot(texelFetch(movers, ivec2(0, m), 0), q), dot(texelFetch(movers, ivec2(1, m), 0), q), dot(texelFetch(movers, ivec2(2, m), 0), q));
}
vec3 turned(int m, vec3 p) {
	return vec3(dot(texelFetch(movers, ivec2(0, m), 0).xyz, p), dot(texelFetch(movers, ivec2(1, m), 0).xyz, p), dot(texelFetch(movers, ivec2(2, m), 0).xyz, p));
}
// how far the wind has carried something that was let go age seconds ago
vec3 carried(float age) {
	float f = clamp(age * 2.0, 0.0, 22.99);
	int i = int(f);
	return mix(drift[i].xyz, drift[i + 1].xyz, fract(f));
}
// how strongly a cell burns, from the moment it caught
float burning(vec4 a, float life, float t) {
	float age = t - a.x;
	if (age < 0.0 || t > a.y || age > life) { return 0.0; }
	return min(age / min(0.25 * life, 1.6) + 0.15, 1.0) * clamp((life - age) / (life * 0.4), 0.0, 1.0);
}
// colours for the paint cans and the fireworks
vec3 fire_tint(float k) {
	if (k < 0.5) { return vec3(1.0, 0.42, 0.10); }
	if (k < 1.5) { return vec3(0.16, 1.0, 0.36); }
	if (k < 2.5) { return vec3(0.14, 0.42, 1.0); }
	if (k < 3.5) { return vec3(0.66, 0.20, 1.0); }
	return vec3(0.62, 0.80, 1.0);  // film: blue-white
}
// the picture of the light has three fields side by side: colour, how high it burns, soot
vec4 glow_at(vec2 uv) {
	uv = clamp(uv, vec2(0.006), vec2(0.994));
	vec3 g = texture(glow_map, vec2(uv.x / 3.0, uv.y)).rgb;
	return vec4(g, texture(glow_map, vec2((uv.x + 1.0) / 3.0, uv.y)).r * 32.0);
}
float soot_at(vec2 uv) {
	uv = clamp(uv, vec2(0.006), vec2(0.994));
	return clamp(texture(glow_map, vec2((uv.x + 2.0) / 3.0, uv.y)).r, 0.0, 1.0);
}
// The light of all fires at a place, on a face that looks along n. The map is made from above: its
// colour is the light, its last number the light times how high it burns.
vec3 fire_light(vec3 p, vec3 n) {
	vec2 at = p.xz / SPAN + 0.5;
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float d = k == 0 ? 1.5 : (k == 1 ? 7.0 : 17.0);
		vec4 g = glow_at(at + n.xz * d / SPAN);
		float lum = max(max(g.r, g.g), g.b);
		float high = g.a / max(lum, 0.0001);
		float up = p.y - high;
		float fall = 1.0 / (1.0 + up * up * (k == 2 ? 0.0022 : 0.006));
		// what lies under a fire is lit from above, what stands over it from below
		float face = 0.55 + 0.45 * length(n.xz) - 0.35 * n.y * clamp(up / 8.0, -1.0, 1.0);
		sum += g.rgb * fall * face * (k == 0 ? 0.40 : (k == 1 ? 0.36 : 0.24));
	}
	// a very big fire is not white: the light bends off
	float most = max(max(sum.r, sum.g), sum.b);
	return sum * 1.5 / (1.0 + most * 0.55);
}
