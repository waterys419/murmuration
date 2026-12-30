shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// The small flames that blow off the feathers of a bird of fire.
#include "res://shaders/snow_fx.gdshaderinc"
#include "res://shaders/lot_bird.gdshaderinc"
uniform vec3 air = vec3(0.0, 1.0, 0.0);  // which way they blow, in metres
varying flat vec4 look;

void vertex() {
	// the points come in already placed in the world, so take them back first
	vec3 at = posed((inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz, CUSTOM0, CUSTOM1, 0.9);
	at = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	float big = length(MODEL_MATRIX[0].xyz);
	float seed = UV2.y;
	float t = clock * mix(1.0, 0.5, quiet) * (0.8 + 0.5 * seed) + seed * 9.0;
	float age = fract(t);
	vec3 dir = air + vec3(sin(seed * 60.0 + clock), 0.6, cos(seed * 41.0 + clock * 1.1)) * big * 0.05;
	at += dir * age * 0.55;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float dist = length(to);
	vec3 along = normalize(dir + vec3(0.0, 0.0001, 0.0));
	vec3 side = normalize(cross(along, to) + vec3(0.00001));
	float w = big * mix(0.050, 0.060, phoenix) * (0.6 + 0.8 * fract(seed * 7.0)) * (1.0 - 0.5 * age);
	float l = max(length(dir) * 0.42, w * 2.2);
	VERTEX = at + side * UV.x * w + along * (UV.y - 0.25) * l;
	float fade = smoothstep(0.0, 0.18, age) * (1.0 - age) * smoothstep(1.5, 5.0, dist);
	look = vec4(seed, age, COLOR.b, fade * form * form);
}
void fragment() {
	float x = UV.x;
	float y = UV.y;
	float n = sn_noise(vec2(x * 1.7 + look.x * 40.0, y * 2.6 - look.y * 3.0 + look.x * 9.0));
	float body = 1.0 - abs(x + (n - 0.5) * 0.9 * y) / mix(0.85, 0.15, y);
	float f = clamp(body, 0.0, 1.0) * smoothstep(0.0, 0.25, y) * smoothstep(1.0, 0.55, y) * smoothstep(0.12, 0.60, n + 0.25);
	vec3 him = mix(vec3(1.0, 0.13, 0.010), vec3(1.0, 0.48, 0.09), f);
	vec3 her = mix(mix(vec3(1.0, 0.34, 0.07), vec3(1.0, 0.66, 0.26), f), mix(vec3(0.95, 0.10, 0.13), vec3(1.0, 0.40, 0.34), f), look.z);
	ALBEDO = mix(him, her, phoenix) * f * look.w * mix(0.95, 0.62, phoenix) * glow;
}
