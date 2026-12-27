shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft clouds of coloured light in the rings. Each one turns to face you, but always stays upright.
#include "res://shaders/moon_light.gdshaderinc"
uniform float strength = 1.0;
uniform vec3 mood_col = vec3(1.0);  // the colour this mood leans to, and how far
uniform float mood = 0.0;
uniform float drift = 0.0;
varying flat vec4 who;
varying flat float near_k;
varying flat float outer;

void vertex() {
	who = INSTANCE_CUSTOM;
	outer = step(0.99, who.a);
	vec3 mid = MODEL_MATRIX[3].xyz;
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 to = CAMERA_POSITION_WORLD - mid;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001, 0.0, 0.0));
	// seen from high above it leans back, so it never looks like a card standing on edge
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), normalize(cross(normalize(to), side)), 0.75));
	vec3 p = mid + side * VERTEX.x * wide + up * VERTEX.y * tall;
	near_k = smoothstep(14.0, 60.0, length(to));  // you fly through it, not into it
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	if (d > 1.0) {
		discard;
	}
	float s = fract(who.a) * 57.0;
	vec2 p = UV * vec2(2.6, 1.7) + s;
	vec2 bend = vec2(noise2(p * 1.3 + drift), noise2(p * 1.3 + 19.0 - drift)) - 0.5;
	p += bend * 0.9;
	float c = noise2(p * 1.6) * 0.52 + noise2(p * 3.4 + 4.0) * 0.28 + noise2(p * 7.3 + 9.0) * 0.14 + noise2(p * 15.0) * 0.06;
	float body = smoothstep(0.26, 0.86, c) * pow(max(1.0 - d, 0.0), 1.6);
	vec3 col = who.rgb * who.rgb;
	// some clouds take on the colour of the mood and the others keep their own, so they never mix to grey
	float pick = fract(who.a * 41.3);
	col = mix(mood_col * (0.75 + 0.5 * fract(who.a * 5.0)), col, smoothstep(mood * 1.25 - 0.2, mood * 1.25 + 0.05, pick));
	// darker, bluer hollows, and a paler heart
	col = mix(col, vec3(0.044, 0.018, 0.107), 0.45 * (1.0 - c));
	col += vec3(0.25) * smoothstep(0.62, 0.85, c) * body;
	float a = mix(0.20, 0.27, outer);
	ALBEDO = min(col * body * a * strength * near_k * mix(0.55, 1.0, glow_scale), vec3(0.35));
}
