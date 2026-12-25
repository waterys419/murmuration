shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// One soft, round point of light that always faces you.
uniform vec3 light_col : source_color = vec3(0.72, 1.0, 0.32);
uniform float strength = 2.2;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float core = exp(-d * 9.0);
	float halo = exp(-d * 2.2) * 0.25;
	ALBEDO = light_col * (core + halo) * COLOR.a * strength;
}
