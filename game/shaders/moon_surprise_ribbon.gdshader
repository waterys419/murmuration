shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 四条极光绸带。path：四段各二十四个节点，最新的在前，w 是年龄（秒）。
uniform vec4 path[96];
uniform float clock = 0.0;
uniform float glow_scale = 1.0;
uniform float boost = 1.0;
varying float age;
varying float across;
varying flat float who;
varying float near;

vec4 node(int k, int i) {
	return path[k * 24 + clamp(i, 0, 23)];
}
vec4 bend(int k, float u) {
	float f = clamp(u, 0.0, 22.9999);
	int i = int(f);
	float t = f - float(i);
	vec4 a = node(k, i - 1);
	vec4 b = node(k, i);
	vec4 c = node(k, i + 1);
	vec4 d = node(k, i + 2);
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	int k = int(UV2.x + 0.5);
	who = UV2.x;
	float u = UV.x * 22.99;
	vec4 p = bend(k, u);
	vec3 way = bend(k, min(u + 0.35, 22.99)).xyz - bend(k, max(u - 0.35, 0.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - p.xyz;
	vec3 side = cross(way, to);
	side = dot(side, side) > 0.00001 ? normalize(side) : vec3(0.0);
	age = clamp(p.w / 4.8, 0.0, 1.0);
	// 越老越宽，慢慢舒展飘荡
	float wide = UV2.y * (1.0 + 0.85 * smoothstep(0.0, 0.8, age)) * smoothstep(0.0, 0.03, age);
	near = smoothstep(4.0, 17.0, length(to));
	across = UV.y * 2.0 - 1.0;
	vec3 at = p.xyz + side * across * wide * 0.5;
	at.y += sin(p.w * 1.9 + who * 1.7 + clock * 0.5) * 0.55 * age;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float g = clamp(age, 0.0, 1.0);
	float y = clamp(across * 0.5 + 0.5, 0.0, 1.0);
	float body = pow(max(sin(y * PI), 0.0), 1.6);
	float threads = 0.62 + 0.38 * sin(y * 15.0 + g * 9.0 - clock * 1.2);
	threads *= 0.82 + 0.18 * sin(y * 41.0 - g * 11.0 + clock * 0.7 + who);
	vec3 col = mix(vec3(0.020, 0.870, 0.580), vec3(0.750, 0.095, 0.980), smoothstep(0.10, 0.42, g));
	col = mix(col, vec3(1.0, 0.635, 0.130), smoothstep(0.50, 0.82, g));
	float fade = smoothstep(0.0, 0.06, g) * pow(max(1.0 - g, 0.0), 1.6) * body * threads * near;
	ALBEDO = col * fade * 0.50 * glow_scale * boost;
}
