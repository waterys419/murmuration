shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Far hills at night, one behind the other, with a few lights in the valley. A very big fire warms
// their lower edges a little.
#include "res://shaders/snow_fx.gdshaderinc"
uniform vec3 low : source_color = vec3(0.13, 0.15, 0.27);
uniform vec3 dark : source_color = vec3(0.03, 0.04, 0.08);
uniform float blaze = 0.0;
varying vec3 wpos;
void vertex() { wpos = VERTEX; }
void fragment() {
	float r = length(wpos.xz);
	float air = smoothstep(260.0, 2500.0, r);
	vec3 near_col = vec3(0.012, 0.013, 0.020);
	vec3 col = mix(near_col, mix(dark, low, 0.62), pow(air, 0.65));
	col += vec3(0.30, 0.11, 0.035) * blaze * exp(-(r - 230.0) * 0.004) * 0.35;
	// lamps along a few roads
	float a = atan(wpos.z, wpos.x);
	vec2 g = vec2(a * 95.0, log(r) * 26.0);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5 - (sn_hash2(id) - 0.5) * 0.6;
	float w = max(fwidth(g.x), 0.02);
	float w2 = max(fwidth(g.y), 0.02);
	float town = smoothstep(0.62, 0.78, sn_noise(vec2(a * 2.6 + 4.0, log(r) * 2.2)));
	float on = step(0.91, sn_hash(id + 7.0)) * town * smoothstep(330.0, 420.0, r) * smoothstep(1100.0, 700.0, r);
	float dot_ = smoothstep(max(0.10, w * 1.2), 0.0, abs(f.x)) * smoothstep(max(0.14, w2 * 1.2), 0.0, abs(f.y));
	col += mix(vec3(1.0, 0.60, 0.26), vec3(0.75, 0.82, 1.0), step(0.93, sn_hash(id))) * dot_ * on * (0.12 + 0.5 * sn_hash(id + 3.0) * sn_hash(id + 11.0));
	ALBEDO = col;
}
