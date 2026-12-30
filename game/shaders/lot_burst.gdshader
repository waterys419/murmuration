shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Sparks thrown up in one moment: something fell, something popped, a rocket opened.
#include "res://shaders/lot_state.gdshaderinc"
uniform vec4 burst_at[32];  // place, and when
uniform vec4 burst_how[32];  // colour, size, kind: 0 a crash, 1 a round shell of light
varying flat vec4 look;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
vec3 spot(vec3 from, vec3 v, float t, float drag, float fall) {
	float k = (1.0 - exp(-t * drag)) / drag;
	return from + v * k + carried(t) * 0.5 - vec3(0.0, 1.0, 0.0) * fall * t * t * 0.5;
}
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	int slot = INSTANCE_ID / 80;
	float s = float(INSTANCE_ID % 80) + float(slot) * 71.0;
	vec4 b = burst_at[slot];
	vec4 w = burst_how[slot];
	float t = now - b.w;
	float life = (w.z > 0.5 ? 2.6 : 2.0) * (0.6 + 0.7 * h1(s + 3.0));
	if (t < 0.0 || t > life || w.y <= 0.0) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec4(0.0);
	} else {
		float a = h1(s) * 6.2832;
		float y = w.z > 0.5 ? h1(s + 9.0) * 2.0 - 1.0 : h1(s + 9.0) * 0.9 + 0.1;
		float r = sqrt(max(1.0 - y * y, 0.0));
		vec3 v = vec3(cos(a) * r, y, sin(a) * r) * w.y * (w.z > 0.5 ? 9.0 : 4.0 + 8.0 * h1(s + 5.0));
		float drag = w.z > 0.5 ? 1.5 : 0.9;
		float fall = w.z > 0.5 ? 1.6 : 7.0;
		vec3 p = spot(b.xyz, v, t, drag, fall);
		vec3 q = spot(b.xyz, v, max(t - 0.09, 0.0), drag, fall);
		vec3 to = CAMERA_POSITION_WORLD - p;
		vec3 side = normalize(cross(p - q, to) + vec3(0.00001));
		float wd = max(0.06, length(to) * 0.0012);
		VERTEX = mix(q, p, corner.y + 0.5) + side * corner.x * 2.0 * wd;
		float u = t / life;
		look = vec4(w.x > 0.5 ? mix(fire_tint(w.x), vec3(1.0), 0.10) : mix(vec3(1.0, 0.45, 0.10), vec3(1.0, 0.15, 0.02), u), (1.0 - u) * (w.z > 0.5 ? smoothstep(0.0, 0.35, t) : smoothstep(0.0, 0.06, t)) * smoothstep(4.0, 13.0, length(to)));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = look.rgb * look.a * 2.6 * smoothstep(1.0, 0.1, abs(q.x)) * smoothstep(1.0, 0.5, abs(q.y));
}
