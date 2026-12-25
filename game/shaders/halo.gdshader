shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A soft glow round a light, always facing you. Colour and size come with each one.
#include "res://shaders/fairy.gdshaderinc"
uniform float fairy = 0.0;  // 1: the colours of the string lights; 0: the colour it was given
uniform float strength = 1.0;
varying vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	at += to * size * 0.12;  // just in front of the lamp itself
	float dist = distance(CAMERA_POSITION_WORLD, at);
	// close by, the glow gives way to the lamp
	float k = smoothstep(size * 0.35, size * 1.6, dist);
	tint = (fairy > 0.5 ? fairy_colour(INSTANCE_CUSTOM) : INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a) * k * strength;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	float g = exp(-d * 5.0) * 0.55 + exp(-d * 30.0) * 0.45;
	ALBEDO = tint * g * smoothstep(1.0, 0.55, d) * (0.35 + 0.65 * lamps);
}
