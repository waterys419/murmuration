shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Silk curtains of light round the outside of the rings, in slow, soft rays.
#include "res://shaders/moon_light.gdshaderinc"
uniform float strength = 0.75;
uniform float drift = 0.0;
varying vec3 tint;
varying flat float seed;

void vertex() {
	tint = COLOR.rgb * COLOR.rgb;
	seed = COLOR.a * 6.0;
	vec3 d = normalize(vec3(VERTEX.x, 0.0, VERTEX.z));
	VERTEX += d * sin(UV.x * 11.0 + drift * 1.4 + seed * 2.0) * 3.0 * (0.3 + UV.y);
}
void fragment() {
	float u = UV.x * 30.0 + seed * 13.0;
	float h = clamp(UV.y, 0.0, 1.0);
	float rays = noise2(vec2(u * 2.2 + drift, seed)) * 0.6 + noise2(vec2(u * 6.5 - drift * 0.7, seed + 3.0)) * 0.4;
	float curtain = noise2(vec2(u * 0.33 - drift * 0.35, seed + 9.0));
	float low = smoothstep(0.0, 0.10, h);
	float fall = pow(1.0 - h, 1.25 + 1.2 * (1.0 - rays));
	float ends = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float k = low * fall * (0.25 + 0.95 * rays * rays) * smoothstep(0.18, 0.75, curtain) * ends;
	vec3 col = tint * k + vec3(0.5, 0.8, 0.75) * k * exp(-h * 9.0) * 0.25;
	ALBEDO = min(col * strength * 0.85 * mix(0.45, 1.0, glow_scale), vec3(0.65));
}
