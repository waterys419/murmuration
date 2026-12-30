shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Burning palm leaves that sail away on the wind.
#include "res://shaders/lot_state.gdshaderinc"
varying flat vec2 look;
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.y;
	float s2 = INSTANCE_CUSTOM.z;
	vec4 a = cell(int(INSTANCE_CUSTOM.x + 0.5), 0);
	float age = now - a.x - 1.2 - s * 7.0;
	float life = 7.0 + 4.0 * s2;
	if (age < 0.0 || age > life || hush > 0.9 || a.x + 1.2 + s * 7.0 > a.y) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec2(0.0);
	} else {
		at += carried(age) * (0.8 + 0.5 * s2);
		at.y += 5.0 * sin(min(age * 0.5, 1.6)) - age * age * 0.10;
		at.x += sin(age * 1.3 + s * 30.0) * 1.2;
		at.z += cos(age * 1.1 + s * 50.0) * 1.2;
		float r = age * (1.0 + s2) + s * 6.0;
		vec3 f = normalize(vec3(cos(r), 0.45 * sin(age * 1.7 + s * 9.0), sin(r)));
		vec3 side = normalize(cross(f, vec3(0.2, 1.0, 0.1)));
		VERTEX = at + f * corner.y * 2.6 + side * corner.x * 0.75;
		look = vec2(1.0 - age / life, s);
	}
}
void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, UV.y);
	float shape = 1.0 - abs(q.x) / max(sin(q.y * 3.1416) * 0.9, 0.02);
	float teeth = 0.25 * abs(fract(q.y * 9.0 + abs(q.x) * 1.5) - 0.5);
	float a = smoothstep(0.02, 0.10, shape - teeth);
	float n = sn_noise(vec2(q.x * 3.0 + look.y * 9.0, q.y * 5.0));
	float eaten = smoothstep(look.x * 1.1 - 0.05, look.x * 1.1 + 0.05, n * 0.9);
	a *= 1.0 - eaten;
	float edge = smoothstep(0.35, 0.02, shape - teeth) + smoothstep(0.16, 0.0, abs(n * 0.9 - look.x * 1.1));
	ALBEDO = (vec3(0.02, 0.018, 0.012) + vec3(1.0, 0.33, 0.05) * edge * 2.2) * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
