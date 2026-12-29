shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The ring of the big breath.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float size = 10.0;
uniform float strength = 1.0;
uniform float clock = 0.0;
uniform vec3 tint = vec3(1.0, 0.45, 0.12);
void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * size;
	float r = length(q);
	float a = atan(q.y, q.x);
	float n = sn_noise(vec2(a * 7.0, clock * 1.3)) * 0.6 + sn_noise(vec2(a * 23.0, r * 0.7 - clock * 3.0)) * 0.4;
	float edge = size - 2.0 + (n - 0.5) * 1.6;
	float band = exp(-pow((r - edge) / 0.55, 2.0)) + 0.35 * exp(-max(edge - r, 0.0) * 0.45) * step(r, edge) * n;
	ALBEDO = mix(tint, vec3(1.0, 0.72, 0.36), band * 0.5) * band * strength * (0.7 + 0.8 * n);
}
