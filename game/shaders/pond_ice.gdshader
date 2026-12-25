shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, depth_draw_always;
// The skating pond: smooth, clear ice that mirrors the village softly, with a dusting of snow at its
// edge, fine white lines from the skates and a few deep cracks.
#include "res://shaders/snow_fx.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 deep_col : source_color = vec3(0.2, 0.32, 0.46);
uniform vec3 snow_lit : source_color = vec3(0.9, 0.9, 0.95);
uniform vec3 haze_col : source_color = vec3(0.9, 0.75, 0.8);
uniform float haze = 0.001;
uniform float night = 0.0;
uniform vec2 middle = vec2(-46.0, 44.0);
varying vec3 wpos;

float line(float d, float w) {
	float f = fwidth(d) + 0.0001;
	return (1.0 - smoothstep(w, w + f * 1.5, abs(d))) * clamp(w / f * 1.6, 0.0, 1.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float edge = UV.x;  // 0 in the middle, 1 at the bank
	float dist = distance(CAMERA_POSITION_WORLD, wpos);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = 0.16 + 0.84 * pow(1.0 - max(v.y, 0.0), 3.0);
	vec2 wob = vec2(sn_noise(p * 0.7) - 0.5, sn_noise(p * 0.7 + 31.0) - 0.5);
	float cloudy = sn_noise(p * 0.16 + 5.0) * 0.6 + sn_noise(p * 0.6) * 0.4;
	vec3 refl = textureLod(screen_tex, SCREEN_UV + wob * 0.012, 0.6 + cloudy * 2.2).rgb;
	vec3 col = mix(deep_col * mix(0.8, 1.35, cloudy) * (1.0 - night * 0.75), refl, clamp(fres * 0.92, 0.0, 0.88));
	// skate lines: circles of many sizes, faint
	float near = 1.0 - smoothstep(40.0, 130.0, dist);
	float marks = 0.0;
	for (int k = 0; k < 9; k++) {
		vec2 r = sn_hash2(vec2(float(k), 3.0));
		vec2 at = p - middle - (r - 0.5) * 20.0;
		float rad = 3.0 + 11.0 * sn_hash(vec2(float(k), 9.0));
		float arc = smoothstep(0.35, 0.6, sn_noise(vec2(atan(at.y, at.x) * 1.5 + float(k) * 3.0, float(k))));
		marks += line(length(at * vec2(1.0, 0.75 + 0.4 * r.x)) - rad, 0.018) * arc;
	}
	vec3 white = snow_lit;
	col = mix(col, white, clamp(marks, 0.0, 1.0) * 0.5 * near);
	float crack = sn_noise(p * 0.11 + sn_noise(p * 0.5) * 0.35) - 0.5;
	col = mix(col, white, line(crack, 0.0022) * 0.4 * near);
	// blown snow, thick at the bank and thin fingers further in
	float dust = smoothstep(0.62, 1.0, edge + (sn_noise(p * vec2(0.5, 1.1)) - 0.5) * 0.5 + (sn_noise(p * 2.6) - 0.5) * 0.16);
	dust = max(dust, 0.35 * smoothstep(0.6, 0.85, sn_noise(p * vec2(0.35, 0.8) + 40.0)));
	col = mix(col, white, dust * 0.92);
	ALBEDO = mix(col, haze_col, 1.0 - exp(-dist * haze * 0.75));
	ALPHA = 1.0;
}
