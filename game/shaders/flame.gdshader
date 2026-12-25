shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A small, friendly fire: layered tongues that sway and lick, never a flicker.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float clock = 0.0;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
	VERTEX = side * VERTEX.x * 1.3 + vec3(0.0, (VERTEX.y + 0.5) * 2.6, 0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float glow = 0.0;
	vec3 col = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float t = clock * (0.8 + 0.17 * fk) + fk * 5.0;
		float tall = 0.92 - 0.2 * fk + 0.05 * sin(t * 1.7);
		float x = p.x - (fk - 0.9) * 0.2 - (sn_noise(vec2(p.y * 2.4 - t * 1.5, fk * 9.0)) - 0.5) * 0.75 * p.y;
		float y = p.y / tall;
		float w = 0.44 * pow(max(1.0 - y, 0.0), 0.8) * smoothstep(-0.12, 0.2, y) * (1.0 - 0.18 * fk);
		float f = smoothstep(w, w * 0.35, abs(x)) * step(y, 1.0);
		col += mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.68, 0.2), smoothstep(0.75, 0.05, y + abs(x) * 1.1)) * f * 0.7;
	}
	ALBEDO = col * smoothstep(0.0, 0.08, p.y);
}
