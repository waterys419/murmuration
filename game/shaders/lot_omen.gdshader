shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// You are big enough: two wings of soft light open round the swarm. It breathes slowly, and never flashes.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float size = 6.0;
uniform float strength = 0.0;
uniform float clock = 0.0;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size * 2.6, INV_VIEW_MATRIX[1] * size * 2.6, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	float x = abs(p.x);
	float sum = 0.0;
	float r = length(p * vec2(1.0, 1.35));
	if (r > 1.0 || strength < 0.004) { discard; }
	// six long feathers of light on each side, fanned out of one point
	if (x > 0.09 && x < 0.95) {
		for (int i = 0; i < 6; i++) {
			float k = float(i) / 5.0;
			float a = mix(0.52, -0.62, k);
			vec2 d = vec2(cos(a), sin(a));
			vec2 q = vec2(x - 0.10, p.y + 0.10);
			float along = dot(q, d);
			float l = mix(0.80, 0.40, k * k);
			if (along <= 0.0 || along >= l) { continue; }
			float off = dot(q, vec2(-d.y, d.x)) + 0.32 * along * along * (0.8 - 0.4 * k);
			if (abs(off) > 0.10) { continue; }
			float u = along / l;
			sum += exp(-pow(off / (0.012 + 0.030 * sin(u * 3.1416)), 2.0)) * smoothstep(0.0, 0.12, along) * smoothstep(l, l * 0.55, along) * (0.65 + 0.35 * sn_noise(vec2(along * 6.0 - clock * 1.2, float(i) * 7.0)));
		}
	}
	float halo = exp(-pow((r - 0.52) / 0.20, 2.0)) * 0.10 * smoothstep(1.0, 0.7, r);
	ALBEDO = (vec3(1.0, 0.36, 0.055) * sum * 0.62 + vec3(1.0, 0.24, 0.03) * halo) * strength;
}
