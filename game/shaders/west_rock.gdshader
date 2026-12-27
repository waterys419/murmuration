shader_type spatial;
render_mode cull_back;
// Red desert rock in level bands. UV.x: how far off it is made to stand (1 the mountains, about a
// third the plateaus, little for near rock), UV.y: how far up it.
#include "res://shaders/snow_fx.gdshaderinc"
uniform vec3 air : source_color = vec3(0.9, 0.7, 0.45);
uniform float fade = 0.0;  // extra haze when dust is in the air
uniform vec3 sun_dir = vec3(0.6, 0.3, -0.7);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.55);
varying vec3 wpos;
varying vec3 wn;
varying float far;
varying float dist;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	far = UV.x;
	dist = length(wpos - CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 n = normalize(wn);
	float big = far > 0.7 ? 0.35 : 1.0;
	float wob = sn_noise(wpos.xz * 0.012) * 5.0 + sn_noise(wpos.xz * 0.05) * 1.2;
	float y = wpos.y * big + wob;
	float a = sn_noise(vec2(y * 0.115, 3.0));
	float b = sn_noise(vec2(y * 0.42, 9.0));
	float c = sn_noise(vec2(y * 1.6 + sn_noise(wpos.xz * 0.3) * 1.5, 1.0));
	vec3 col = mix(vec3(0.42, 0.155, 0.075), vec3(0.56, 0.29, 0.15), a);
	col = mix(col, vec3(0.66, 0.44, 0.26), smoothstep(0.55, 0.8, b) * 0.55);
	col = mix(col, vec3(0.25, 0.085, 0.05), smoothstep(0.62, 0.85, c) * 0.45);
	// dark streaks down the cliffs, sand and scrub on every slope
	float cliff = 1.0 - smoothstep(0.24, 0.52, n.y + (sn_noise(wpos.xz * 0.2) - 0.5) * 0.2);
	vec2 side = vec2(dot(wpos.xz, vec2(-n.z, n.x)), wpos.y);
	col *= 1.0 - 0.38 * cliff * smoothstep(0.45, 0.8, sn_noise(side * vec2(0.22, 0.012))) ;
	vec3 sand = mix(vec3(0.47, 0.235, 0.12), vec3(0.41, 0.28, 0.15), sn_noise(wpos.xz * 0.05));
	sand *= 0.78 + 0.4 * sn_noise(wpos.xz * 0.35);
	col = mix(sand, col, cliff);
	if (far > 0.7) {
		col = mix(col, vec3(0.30, 0.20, 0.20), 0.6);
	}
	float grit = sn_noise(wpos.xz * 1.1 + wpos.y * 0.9) * 0.5 + sn_noise(side * 2.7) * 0.5;
	col *= 0.80 + 0.36 * grit;
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.06;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// air between: blue-gold haze, thickest low down
	float k = 1.0 - exp(-dist * (0.00105 + 0.0042 * fade));
	k = clamp(k + 0.25 * exp(-max(wpos.y, 0.0) * 0.022) * smoothstep(250.0, 900.0, dist), 0.0, 0.97);
	float toward = max(dot(normalize(wpos - CAMERA_POSITION_WORLD), sun_dir), 0.0);
	vec3 lit_air = mix(air, sun_col, 0.75 * pow(toward, 3.0)) * (1.0 + 0.55 * pow(toward, 6.0));
	// only the mountains may melt into the air; a plateau always stays a solid thing in front of the sky
	float most = far > 0.7 ? 0.97 : 0.66;
	FOG = vec4(lit_air, clamp(k + 0.22 * pow(toward, 4.0) * smoothstep(300.0, 900.0, dist), 0.0, most));
}
