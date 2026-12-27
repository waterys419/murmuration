shader_type spatial;
render_mode unshaded, fog_disabled;
// The star you fly: a small warm ball of light whose surface slowly churns.
uniform float clock = 0.0;
uniform float flare = 0.0;
uniform float glow_scale = 1.0;
varying vec3 own;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	own = normalize(VERTEX);
	VERTEX *= 1.0 + 0.10 * flare;
}
void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 q = own * 3.4 + vec3(0.0, clock * 0.16, 0.0);
	float n = noise3(q + noise3(q * 1.7 + 5.0) * 1.4) * 0.65 + noise3(q * 3.1 - clock * 0.12) * 0.35;
	vec3 heart = vec3(1.0, 0.95, 0.75);
	vec3 gold = vec3(1.0, 0.638, 0.133);
	vec3 edge = vec3(1.0, 0.342, 0.112);
	vec3 col = mix(edge, gold, smoothstep(0.0, 0.45, f));
	col = mix(col, heart, smoothstep(0.35, 0.95, f * (0.72 + 0.5 * n)));
	ALBEDO = col * (1.0 + 0.45 * n + 0.8 * flare) * mix(0.72, 1.15, glow_scale);
}
