shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The finest dust of all, lying in a thin flat veil, with fine grooves like the rings of Saturn.
// Seen edge on it is gone, so there is never a line across your eyes.
#include "res://shaders/moon_light.gdshaderinc"
#include "res://shaders/moon_wake.gdshaderinc"
uniform float strength = 1.0;
uniform vec3 mood_col = vec3(1.0);
uniform float mood = 0.0;
uniform vec4 ripples[4];  // where somebody came through, and when
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float r = length(at.xz);
	float a = atan(at.z, at.x);
	vec3 to = CAMERA_POSITION_WORLD - at;
	float dist = length(to);
	float open = smoothstep(0.04, 0.42, abs(to.y) / dist);
	float w = fwidth(r);
	float grooves = noise2(vec2(r * 0.42, 3.0)) * 0.5 + noise2(vec2(r * 1.15, 7.0)) * 0.32 * (1.0 - smoothstep(0.3, 1.2, w)) + noise2(vec2(r * 3.1, 11.0)) * 0.24 * (1.0 - smoothstep(0.1, 0.5, w));
	float ice = smoothstep(150.0, 163.0, r) * (1.0 - smoothstep(184.0, 192.0, r));
	float stone = smoothstep(192.0, 200.0, r) * (1.0 - smoothstep(218.0, 225.0, r));
	float dust = smoothstep(224.0, 232.0, r) * (1.0 - smoothstep(240.0, 274.0, r));
	float arcs = 0.72 + 0.28 * noise2(vec2(cos(a), sin(a)) * 5.0 + r * 0.02);
	vec3 col = vec3(0.24, 0.60, 0.95) * ice + vec3(0.78, 0.46, 0.30) * stone * 0.62;
	float t = fract(a / TAU * 2.0 + 0.1 * sin(a * 2.0)) * 3.0;
	vec3 pink = vec3(0.85, 0.16, 0.42);
	vec3 teal = vec3(0.05, 0.62, 0.50);
	vec3 gold = vec3(0.90, 0.46, 0.10);
	vec3 veil = t < 1.0 ? mix(pink, teal, smoothstep(0.2, 0.9, t)) : (t < 2.0 ? mix(teal, gold, smoothstep(0.2, 0.9, t - 1.0)) : mix(gold, pink, smoothstep(0.2, 0.9, t - 2.0)));
	veil = mix(veil, mood_col * 0.9, mood);
	col += veil * dust * 0.8;
	col = mix(col, veil, 0.22 * (ice + stone));
	// grains that catch the sun
	vec2 lay = vec2(r * 1.6, a * 330.0);
	vec2 in_cell = fract(lay) - 0.5;
	float grain = step(0.90, hash12(floor(lay))) * smoothstep(0.32, 0.1, length(in_cell)) * (1.0 - smoothstep(0.25, 0.9, w));
	vec3 light = sun_light * 0.62 + earth_light * 0.8;
	col *= light * 0.6 + vec3(0.55);
	col *= smoothstep(0.06, 0.95, grooves * arcs) * (1.0 + grain * 1.6);
	col += wake_on(at, clock) * 0.10 * (ice + stone * 0.4);
	for (int i = 0; i < 4; i++) {
		float age = clock - ripples[i].w;
		if (age > 0.0 && age < 4.0) {
			float d = distance(at.xz, ripples[i].xz);
			col += vec3(0.55, 0.85, 1.0) * exp(-pow((d - age * 11.0 - 1.0) / (1.0 + age), 2.0)) * (1.0 - age / 4.0) * 1.5;
		}
	}
	col += star_on(at, vec3(0.0, sign(to.y), 0.0)) * 0.12 * (ice + stone + dust);
	ALBEDO = min(col * 0.27 * open * mix(0.16, 1.0, smoothstep(30.0, 150.0, dist)) * smoothstep(4.0, 24.0, dist) * strength * mix(0.6, 1.0, glow_scale), vec3(0.4));
}
