shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Small round stars that hang in the rings and breathe very slowly. Colour and beat come with each.
uniform float strength = 1.0;
uniform float clock = 0.0;
uniform float breathe = 1.0;
varying vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float near = smoothstep(2.0, 9.0, distance(at, CAMERA_POSITION_WORLD));
	float beat = TAU / (7.0 + 7.0 * fract(INSTANCE_CUSTOM.a * 7.7));
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.rgb * near * (1.0 + 0.28 * breathe * sin(clock * beat + INSTANCE_CUSTOM.a * 60.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float core = exp(-d * 60.0) * 1.3 + exp(-d * 9.0) * 0.16;
	// four faint points, like a star seen through still air
	float cross_ = exp(-abs(q.x) * 26.0) * exp(-abs(q.y) * 5.0) + exp(-abs(q.y) * 26.0) * exp(-abs(q.x) * 5.0);
	ALBEDO = tint * (core + cross_ * 0.14) * smoothstep(1.0, 0.5, d) * strength;
}
