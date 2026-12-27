shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The front of a dust storm, far off: a tall boiling curtain that rolls in over the prairie.
#include "res://shaders/snow_fx.gdshaderinc"
uniform vec3 lit_col : source_color = vec3(0.86, 0.6, 0.36);
uniform vec3 shade_col : source_color = vec3(0.4, 0.27, 0.18);
uniform vec3 haze_col : source_color = vec3(0.86, 0.66, 0.43);
uniform float clock = 0.0;
uniform float strength = 0.0;
uniform float far_k = 0.5;  // how much the air between hides it
void fragment() {
	vec2 q = vec2(UV.x * 26.0, UV.y * 5.0);
	float n = 0.0;
	float a = 0.5;
	vec2 p = q + vec2(clock * 0.05, clock * 0.16);
	for (int i = 0; i < 4; i++) {
		n += a * sn_noise(p);
		p = p * 2.07 + vec2(3.1, clock * 0.05);
		a *= 0.5;
	}
	float up = 1.0 - UV.y;
	float top = 0.62 + 0.5 * (sn_noise(vec2(UV.x * 14.0, clock * 0.03)) - 0.5) + 0.5 * (n - 0.45);
	float body = 1.0 - smoothstep(top - 0.16, top + 0.05, up);
	float lump = sn_noise(q * 1.3 + vec2(0.0, clock * 0.1) + n * 2.0);
	vec3 col = mix(shade_col, lit_col, clamp(n * 1.1 + up * 0.45 - 0.2 + (lump - 0.5) * 0.7, 0.0, 1.0));
	// it carries earth: browner than any cloud, and darkest at its foot
	col *= mix(vec3(0.62, 0.44, 0.30), vec3(0.98, 0.80, 0.60), clamp(up * 1.1 + (lump - 0.5) * 0.6, 0.0, 1.0));
	ALBEDO = mix(col, haze_col, far_k);
	ALPHA = min(body * 1.25, 1.0) * strength * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
}
