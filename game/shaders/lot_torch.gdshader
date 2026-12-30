shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Flames on what the hawk carries, on what he lets fall, and on the water truck when he hits it.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float clock = 0.0;
uniform float quiet = 0.0;
uniform vec3 lean = vec3(0.0);
varying flat vec2 who;
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	vec3 at = MODEL_MATRIX[3].xyz;
	float p = INSTANCE_CUSTOM.x;
	float tall = INSTANCE_CUSTOM.z * (0.5 + 0.7 * p);
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + lean + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(up, to));
	float l = tall * (1.0 + 0.5 * length(lean));
	VERTEX = p > 0.004 ? at + side * corner.x * tall * 0.95 + up * (corner.y + 0.34) * l + normalize(to) * 0.3 : vec3(0.0, -900.0, 0.0);
	who = vec2(INSTANCE_CUSTOM.y, p);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = clock * mix(1.4, 0.6, quiet) + who.x * 31.0;
	float n1 = sn_noise(vec2(p.x * 1.4 + who.x * 9.0, p.y * 1.5 - t * 1.2));
	float n2 = sn_noise(vec2(p.x * 3.3 - who.x * 5.0, p.y * 2.9 - t * 2.3));
	float x = p.x + ((n1 - 0.5) * 1.2 + (n2 - 0.5) * 0.5) * p.y;
	float w = mix(0.75, 0.12, smoothstep(0.0, 1.0, p.y)) * smoothstep(-0.05, 0.20, p.y);
	float f = (1.0 - abs(x) / max(w, 0.02)) * 0.9 + (n2 - 0.45) * (0.4 + p.y) - p.y * p.y * 0.5;
	f = clamp(f, 0.0, 1.0) * smoothstep(0.0, 0.2, p.y) * smoothstep(1.0, 0.7, p.y) * smoothstep(1.0, 0.7, abs(p.x));
	vec3 col = mix(vec3(0.90, 0.10, 0.010), vec3(1.0, 0.34, 0.035), smoothstep(0.05, 0.4, f));
	col = mix(col, vec3(1.0, 0.64, 0.22), smoothstep(0.45, 1.0, f));
	float a = smoothstep(0.0, 0.5, f) * who.y;
	ALBEDO = col * a * (0.4 + 1.2 * f);
	ALPHA = a * 0.6;
	PREMUL_ALPHA_FACTOR = 1.0;
}
