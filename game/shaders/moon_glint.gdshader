shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Glitter in the rings. Each point winks slowly by itself, and those close to you wake up.
// CUSTOM: its colour, and a number of its own.
uniform vec3 who = vec3(0.0, -1000.0, 0.0);
uniform float clock = 0.0;
uniform float turning = 1.0;
uniform float glow_scale = 1.0;
varying flat vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.a;
	float near = 1.0 - smoothstep(12.0, 48.0, distance(at, who));
	float beat = pow(0.5 + 0.5 * sin(clock * (0.35 + 0.5 * fract(s * 7.0)) * mix(0.5, 1.0, turning) + s * 90.0), 5.0);
	at += vec3(sin(clock * 0.3 + s * 60.0), cos(clock * 0.26 + s * 80.0), sin(clock * 0.22 + s * 70.0)) * near * 1.4 * turning;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = max(MODEL_MATRIX[0].x * (1.0 + 0.6 * near), dist * 0.0060);
	tint = INSTANCE_CUSTOM.rgb * (beat * (0.75 + 0.6 * near) + 0.30 * near) * smoothstep(2.0, 7.0, dist);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float points = exp(-abs(q.x) * 24.0 - abs(q.y) * 4.5) + exp(-abs(q.y) * 24.0 - abs(q.x) * 4.5);
	ALBEDO = tint * (exp(-d * 40.0) * 1.3 + points * 0.45) * smoothstep(1.0, 0.5, d) * mix(0.45, 1.0, glow_scale);
}
