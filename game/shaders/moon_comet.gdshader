shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A small comet: a bright ball, and a tail that curves back along the way it came.
// When a wish wakes it, the tail turns gold, pink and teal.
uniform float core = 0.0;
uniform float orbit = 128.0;
uniform float angle = 0.0;
uniform float wish = 0.0;
uniform float glow_scale = 1.0;
varying vec3 at;
varying vec3 mid;

vec3 spot(float a) {
	return vec3(cos(a) * orbit * 0.94, 0.0, sin(a) * orbit * 1.06);
}
void vertex() {
	mid = MODEL_MATRIX[3].xyz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (core < 0.5) {
		float back = UV.x * 26.0 / orbit;
		vec3 here = mid + spot(angle - back) - spot(angle);
		vec3 way = normalize(spot(angle - back + 0.01) - spot(angle - back - 0.01));
		vec3 to = normalize(CAMERA_POSITION_WORLD - here);
		vec3 side = normalize(cross(way, to) + vec3(0.0, 0.0001, 0.0));
		float wide = mix(0.7, 3.2, UV.x) * (1.0 + 0.25 * wish);
		at = here + side * (UV.y - 0.5) * wide;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	vec2 uv = clamp(UV, 0.0, 1.0);  // smoothed edges can reach a hair past the end
	vec3 col;
	if (core > 0.5) {
		vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 n = normalize(at - mid);
		float f = max(dot(n, normalize(CAMERA_POSITION_WORLD - at)), 0.0);
		col = mix(vec3(0.80, 0.96, 1.0), vec3(1.0, 0.70, 0.18), wish * 0.6) * (0.5 + 1.1 * pow(f, 1.5));
	} else {
		float across = 1.0 - pow(abs(uv.y * 2.0 - 1.0), 1.4);
		float thread = 0.75 + 0.25 * sin(uv.y * 21.0 + uv.x * 5.0);
		vec3 cold = mix(vec3(0.147, 0.776, 1.0), vec3(0.665, 0.216, 1.0), uv.x);
		vec3 warm = uv.x < 0.45 ? mix(vec3(1.0, 0.68, 0.15), vec3(1.0, 0.2, 0.5), uv.x / 0.45) : mix(vec3(1.0, 0.2, 0.5), vec3(0.05, 0.9, 0.7), (uv.x - 0.45) / 0.55);
		col = mix(cold, warm, wish) * across * thread * pow(1.0 - uv.x, 1.6) * (0.75 + 0.75 * wish);
		col += vec3(0.8, 0.95, 1.0) * exp(-uv.x * 18.0) * across * 0.8;
	}
	ALBEDO = col * mix(0.5, 1.0, glow_scale);
}
