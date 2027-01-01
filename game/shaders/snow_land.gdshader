shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Deep snow under the night sky: soft drifts, faint blue in the hollows, nothing that sparkles fast.

uniform vec3 snow_col : source_color = vec3(0.78, 0.82, 0.92);
uniform vec3 hollow_col : source_color = vec3(0.55, 0.62, 0.8);
uniform vec3 haze_col : source_color = vec3(0.1, 0.14, 0.2);
uniform float haze = 0.002;
varying vec3 wpos;
varying float side;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = sign(MODEL_MATRIX[1].y);
}

void fragment() {
	// a little of the bank goes on below the ice, so the ice can fade out over it
	if (wpos.y * side < (side > 0.0 ? -0.45 : 0.08)) {
		discard;
	}
	// long, low drifts shaped by old wind
	float drift = vnoise(wpos.xz * vec2(0.05, 0.12)) * 0.6 + vnoise(wpos.xz * 0.4) * 0.3 + vnoise(wpos.xz * 1.7) * 0.1;
	vec3 col = mix(hollow_col, snow_col, smoothstep(0.25, 0.75, drift));
	ALBEDO = col;
	ROUGHNESS = 0.9;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.6));
}
