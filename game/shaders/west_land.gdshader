shader_type spatial;
// The dirt of main street with ruts and hoof marks, running out into dry prairie.
#include "res://shaders/snow_fx.gdshaderinc"
#include "res://shaders/west_space.gdshaderinc"
uniform float street_half = 9.0;
uniform float street_near = 60.0;
uniform float street_far = -150.0;
varying vec3 wpos;
void vertex() { wpos = in_town((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); }
float town(vec2 p) {
	float w = 0.5 * (sn_noise(p * 0.11) - 0.5) * 9.0;
	float a = 1.0 - smoothstep(street_half + 6.0, street_half + 19.0, abs(p.x) + w);
	float b = smoothstep(street_far - 20.0, street_far, p.y) * (1.0 - smoothstep(street_near, street_near + 60.0, p.y));
	float road = 1.0 - smoothstep(4.0, 8.0, abs(p.x + sin(p.y * 0.012) * 6.0) + w * 0.4);
	return max(a * b, road);
}
float ruts(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < 5; i++) {
		float c = -5.6 + float(i) * 2.7 + (sn_noise(vec2(p.y * 0.045 + float(i) * 9.0, float(i))) - 0.5) * 3.2;
		for (int s = -1; s <= 1; s += 2) {
			float d = abs(p.x - c - float(s) * 0.72);
			h -= (1.0 - smoothstep(0.03, 0.17, d)) * 0.034 - (1.0 - smoothstep(0.0, 0.11, abs(d - 0.21))) * 0.014;
		}
	}
	return h;
}
float hooves(vec2 p) {
	vec2 g = p * vec2(1.35, 1.1);
	vec2 id = floor(g);
	vec2 o = (sn_hash2(id) - 0.5) * 0.55 + 0.5;
	vec2 q = (g - id - o) / vec2(1.35, 1.1);
	float keep = step(0.42, sn_hash(id + 3.0));
	float r = length(q * vec2(1.0, 0.85));
	return keep * (-(1.0 - smoothstep(0.03, 0.095, r)) * 0.016 + (1.0 - smoothstep(0.0, 0.05, abs(r - 0.115))) * 0.003);
}
float height(vec2 p, float t) {
	float n = sn_noise(p * 1.7) * 0.05 + sn_noise(p * 6.0) * 0.02 + sn_noise(p * 34.0) * 0.004;
	return n + (ruts(p) + hooves(p)) * t;
}
void fragment() {
	vec2 p = wpos.xz;
	float dist = length(wpos - in_town(CAMERA_POSITION_WORLD));
	float t = town(p);
	float near = 1.0 - smoothstep(25.0, 75.0, dist);
	float h = height(p, t);
	vec3 dirt = mix(vec3(0.33, 0.215, 0.125), vec3(0.47, 0.33, 0.205), sn_noise(p * 0.23) * 0.6 + sn_noise(p * 1.9) * 0.4);
	dirt *= 0.86 + 0.24 * sn_noise(p * 9.0);
	// small stones and crumbs, near only
	float crumb = smoothstep(0.74, 0.86, sn_noise(p * 34.0)) * (0.4 + 0.6 * sn_noise(p * 2.3));
	dirt *= 1.0 - crumb * 0.28 * near;
	dirt *= 1.0 + clamp((h - 0.035) * 6.0, -0.35, 0.2) * near;
	// bits of straw lying every way, not all along one line
	float straw = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = 0.4 + float(i) * 1.1;
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p + float(i) * 13.7;
		straw = max(straw, smoothstep(0.80, 0.9, sn_noise(q * vec2(6.0, 52.0))));
	}
	straw *= smoothstep(0.52, 0.8, sn_noise(p * 0.4 + 7.0)) * near;
	dirt = mix(dirt, vec3(0.6, 0.45, 0.2), straw * 0.35);
	vec3 grass = mix(vec3(0.36, 0.25, 0.10), vec3(0.52, 0.385, 0.165), sn_noise(p * 0.05) * 0.5 + sn_noise(p * 0.7) * 0.5);
	// desert between the grass: red sand in wide drifts, more of it the further out
	float out_ = smoothstep(30.0, 150.0, length((p - vec2(0.0, -62.0)) * vec2(1.0, 0.8)));
	float bare = smoothstep(0.62 - 0.30 * out_, 0.86 - 0.24 * out_, sn_noise(p * 0.028 + 4.0) * 0.65 + sn_noise(p * 0.16) * 0.35);
	vec3 sand = mix(vec3(0.50, 0.285, 0.145), vec3(0.60, 0.385, 0.215), sn_noise(p * 0.09 + 2.0));
	sand *= 0.9 + 0.16 * sn_noise(vec2(p.x * 0.8 + sn_noise(p * 0.2) * 5.0, p.y * 3.0)) * near;  // ripples
	grass = mix(grass, sand, bare * 0.85);
	grass *= 0.8 + 0.35 * sn_noise(p * vec2(4.0, 4.0));
	ALBEDO = mix(grass, dirt, clamp(t, 0.0, 1.0));
	ROUGHNESS = 0.97;
	SPECULAR = 0.08;
	float e = 0.03;
	vec2 g = (vec2(height(p + vec2(e, 0.0), t), height(p + vec2(0.0, e), t)) - h) / e;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	n = normalize(n - vec3(g.x, 0.0, g.y) * near * 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
