shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The small warm glow round the starling you fly.
uniform float glow_scale = 1.0;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	at -= normalize(CAMERA_POSITION_WORLD - at) * 0.6;  // behind the bird, so it stands out against it
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * 2.4, INV_VIEW_MATRIX[1] * 2.4, INV_VIEW_MATRIX[2] * 2.4, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float points = exp(-abs(q.x) * 26.0) * exp(-abs(q.y) * 3.6) + exp(-abs(q.y) * 26.0) * exp(-abs(q.x) * 3.6);
	ALBEDO = vec3(1.0, 0.74, 0.36) * (exp(-d * 7.0) * 0.42 + points * 0.35) * smoothstep(1.0, 0.4, d) * mix(0.5, 1.0, glow_scale);
}
