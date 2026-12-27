shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The star at each corner of a constellation.
uniform float since = 0.0;
uniform float glow_scale = 1.0;
varying vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * since;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = max(MODEL_MATRIX[0].x, dist * 0.009);
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a * smoothstep(2.0, 8.0, dist);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float points = exp(-abs(q.x) * 22.0) * exp(-abs(q.y) * 4.0) + exp(-abs(q.y) * 22.0) * exp(-abs(q.x) * 4.0);
	ALBEDO = tint * (exp(-d * 34.0) * 1.2 + points * 0.28) * smoothstep(1.0, 0.5, d) * mix(0.45, 1.0, glow_scale);
}
