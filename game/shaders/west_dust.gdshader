shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// One soft puff of dust. INSTANCE_CUSTOM: r its own number, g how thick, b turn.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 lit_col : source_color = vec3(1.0, 0.8, 0.55);
uniform vec3 shade_col : source_color = vec3(0.6, 0.43, 0.3);
uniform vec3 sun_dir = vec3(0.6, 0.35, -0.7);
varying flat vec3 own;
varying vec2 sun_side;
varying float ahead;
void vertex() {
	own = INSTANCE_CUSTOM.rgb;
	float size = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	mat2 r = mat2(vec2(cos(own.b), sin(own.b)), vec2(-sin(own.b), cos(own.b)));
	VERTEX.xy = r * VERTEX.xy;
	vec3 vs = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
	sun_side = transpose(r) * normalize(vs.xy + vec2(0.0001));
	ahead = clamp(-vs.z, 0.0, 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * tall, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = sn_noise(q * 1.8 + own.r * 50.0) * 0.5 + sn_noise(q * 4.1 + own.r * 90.0) * 0.3 + sn_noise(q * 9.0 + own.r * 30.0) * 0.2;
	float body = smoothstep(1.0, 0.1, d + (n - 0.5) * 0.95);
	float lit = clamp(0.5 + 0.5 * dot(vec2(q.x, -q.y), sun_side) + (n - 0.5) * 0.9, 0.0, 1.0);
	ALBEDO = mix(shade_col, lit_col * (1.0 + 0.5 * ahead * (1.0 - body)), lit);
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float gap = z > 0.0 ? -v.z / v.w + VERTEX.z : 100.0;
	ALPHA = body * own.g * smoothstep(0.0, 1.1, gap) * smoothstep(1.5, 5.0, -VERTEX.z);
}
