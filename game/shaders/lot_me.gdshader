shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// You: the first spark. A small bright heart with a soft glow. You can always see it, even through a wall.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float clock = 0.0;
uniform float size = 0.4;
uniform vec3 tint = vec3(1.0, 0.45, 0.12);
uniform float quiet = 0.0;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float s = max(size * 4.2, dist * 0.045);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float t = clock * mix(1.0, 0.5, quiet);
	float a = atan(q.y, q.x);
	float d = length(q);
	float lick = 1.0 + 0.22 * (sn_noise(vec2(a * 1.6 + 7.0, t * 1.9)) - 0.5) + 0.12 * (sn_noise(vec2(a * 4.0, t * 3.1)) - 0.5);
	float r = d / lick;
	float heart = smoothstep(0.17, 0.05, r);
	float body = exp(-r * r * 26.0);
	float halo = exp(-r * 5.2) * smoothstep(1.0, 0.5, d) * 0.30;
	ALBEDO = mix(tint, vec3(1.0, 0.80, 0.45), 0.7) * heart * 1.5 + mix(tint, vec3(1.0, 0.45, 0.12), 0.5) * body * 0.95 + tint * halo * 1.2;
}
