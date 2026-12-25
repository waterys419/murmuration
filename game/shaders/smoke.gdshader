shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Chimney smoke: soft round puffs that rise, spread and thin away. INSTANCE_CUSTOM: r age offset,
// g which way it leans, b size, a how long it lives.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float clock = 0.0;
uniform float wind = 0.2;
uniform vec3 lit_col : source_color = vec3(1.0, 0.86, 0.82);
uniform vec3 shade_col : source_color = vec3(0.62, 0.6, 0.76);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
varying float age;
varying float seed;
varying vec2 sun_side;

void vertex() {
	seed = INSTANCE_CUSTOM.r;
	age = fract(clock / INSTANCE_CUSTOM.a + seed);
	vec3 at = MODEL_MATRIX[3].xyz;
	float rise = 9.0 * age * (1.2 - 0.35 * age);
	float curl = sin(rise * 0.75 + INSTANCE_CUSTOM.g * 6.3 - clock * 0.25) * 0.55 * age + (INSTANCE_CUSTOM.g - 0.5) * 0.7 * age;
	at += vec3(curl + (0.7 + wind * 5.0) * age * age * 2.6, rise, curl * 0.7 + age * age * 1.4);
	float size = INSTANCE_CUSTOM.b * mix(0.42, 2.3, pow(age, 0.75));
	float turn = seed * 40.0 + age * 0.8;
	mat2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = r * VERTEX.xy;
	vec3 vs = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
	sun_side = transpose(r) * vs.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = sn_noise(q * 2.2 + seed * 50.0) * 0.6 + sn_noise(q * 5.0 + seed * 90.0) * 0.4;
	float body = smoothstep(1.0, 0.25, d + (n - 0.5) * 0.55);
	float lit = clamp(0.5 + 0.55 * dot(vec2(q.x, -q.y), sun_side) + (n - 0.5) * 0.5, 0.0, 1.0);
	ALBEDO = mix(shade_col, lit_col, lit);
	ALPHA = body * smoothstep(0.0, 0.08, age) * pow(1.0 - age, 1.4) * 0.42;
}
