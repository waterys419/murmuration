shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Glowing ash that lifts off the burned city, streams together from everywhere, and becomes the Phoenix.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float time = 0.0;  // seconds since the fires lay down
uniform vec3 goal = vec3(0.0);
uniform float clock = 0.0;
uniform float quiet = 0.0;
varying flat vec4 look;

vec3 where(vec3 a, float seed, float s2, float t, float wait, float go) {
	// first it only lifts and hangs in the air
	float l = clamp((t - wait) / 1.5, 0.0, 1.0);
	vec3 p = a + vec3(sin(seed * 40.0 + t * 0.9), 0.0, cos(seed * 57.0 + t * 0.8)) * (0.5 + s2) * l;
	p.y += l * l * (3.0 - 2.0 * l) * (2.0 + 7.0 * s2);
	// then it goes, slowly and then fast, round and round
	float k = clamp((t - wait - 0.9) / go, 0.0, 1.0);
	k = k * k * (2.6 - 1.6 * k);
	vec2 d = p.xz - goal.xz;
	float r = length(d) * (1.0 - k);
	float a0 = atan(d.y, d.x) + k * k * mix(3.4, 1.8, quiet) * (0.7 + 0.6 * s2);
	float y = mix(p.y, goal.y + (s2 - 0.5) * 2.4, k) + sin(k * 3.1416) * (2.0 + 9.0 * seed);
	return vec3(goal.x + cos(a0) * r, y, goal.z + sin(a0) * r);
}
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	vec3 a = MODEL_MATRIX[3].xyz;
	float seed = INSTANCE_CUSTOM.x;
	float far = INSTANCE_CUSTOM.y;
	float s2 = INSTANCE_CUSTOM.z;
	float wait = 0.5 + 0.9 * seed + 0.5 * (1.0 - far);
	float go = 2.5 + 0.9 * s2;
	vec3 p = where(a, seed, s2, time, wait, go);
	vec3 q = where(a, seed, s2, time - 0.045, wait, go);
	vec3 to = CAMERA_POSITION_WORLD - p;
	float dist = length(to);
	vec3 along = p - q + vec3(0.0, 0.0001, 0.0);
	vec3 side = normalize(cross(along, to) + vec3(0.00001));
	float w = max(0.035 + 0.045 * s2, dist * 0.0010);
	VERTEX = mix(q, p, corner.y + 0.5) + side * corner.x * 2.0 * w + normalize(along) * corner.y * 2.0 * w;
	float k = clamp((time - wait - 0.9) / go, 0.0, 1.0);
	float near_her = smoothstep(26.0, 4.0, distance(p, goal));
	vec3 col = mix(vec3(1.0, 0.16, 0.03), vec3(1.0, 0.46, 0.12), clamp(k * 1.4 + near_her * 0.4, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.22, 0.20), step(0.72, seed) * 0.8);
	float tw = 0.75 + 0.25 * sin(clock * (2.0 + 3.0 * s2) + seed * 80.0) * (1.0 - quiet);
	float on = smoothstep(wait - 0.4, wait + 0.6, time) * (1.0 - smoothstep(0.93, 1.0, k)) * smoothstep(5.0, 16.0, dist);
	look = vec4(col, on * tw * mix(0.8, 0.95, k));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	ALBEDO = look.rgb * look.a * exp(-d * 3.2) * smoothstep(1.0, 0.6, d) * 1.6;
}
