shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Dust that is always about: low sheets drifting down the street (devil = 0), or a dust devil
// turning on its own foot (devil = 1). Each piece is moved here by the clock alone.
// Column 0: three numbers of its own. Column 1.x: size, 1.y: how thick.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 lit_col : source_color = vec3(0.95, 0.73, 0.47);
uniform vec3 shade_col : source_color = vec3(0.5, 0.36, 0.25);
uniform vec3 sun_dir = vec3(0.6, 0.35, -0.7);
uniform float clock = 0.0;
uniform float drift = 0.0;  // how far the wind has carried things, in metres
uniform float devil = 0.0;
uniform float strength = 1.0;
uniform vec3 foot = vec3(0.0);
uniform vec3 middle = vec3(0.0);  // the sheets stay round this point
uniform vec2 wind_way = vec2(0.94, 0.34);
varying flat vec2 own;
varying vec2 sun_side;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 at;
	float size = b.x;
	float thick = b.y * strength;
	float tall = 1.0;
	if (devil > 0.5) {
		float u = fract(a.x + clock * 0.085);
		float r = 0.6 + pow(u, 1.45) * 4.0;
		float turn = a.y * 6.283 + clock * (3.4 - 1.7 * u) + u * 9.0;
		at = foot + vec3(cos(turn) * r + sin(u * 2.6 + clock * 0.35) * 2.6 * u, 0.5 + u * 24.0 * (0.6 + 0.4 * strength), sin(turn) * r + cos(u * 2.1 + clock * 0.27) * 1.8 * u);
		if (a.z < 0.2) {  // the skirt of dust round its foot
			r = 1.2 + a.x * 5.0;
			at = foot + vec3(cos(turn) * r, 0.9, sin(turn) * r);
			u = 0.12;
		}
		size *= 1.0 + u * 2.6;
		thick *= mix(1.0, 0.24, u) * smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.8, 1.0, u));
	} else {
		vec2 p = a.xy * 200.0 + wind_way * drift * (0.7 + 0.6 * a.z);
		p = mod(p - middle.xz + 100.0, 200.0) - 100.0;
		thick *= smoothstep(100.0, 70.0, max(abs(p.x), abs(p.y)));
		at = vec3(middle.x + p.x, size * 0.28, middle.z + p.y);
		tall = 0.36;
	}
	vec3 vs = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
	sun_side = normalize(vs.xy + vec2(0.0001));
	own = vec2(a.z, thick);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, vec4(normalize(mix(INV_VIEW_MATRIX[1].xyz, vec3(0.0, 1.0, 0.0), devil > 0.5 ? 0.0 : 1.0)), 0.0) * size * tall, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = sn_noise(q * 1.7 + own.x * 50.0 + vec2(clock * 0.12, 0.0)) * 0.6 + sn_noise(q * 4.1 + own.x * 90.0) * 0.4;
	float body = smoothstep(1.0, 0.1, d + (n - 0.5) * 0.9);
	float lit = clamp(0.5 + 0.45 * dot(vec2(q.x, -q.y), sun_side) + (n - 0.5) * 0.9, 0.0, 1.0);
	ALBEDO = mix(shade_col, lit_col, lit);
	float z = texture(depth_tex, SCREEN_UV).r;
	float gap = 100.0;
	if (z > 0.0) {
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		gap = -v.z / v.w + VERTEX.z;
	}
	ALPHA = body * own.y * smoothstep(0.0, 2.5, gap) * smoothstep(4.0, 16.0, -VERTEX.z);
}
