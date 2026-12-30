shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Her seven long tail feathers. They follow the way she flew, so they draw every turn into the air.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D path : filter_nearest, repeat_disable;
uniform float gap = 0.0;  // from her to the first place of the path
uniform float step_ = 0.28;
uniform vec3 right = vec3(1.0, 0.0, 0.0);
uniform float clock = 0.0;
uniform float quiet = 0.0;
uniform float form = 1.0;
uniform float size = 1.0;
uniform float sag = 0.0;
varying flat float seed;
varying flat float long_;

vec3 at(float s) {
	if (s < gap) { return mix(texelFetch(path, ivec2(0, 0), 0).xyz, texelFetch(path, ivec2(1, 0), 0).xyz, s / max(gap, 0.0001)); }
	float f = 1.0 + (s - gap) / step_;
	int i = int(min(f, 125.0));
	return mix(texelFetch(path, ivec2(i, 0), 0).xyz, texelFetch(path, ivec2(i + 1, 0), 0).xyz, clamp(f - float(i), 0.0, 1.0));
}
float broad(float v) {
	// a thin stalk with a long soft fringe, and an eye near its end
	return 0.030 + 0.020 * smoothstep(0.0, 0.3, v) + 0.040 * smoothstep(0.66, 0.86, v) * (1.0 - smoothstep(0.88, 1.0, v));
}
void vertex() {
	float v = UV.y;
	seed = UV2.y;
	long_ = UV2.x;
	float s = v * long_ * size;
	float fan = VERTEX.x;
	vec3 p = (at(s) + at(max(s - 0.4, 0.0)) + at(s + 0.4)) / 3.0;
	if (v <= 0.0) { p = at(0.0); }
	vec3 way = normalize(at(max(s - 0.5, 0.0)) - at(s + 0.5) + vec3(0.0, 0.0002, 0.0));
	vec3 side = normalize(right - way * dot(right, way) + vec3(0.00001));
	vec3 up = cross(side, way);
	float t = clock * mix(1.0, 0.5, quiet);
	float wave = sin(v * 7.0 - t * 2.1 + seed * 6.3 + fan) * v;
	p += side * (fan * (0.045 + 0.34 * v * (1.0 - 0.35 * v)) * 1.9 + wave * 0.40) * size;
	p += up * (cos(v * 5.2 - t * 1.7 + seed * 9.0) * v * 0.42 - (0.03 * fan * fan) * v) * size;
	p.y -= sag * v * v * 1.6 * size;
	float roll = 0.5 * sin(v * 4.0 - t * 1.1 + seed * 20.0) * v;
	VERTEX = p + (side * cos(roll) + up * sin(roll)) * UV.x * broad(v) * 6.9 * size;
}
void fragment() {
	float u = UV.x;
	float v = UV.y;
	float edge = abs(u);
	float t = clock * mix(1.0, 0.5, quiet);
	float n1 = sn_noise(vec2(u * 2.0 + seed * 30.0, v * 26.0 - t * 1.5));
	float n2 = sn_noise(vec2((v * long_ - edge * 0.35) * 9.0, seed * 50.0 + step(0.0, u) * 9.0));
	// the fringe is loose, the stalk is not
	float open_ = smoothstep(0.0, 0.25, v) * (1.0 - smoothstep(0.68, 0.80, v) * 0.75);
	if (edge > mix(1.0, 0.30 + 0.75 * n2, open_)) { discard; }
	float end = smoothstep(0.86, 1.0, v + edge * edge * 0.07);
	if (end > n1 * 0.8 + 0.30 * n2 + 0.06) { discard; }
	if (v > form * 1.15 - 0.1 * n1) { discard; }
	vec3 gold = vec3(0.95, 0.40, 0.055);
	vec3 rose = vec3(0.86, 0.105, 0.075);
	vec3 deep = vec3(0.34, 0.010, 0.018);
	vec3 col = mix(gold, rose, smoothstep(0.05, 0.55, v + (n1 - 0.5) * 0.15));
	col = mix(col, deep, smoothstep(0.45, 0.85, v + (n1 - 0.5) * 0.2));
	col *= 0.40 + 0.75 * n2;
	float run = 0.5 + 0.5 * sin(v * 16.0 - t * 2.4 + seed * 6.3);
	col += vec3(1.0, 0.50, 0.12) * exp(-u * u * 40.0) * (0.35 + 0.65 * run) * (1.0 - 0.4 * v);
	// the eye: a gold ring, rose inside it, and a blue heart
	vec2 e = vec2(u * 1.05, (v - 0.845) * mix(7.5, 14.0, step(0.845, v)));
	float r = length(e) + (n2 - 0.5) * 0.16;
	float on = smoothstep(1.0, 0.55, r);
	vec3 eye = mix(vec3(0.030, 0.085, 0.50), vec3(0.40, 0.014, 0.035), smoothstep(0.14, 0.44, r));
	eye = mix(eye, vec3(0.92, 0.27, 0.040), smoothstep(0.46, 0.80, r));
	col = mix(col, eye * (0.6 + 0.7 * n2), on * 0.85);
	// and a little blue at the very end
	col = mix(col, vec3(0.05, 0.16, 0.85), smoothstep(0.90, 0.98, v) * 0.75);
	ALBEDO = col * 1.22;
}
