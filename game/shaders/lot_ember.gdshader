shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Embers that rise from everything that burns, up to the stars. Like the smoke, they depend only on
// the film clock.
#include "res://shaders/lot_state.gdshaderinc"
uniform float every = 11.0;
varying flat vec4 look;  // rgb, brightness

vec3 spot(vec3 at, float seed, float age) {
	float spin = seed * 60.0 + age * (0.5 + fract(seed * 7.0));
	at += carried(age) * 1.1;
	at += vec3(cos(spin), 0.0, sin(spin * 1.13)) * min(age * 0.7, 4.0) * (0.4 + fract(seed * 5.0));
	at.y += age * (4.5 + 5.0 * fract(seed * 11.0)) + sin(age * 1.7 + seed * 30.0) * 0.6;
	return at;
}
void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	float seed = INSTANCE_CUSTOM.y;
	vec4 a = cell(id, 0);
	vec4 c = cell(id, 2);
	float ph = seed * every;
	float born = floor((now - ph) / every) * every + ph;
	float age = now - born;
	float life = every * (0.45 + 0.5 * fract(seed * 17.0));
	if (born < a.x || born > a.y || born > a.x + c.w || age > life) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec4(0.0);
	} else {
		vec3 at = MODEL_MATRIX[3].xyz;
		int m = int(c.x + 0.5);
		if (m > 0) { at = moved(m, at); }
		vec3 p = spot(at, seed, age);
		vec3 q = spot(at, seed, max(age - 0.11, 0.0));
		vec3 to = CAMERA_POSITION_WORLD - p;
		float dist = length(to);
		vec3 along = p - q;
		vec3 side = normalize(cross(along, to) + vec3(0.00001));
		float w = max(0.045, dist * 0.00095);
		VERTEX = mix(q, p, corner.y + 0.5) + side * corner.x * 2.0 * w + normalize(along + vec3(0.0, 0.0001, 0.0)) * corner.y * w;
		float u = age / life;
		float tw = 0.65 + 0.35 * sin(age * 5.0 + seed * 90.0) * (1.0 - quiet);
		vec3 tint = c.y > 0.5 ? fire_tint(c.y) : mix(vec3(1.0, 0.40, 0.08), vec3(1.0, 0.13, 0.015), u);
		look = vec4(tint, smoothstep(0.0, 0.05, u) * (1.0 - u * u) * tw * smoothstep(1.5, 6.0, dist) * (1.0 - hush));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = look.rgb * look.a * 2.6 * smoothstep(1.0, 0.1, abs(q.x)) * smoothstep(1.0, 0.4, abs(q.y));
}
