shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Water: the rain of the sprinklers, and the long jet of the truck. The fire shines through the drops.
#include "res://shaders/lot_state.gdshaderinc"
uniform float raining = 0.0;
uniform float dry_at = 1000000.0;
uniform float jet = 0.0;
uniform vec3 jet_from = vec3(0.0);
uniform vec3 jet_to = vec3(0.0);
varying flat vec4 look;

vec3 arc(vec3 from, float a, float r, float u) {
	return from + vec3(cos(a), 0.0, sin(a)) * r * u + vec3(0.0, 1.0, 0.0) * (3.4 * u - 6.7 * u * u);
}
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	float s = INSTANCE_CUSTOM.y;
	float s2 = INSTANCE_CUSTOM.z;
	vec3 p;
	vec3 q;
	float on;
	float u = fract(now * 0.95 + s);
	if (jet > 0.5) {
		u = fract(now * 1.25 + s);
		on = raining;
		vec3 side = (vec3(s2, fract(s2 * 7.0), fract(s2 * 13.0)) - 0.5) * 2.0;
		float far = distance(jet_from, jet_to);
		float up = far * 0.16;
		float v = max(u - 0.035, 0.0);
		p = mix(jet_from, jet_to, u) + vec3(0.0, up * 4.0 * u * (1.0 - u), 0.0) + side * u * u * 2.4;
		q = mix(jet_from, jet_to, v) + vec3(0.0, up * 4.0 * v * (1.0 - v), 0.0) + side * v * v * 2.4;
	} else {
		float i = INSTANCE_CUSTOM.x;
		float turn = mod(now + i * 5.3, 16.0);
		on = raining * smoothstep(0.0, 0.8, turn) * smoothstep(7.6, 6.8, turn) * step(now, dry_at + 1.0);
		float a = s2 * 6.2832 + now * 0.5;
		// the head goes round: three long arms of water, and a fine rain between them
		if (fract(s * 7.0) < 0.6) { a = floor(s2 * 3.0) * 2.0944 + now * 1.3 + (fract(s2 * 11.0) - 0.5) * 0.35 - u * 0.5; }
		float r = 8.2 * sqrt(0.1 + 0.9 * fract(s * 23.0 + s2 * 3.0));
		p = arc(MODEL_MATRIX[3].xyz, a, r, u);
		q = arc(MODEL_MATRIX[3].xyz, a, r, max(u - 0.075, 0.0));
	}
	vec3 to = CAMERA_POSITION_WORLD - p;
	if (on < 0.02) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec4(0.0);
	} else {
		vec3 side = normalize(cross(p - q, to) + vec3(0.00001));
		float w = max(0.030, length(to) * 0.0011) * (1.0 + jet * 1.5);
		VERTEX = mix(q, p, corner.y + 0.5) + side * corner.x * 2.0 * w;
		vec4 g = glow_at(p.xz / SPAN + 0.5);
		look = vec4(vec3(0.16, 0.22, 0.32) + g.rgb / (1.0 + max(g.r, max(g.g, g.b))) * 0.5, on * 0.8 * smoothstep(0.0, 0.05, u) * smoothstep(1.0, 4.0, length(to)));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = look.rgb * look.a * smoothstep(1.0, 0.0, abs(q.x)) * smoothstep(1.0, 0.5, abs(q.y));
}
