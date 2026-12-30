shader_type spatial;
render_mode shadows_disabled, world_vertex_coords;
// Popcorn: every kernel waits for its moment, jumps, and lies where it falls.
#include "res://shaders/lot_state.gdshaderinc"
varying vec3 wpos;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX - at;
	float s = INSTANCE_CUSTOM.y;
	float s2 = INSTANCE_CUSTOM.z;
	vec4 a = cell(int(INSTANCE_CUSTOM.x + 0.5), 0);
	float age = min(now, a.y + 2.0) - a.x - 1.5 - s * 19.0;
	if (age < 0.0) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	} else {
		float r = 1.0 + 4.5 * sqrt(s2);
		float dir = s * 211.0;
		vec3 v = vec3(cos(dir) * r * 0.55, 6.5 + 4.0 * fract(s * 31.0), sin(dir) * r * 0.55);
		float low = INSTANCE_CUSTOM.w + 0.07 - at.y;
		float lands = (v.y + sqrt(v.y * v.y - 2.0 * 9.0 * low)) / 9.0;
		float t = min(age, lands);
		at += v * t - vec3(0.0, 4.5 * t * t, 0.0);
		float hop = max(age - lands, 0.0);
		at.y += max(0.0, 0.55 * sin(min(hop * 7.0, 3.1416))) * step(hop, 0.45);
		p *= (0.8 + 0.7 * fract(s * 77.0)) * (1.0 - mended(cell(int(INSTANCE_CUSTOM.x + 0.5), 3), at));
		VERTEX = at + p;
	}
	wpos = VERTEX;
}
void fragment() {
	vec3 col = vec3(0.80, 0.74, 0.58);
	ALBEDO = col;
	EMISSION = col * (fire_light(wpos, vec3(0.0, 1.0, 0.0)) + 0.03);
	ROUGHNESS = 0.9;
}
