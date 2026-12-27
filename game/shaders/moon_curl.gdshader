shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One curl off the star's trail: a fine line that rolls itself up while it drifts outward, opens
// slowly and fades. The instance carries: x (how big, when it began, how long it lasts), y (its
// push), z (which way it lies on the screen in turns, 1 or -1 for which way it rolls, a number of its own).
uniform float clock = 0.0;
uniform float glow_scale = 1.0;
varying flat vec3 tint;
varying flat vec3 form;  // how far it has rolled up, how far it has faded, which way round

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 v = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	float age = clock - a.y;
	float t = age / max(a.z, 0.01);
	vec3 at = MODEL_MATRIX[3].xyz + v * (1.0 - exp(-age * 0.9)) / 0.9;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = t > 0.0 && t < 1.0 ? a.x * (0.55 + 0.75 * (1.0 - exp(-age * 0.9))) : 0.0;
	float turn = c.x * TAU + c.y * age * (0.35 + 0.25 * c.z);
	mat2 rot = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = rot * VERTEX.xy;
	form = vec3(1.0 - pow(1.0 - clamp(age / 1.3, 0.0, 1.0), 2.0), t, c.y);
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a * smoothstep(0.0, 0.12, t) * pow(max(1.0 - t, 0.0), 1.2) * smoothstep(3.0, 10.0, dist);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.x *= form.z;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU + 0.5;
	// the line runs from the outside in: way 0 at the rim, 1 at the heart, almost three times round, half as wide each time
	float light = 0.0;
	for (int n = 0; n < 3; n++) {
		float way = (a + float(n)) / 2.8;
		float there = 0.94 * exp(-(a + float(n)) * 0.72);
		float d = abs(r - there) / mix(0.034, 0.020, way);
		float drawn = smoothstep(0.0, 0.35, way) * (1.0 - smoothstep(form.x - 0.12, form.x + 0.02, way));
		light += (exp(-d * d) + 0.20 * exp(-d * 0.45)) * drawn * (0.45 + 0.75 * way);
	}
	ALBEDO = tint * light * smoothstep(1.0, 0.92, r) * mix(0.45, 1.0, glow_scale);
}
