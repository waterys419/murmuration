shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// One soft flake of a snow puff, always facing you, fading as it falls.
uniform vec3 tint : source_color = vec3(0.85, 0.88, 0.96);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = tint;
	ALPHA = exp(-dot(q, q) * 3.5) * COLOR.a * 0.5;
}
