shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One sparkle: it leaves with a little push, slows, drifts, twinkles and fades. All of it is worked
// out here from when it began. The instance carries: x (how big, when it began, how long it lasts),
// y (its push), z (how far it wanders, a number of its own, 1 if it circles where it began).
uniform float clock = 0.0;
uniform float sway = 1.0;
uniform float glow_scale = 1.0;
varying flat vec3 tint;

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 v = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	float age = clock - a.y;
	float t = age / max(a.z, 0.01);
	vec3 at = MODEL_MATRIX[3].xyz;
	if (c.z > 0.5) {
		// it circles where it began: v.x how wide, v.y how high it bobs, v.z how fast
		float turn = c.y * TAU + age * v.z;
		float wide = v.x * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.8, 1.0, t));
		at += vec3(cos(turn) * wide, sin(turn * 2.0 + c.y * 9.0) * v.y + sin(t * PI) * v.y, sin(turn) * wide);
	} else {
		at += v * (1.0 - exp(-age * 1.1)) / 1.1;
		float s = c.y * 40.0;
		at += vec3(sin(age * 0.9 + s), sin(age * 0.7 + s * 1.7), cos(age * 0.8 + s * 2.3)) * c.x * age * sway;
	}
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = t > 0.0 && t < 1.0 ? max(a.x, dist * 0.0055) : 0.0;
	float beat = 0.62 + 0.38 * sin(age * (2.2 + 2.6 * c.y) * mix(0.4, 1.0, sway) + c.y * 50.0);
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a * beat * smoothstep(0.0, 0.08, t) * pow(max(1.0 - t, 0.0), 1.3) * smoothstep(2.0, 7.0, dist);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float points = exp(-abs(q.x) * 20.0 - abs(q.y) * 4.0) + exp(-abs(q.y) * 20.0 - abs(q.x) * 4.0);
	ALBEDO = tint * (exp(-d * 30.0) * 1.3 + points * 0.34 + exp(-d * 6.0) * 0.08) * smoothstep(1.0, 0.5, d) * mix(0.45, 1.0, glow_scale);
}
