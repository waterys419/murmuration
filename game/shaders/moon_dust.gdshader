shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One grain of sparkling dust. It twinkles softly as it turns in the sun.
varying float spark;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float seed = fract(float(INSTANCE_ID) * 0.618034);
	spark = (0.55 + 0.45 * sin(TIME * (0.5 + seed * 0.7) + seed * 60.0)) * smoothstep(1.5, 6.0, distance(at, CAMERA_POSITION_WORLD));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	ALBEDO = COLOR.rgb * COLOR.rgb * (exp(-d * 26.0) * 0.9 + exp(-d * 5.0) * 0.10) * smoothstep(1.0, 0.6, d) * COLOR.a * spark;
}
