shader_type spatial;
render_mode cull_disabled;
varying float up;
varying float seed;
void vertex() {
	up = VERTEX.y;
	seed = INSTANCE_CUSTOM.r;
	VERTEX.xz += vec2(0.16, 0.05) * up * up * (0.6 + seed);
	NORMAL = normalize(vec3(NORMAL.x * 0.3, 1.0, NORMAL.z * 0.3));
}
void fragment() {
	ALBEDO = mix(vec3(0.2, 0.125, 0.045), mix(vec3(0.6, 0.42, 0.17), vec3(0.72, 0.56, 0.28), seed), clamp(up * 1.6, 0.0, 1.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	BACKLIGHT = vec3(0.5, 0.33, 0.13);
}
