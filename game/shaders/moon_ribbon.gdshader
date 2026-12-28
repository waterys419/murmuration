shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The soft ribbon of light behind whoever you fly. path: where it was, newest first; w is how old.
uniform vec4 path[26];
uniform float count = 24.0;
uniform float life = 1.6;
uniform float wide = 0.55;
uniform float strength = 1.0;
uniform float glow_scale = 1.0;
uniform vec3 near_col = vec3(1.0);
uniform vec3 far_col = vec3(1.0);
uniform float dusty = 0.0;
varying float age;
varying float near;
varying float across;

vec4 bend(float u) {
	float f = clamp(u, 0.0, count - 1.0001);
	int i = int(f);
	float t = f - float(i);
	vec4 a = path[max(i - 1, 0)];
	vec4 b = path[i];
	vec4 c = path[i + 1];
	vec4 d = path[min(i + 2, int(count))];
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	float u = UV.x * (count - 0.01);
	vec4 p = bend(u);
	vec3 way = bend(min(u + 0.3, count - 0.01)).xyz - bend(max(u - 0.3, 0.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - p.xyz;
	vec3 side = cross(way, to);
	side = dot(side, side) > 0.000001 ? normalize(side) : vec3(0.0);
	age = clamp(p.w / life, 0.0, 1.0);
	float w = wide * (dusty > 0.5 ? 0.44 + 0.56 * age : 1.0 - 0.55 * age);
	near = smoothstep(2.5, 11.0, length(to));  // it never sweeps across your eyes
	across = UV.y * 2.0 - 1.0;
	vec3 at = p.xyz + side * across * w * 0.5;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float a = clamp(age, 0.0, 1.0);
	float body = max(1.0 - across * across, 0.0);
	body *= body;
	float k = pow(max(1.0 - a, 0.0), 1.7) * smoothstep(0.0, 0.05, a) * body * near;
	if (dusty > 0.5) {
		// A gauzy wake with fine meandering threads between the sparks.
		float thread = across * 11.0 + 0.84 * sin(14.0*a + across*3.0);
		float drift = 0.5 + 0.5 * sin(a*64.0 + across*11.0);
		k *= 0.052 + (0.13 + 0.28*drift) * pow(abs(cos(thread)), 26.0);
	}
	ALBEDO = mix(near_col, far_col, smoothstep(0.0, 0.8, a)) * k * strength * mix(0.45, 1.0, glow_scale);
}
