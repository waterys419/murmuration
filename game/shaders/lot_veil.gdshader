shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// The light her tail leaves in the air: a thin curtain that hangs where she flew, waves a little, and fades.
#include "res://shaders/snow_fx.gdshaderinc"
uniform sampler2D path : filter_nearest, repeat_disable;
uniform float clock = 0.0;
uniform float quiet = 0.0;
uniform float strength = 1.0;
varying float age;
varying float along;
varying flat float layer;
varying float near;

void vertex() {
	int i = int(UV.y + 0.5);
	vec4 a = texelFetch(path, ivec2(i, 0), 0);
	vec4 b = texelFetch(path, ivec2(max(i - 1, 0), 0), 0);
	vec4 c = texelFetch(path, ivec2(min(i + 1, 71), 0), 0);
	age = clock - a.w;
	layer = VERTEX.x;
	along = a.w;
	vec3 way = b.xyz - c.xyz + vec3(0.0001, 0.0, 0.0);
	vec3 to = CAMERA_POSITION_WORLD - a.xyz;
	vec3 side = normalize(cross(way, to) + vec3(0.00001));
	float t = clock * mix(1.0, 0.5, quiet);
	vec3 p = a.xyz + side * layer * (0.5 + age * 0.22);
	p += side * sin(a.w * 1.9 + t * 0.6 + layer * 2.0) * min(age, 4.0) * 0.16;
	p += side * (UV.x - 0.5) * (1.3 + age * 0.62);
	p.y += sin(a.w * 1.3 + t * 0.5) * 0.25 - age * 0.10;
	near = smoothstep(4.0, 16.0, length(to));
	// only pieces that belong together
	if (age > 40.0 || c.w < a.w - 1.0 && i < 71 && clock - c.w > 40.0) { p = a.xyz; age = 99.0; }
	VERTEX = p;
}
void fragment() {
	float y = UV.x;
	float n = sn_noise(vec2(along * 2.6 + layer * 7.0, y * 1.2 - clock * 0.10)) * 0.65 + sn_noise(vec2(along * 9.0 - layer * 3.0, clock * 0.15)) * 0.35;
	float body = smoothstep(0.0, 0.5, y) * smoothstep(1.0, 0.5, y);
	float fade = smoothstep(0.0, 0.5, age) * pow(clamp(1.0 - age / 8.2, 0.0, 1.0), 1.4);
	vec3 col = mix(vec3(1.0, 0.44, 0.10), vec3(0.95, 0.15, 0.17), smoothstep(0.0, 4.5, age + (y - 0.5) * 2.0));
	col = mix(col, vec3(0.30, 0.18, 0.75), smoothstep(4.0, 8.0, age) * 0.7);
	ALBEDO = col * body * fade * smoothstep(0.18, 0.85, n) * 0.24 * strength * near;
}
