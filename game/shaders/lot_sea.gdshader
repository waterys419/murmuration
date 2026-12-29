shader_type spatial;
render_mode cull_back;
// The sea in the tank: real water, a metre deep. It gives every light back in long broken streaks.
#include "res://shaders/lot_state.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float t = flick * 0.5;
	float h1 = sn_noise(p * vec2(0.5, 1.3) + vec2(t * 0.8, 0.0)) + 0.5 * sn_noise(p * vec2(1.7, 3.1) - vec2(t, t * 0.4));
	float h2 = sn_noise(p * vec2(0.5, 1.3) + vec2(t * 0.8 + 0.3, 0.0)) + 0.5 * sn_noise(p * vec2(1.7, 3.1) - vec2(t - 0.3, t * 0.4));
	float far = 1.0 / (1.0 + distance(wpos, CAMERA_POSITION_WORLD) * 0.030);
	h1 = mix(0.72, h1, far);
	vec3 n = normalize(vec3((h1 - h2) * 0.9 * far, 1.0, (h1 - 0.75) * 0.22));
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	float fres = 0.04 + 0.96 * pow(1.0 - max(dot(-v, n), 0.0), 5.0);
	vec2 dir = r.xz / max(length(r.xz), 0.05);
	vec3 sum = vec3(0.0);
	for (int k = 1; k <= 6; k++) {
		float d = float(k * k) * 1.8;
		vec4 g = glow_at((p + dir * d) / SPAN + 0.5);
		sum += g.rgb * (1.0 - float(k) * 0.09);
	}
	ALBEDO = vec3(0.006, 0.014, 0.024);
	EMISSION = sum * (0.05 + 0.30 * fres) * (0.55 + 0.9 * h1 * h1 * 0.6) + vec3(0.010, 0.018, 0.040) * fres * 2.0;
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
