shader_type spatial;
render_mode cull_back, specular_disabled;
// One small glass bulb in its socket.
#include "res://shaders/fairy.gdshaderinc"
uniform vec3 haze_col : source_color = vec3(0.9, 0.75, 0.8);
uniform float haze = 0.001;
varying vec3 wpos;
varying vec3 tint;
varying float glass;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = fairy_colour(INSTANCE_CUSTOM);
	glass = step(0.5, COLOR.r);
}
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.03, 0.08, 0.05), tint * 0.4, glass);
	EMISSION = glass * mix(tint * 0.75, mix(tint, vec3(1.0), 0.55) * 1.7, facing * facing) * (0.45 + 0.55 * lamps);
	ROUGHNESS = 0.4;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, (1.0 - exp(-dist * haze * 0.75)) * 0.5);
}
