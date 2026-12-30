shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, fog_disabled, world_vertex_coords;
// Paper lanterns. When their string burns through they let go and fly up to the stars.
#include "res://shaders/lot_state.gdshaderinc"
varying float high;
varying flat float glow;
varying flat vec3 ink;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX - at;
	high = p.y;
	float s = INSTANCE_CUSTOM.y;
	vec4 a = cell(int(INSTANCE_CUSTOM.x + 0.5), 0);
	vec4 b = cell(int(INSTANCE_CUSTOM.x + 0.5), 1);
	float age = min(now, a.y) - a.x - distance(at, b.xyz) / b.w * 0.6 - s * 1.2;
	// and with the Phoenix they fly home
	float home = mended(cell(int(INSTANCE_CUSTOM.x + 0.5), 3), at);
	age *= (1.0 - home) * (1.0 - home);
	glow = 1.0;
	vec3 rest = at + vec3(sin(flick * 0.9 + s * 20.0), 0.0, cos(flick * 0.7 + s * 11.0)) * 0.05 * (1.0 - quiet);
	if (age > 0.0) {
		float up = 0.45 * age * age / (1.0 + age * 0.16);
		at += vec3(0.0, up, 0.0);
		at += vec3(sin(s * 40.0 + age * 0.32), 0.0, cos(s * 57.0 + age * 0.27)) * min(age * 0.55, 13.0);
		at += carried(min(age, 11.0)) * 0.55 + vec3(0.6, 0.0, 0.2) * max(age - 11.0, 0.0);
		p *= 1.25;
		glow = 1.5 * smoothstep(140.0, 60.0, age);
	} else { at = rest; }
	ink = mix(vec3(1.0, 0.20, 0.06), vec3(1.0, 0.56, 0.16), step(0.45, s));
	ink = mix(ink, vec3(1.0, 0.34, 0.42), step(0.8, s));
	VERTEX = at + p * (glow > 0.01 ? 1.0 : 0.0);
}
void fragment() {
	float rib = 0.82 + 0.18 * smoothstep(0.15, 0.5, abs(fract(high * 6.0) - 0.5) * 2.0);
	ALBEDO = ink * rib * glow * (1.3 + 1.1 * exp(-high * high * 16.0 + high * -2.0));
}
