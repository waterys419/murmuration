shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// A puff of dust that rises, spreads and thins. Everything about it is packed into its place in the
// list when it is made, and it lives its whole life here, so a puff costs nothing after that.
// Column 0: size, when it was made, how long it lasts. Column 1: where it is going.
// Column 2: how much it grows, how thick it is, its own number.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 lit_col : source_color = vec3(0.95, 0.73, 0.47);
uniform vec3 shade_col : source_color = vec3(0.5, 0.36, 0.25);
uniform vec3 sun_dir = vec3(0.6, 0.35, -0.7);
uniform vec3 wind = vec3(1.0, 0.0, 0.3);
uniform float clock = 0.0;
uniform float near_a = 2.0;  // nothing this close to the eye is drawn, so dust never blinds you
uniform float near_b = 8.0;
varying flat vec2 own;
varying flat float ahead;
varying vec2 sun_side;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	float t = clock - a.y;
	float age = t / max(a.z, 0.01);
	if (age < 0.0 || age >= 1.0) {
		// not here: all four corners in one point, so nothing is drawn
		VERTEX = vec3(0.0);
		own = vec2(0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(0.0), vec4(0.0), vec4(0.0), vec4(MODEL_MATRIX[3].xyz, 1.0));
	} else {
		float slow = (1.0 - exp(-2.4 * t)) / 2.4;
		vec3 at = MODEL_MATRIX[3].xyz + b * slow + wind * (t - slow) * 0.55;
		at.y += 0.25 * t;
		float size = a.x * (1.0 + c.x * sqrt(age));
		at.y = max(at.y, size * 0.30);
		float turn = c.z * 6.283 + (c.z - 0.5) * t * 0.5;
		mat2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		VERTEX.xy = r * VERTEX.xy;
		vec3 vs = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
		sun_side = transpose(r) * normalize(vs.xy + vec2(0.0001));
		ahead = clamp(-vs.z, 0.0, 1.0);
		own = vec2(c.z, c.y * smoothstep(0.0, 0.07, age) * pow(1.0 - age, 1.5));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size * 0.8, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = sn_noise(q * 1.8 + own.x * 50.0) * 0.6 + sn_noise(q * 4.3 + own.x * 90.0) * 0.4;
	float body = smoothstep(1.0, 0.1, d + (n - 0.5) * 0.95);
	float lit = clamp(0.5 + 0.5 * dot(vec2(q.x, -q.y), sun_side) + (n - 0.5) * 0.9, 0.0, 1.0);
	ALBEDO = mix(shade_col, lit_col * (1.0 + 0.4 * ahead * (1.0 - body)), lit);
	float z = texture(depth_tex, SCREEN_UV).r;
	float gap = 100.0;
	if (z > 0.0) {
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		gap = -v.z / v.w + VERTEX.z;
	}
	ALPHA = body * own.y * smoothstep(0.0, 1.6, gap) * smoothstep(near_a, near_b, -VERTEX.z);
}
