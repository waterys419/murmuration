shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Smoke, lit from below. Where a puff is depends only on when it was let go and on how the wind has
// blown since, so when the film runs backwards the smoke goes back in.
#include "res://shaders/lot_state.gdshaderinc"
uniform float thick = 1.0;
uniform vec3 night : source_color = vec3(0.10, 0.12, 0.20);
const float EVERY = 9.0;
varying flat vec4 look;  // seed, alpha, age, how steamy
varying flat vec3 below;

void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	float seed = INSTANCE_CUSTOM.y;
	vec4 a = cell(id, 0);
	vec4 c = cell(id, 2);
	float ph = seed * EVERY;
	float born = floor((now - ph) / EVERY) * EVERY + ph;
	float age = now - born;
	float life = EVERY * 0.98;
	bool there = born > a.x && born < a.y && born < a.x + c.w * 0.9;
	// a cell that was put out gives one white puff of steam
	float cold = now - a.y;
	float steam = 0.0;
	if (!there && cold > 0.0 && cold < 5.0 && a.y > a.x && fract(seed * 5.0) < 0.6) { there = true; steam = 1.0; age = cold; life = 5.0; }
	if (!there) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec4(0.0);
	} else {
		vec3 at = MODEL_MATRIX[3].xyz;
		int m = int(c.x + 0.5);
		if (m > 0) { at = moved(m, at); }
		float u = age / life;
		at += carried(age) * 0.85 + vec3(sin(seed * 50.0 + age * 0.35), 0.0, cos(seed * 70.0 + age * 0.3)) * age * 0.35;
		at.y += 3.0 + age * (4.4 + 2.2 * fract(seed * 9.0)) + age * age * 0.10;
		float size = INSTANCE_CUSTOM.z * (4.0 + 17.0 * pow(u, 0.8)) * mix(1.0, 0.5, steam);
		vec3 to = CAMERA_POSITION_WORLD - at;
		float dist = length(to);
		vec3 f = to / dist;
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), f));
		vec3 up = cross(f, side);
		float r = seed * 40.0 + age * 0.12 * (fract(seed * 3.0) - 0.5);
		vec2 q = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * corner;
		VERTEX = at + (side * q.x + up * q.y) * size;
		float alpha = smoothstep(0.0, 0.14, u) * smoothstep(1.0, 0.45, u) * mix(0.085, 0.20, steam) * thick * (1.0 - hush);
		// it never comes between you and the camera, and never fills the picture
		vec3 v = me - CAMERA_POSITION_WORLD;
		float l = max(length(v), 0.01);
		float along = clamp(dot(at - CAMERA_POSITION_WORLD, v / l), 0.0, l);
		float beside = distance(at, CAMERA_POSITION_WORLD + v / l * along);
		alpha *= smoothstep(size * 0.35, size * 0.9 + 5.0, beside) * smoothstep(size * 0.5 + 3.0, size + 22.0, dist);
		look = vec4(seed, alpha, u, steam);
		vec4 g = glow_at(at.xz / SPAN + 0.5);
		below = g.rgb / (1.0 + max(max(g.r, g.g), g.b) * 0.5) * exp(-max(at.y - 6.0, 0.0) * 0.030);
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	vec2 w = q * 1.15 + look.x * 60.0;
	d *= 0.72 + 0.9 * sn_noise(vec2(atan(q.y, q.x) * 1.3 + 9.0, look.x * 40.0 + look.z)) + 0.5 * (sn_noise(w * 1.7) - 0.3);
	float n = sn_noise(w) * 0.5 + sn_noise(w * 2.3 + look.z * 0.8) * 0.3 + sn_noise(w * 5.1 - look.z) * 0.2;
	float a = smoothstep(1.0, 0.0, d) * smoothstep(0.10, 0.80, n + 0.32 * (1.0 - d));
	ALPHA = a * look.y;
	vec3 grey = mix(night * 0.55, vec3(0.45, 0.48, 0.55), look.w * 0.5);
	ALBEDO = grey * (0.6 + 0.5 * n) + below * (0.12 + 0.30 * n) * vec3(0.95, 0.74, 0.60);
}
