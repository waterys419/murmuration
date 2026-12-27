shader_type spatial;
render_mode unshaded, fog_disabled;
// The Earth, always in the north: seas, land, ice and slow white cloud, with a blue edge of air.
#include "res://shaders/moon_light.gdshaderinc"
uniform float drift = 0.0;  // how far the clouds have moved; the ball itself never turns
varying vec3 n0;

float fbm4(vec3 p) {
	return noise3(p) * 0.5 + noise3(p * 2.03 + 1.7) * 0.26 + noise3(p * 4.1 + 9.2) * 0.14 + noise3(p * 8.3 + 4.4) * 0.07 + noise3(p * 17.0) * 0.03;
}
void vertex() {
	n0 = NORMAL;
}
void fragment() {
	vec3 n = normalize(n0);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// lean the ball, so its poles are not straight up
	vec3 g = vec3(n.x * 0.92 + n.y * 0.39, n.y * 0.92 - n.x * 0.39, n.z);
	float land = fbm4(g * 2.1 + vec3(4.7, 1.3, 8.2));
	float high = fbm4(g * 5.0 + 17.0);
	float shore = smoothstep(0.525, 0.54, land);
	vec3 sea = mix(srgb(vec3(0.106, 0.392, 0.784)) * 0.55, srgb(vec3(0.184, 0.643, 0.851)), smoothstep(0.44, 0.535, land));
	float dry = smoothstep(0.5, 0.62, high + (0.25 - abs(abs(g.y) - 0.32)) * 0.5);
	vec3 soil = mix(srgb(vec3(0.235, 0.478, 0.322)), srgb(vec3(0.69, 0.608, 0.431)), dry) * (0.75 + 0.5 * high);
	vec3 col = mix(sea, soil, shore);
	float ice = smoothstep(0.80, 0.88, abs(g.y) + (high - 0.5) * 0.16);
	col = mix(col, vec3(0.80, 0.88, 0.95), ice);
	// bands of cloud, pulled out along the wind and curled at the edges
	vec3 w = g + vec3(noise3(g * 3.0 + 5.0), 0.0, noise3(g * 3.0 + 25.0)) * 0.35;
	float turn = drift * 0.35;
	w = vec3(w.x * cos(turn) - w.z * sin(turn), w.y * 2.1, w.x * sin(turn) + w.z * cos(turn));
	float cloud = smoothstep(0.50, 0.70, fbm4(w * 2.6 + 31.0) + 0.06 * sin(g.y * 14.0));
	float day = smoothstep(-0.15, 0.25, dot(n, sun_dir));
	vec3 lit = mix(col, srgb(vec3(0.941, 0.969, 1.0)), cloud * 0.88) * (0.06 + 1.05 * max(dot(n, sun_dir), 0.0)) ;
	// the sun shining back off the sea
	float glint = pow(max(dot(reflect(-sun_dir, n), view), 0.0), 26.0);
	lit += vec3(1.0, 0.93, 0.8) * glint * 0.35 * (1.0 - shore) * (1.0 - cloud);
	// a few soft city lights on the night side
	float towns = smoothstep(0.66, 0.80, noise3(g * 46.0)) * smoothstep(0.45, 0.6, noise3(g * 9.0)) * shore * (1.0 - cloud);
	lit += srgb(vec3(1.0, 0.824, 0.502)) * towns * (1.0 - day) * 0.18;
	lit += vec3(0.003, 0.007, 0.018) * (1.0 - day);
	float edge = pow(clamp(1.0 - dot(n, view), 0.0, 1.0), 3.2);
	lit += srgb(vec3(0.361, 0.761, 1.0)) * edge * (0.10 + 0.95 * day);
	ALBEDO = lit;
}
