shader_type spatial;
render_mode cull_disabled;
// Dry prairie grass and grey sage. It leans with the wind.
uniform float clock = 0.0;
uniform float wind = 0.4;
varying float up;
varying float seed;
varying float sage;
void vertex() {
	up = VERTEX.y;
	seed = INSTANCE_CUSTOM.r;
	sage = COLOR.r;
	vec3 at = MODEL_MATRIX[3].xyz;
	float wave = sin(clock * 1.7 - at.x * 0.10 - at.z * 0.04 + seed * 1.5) * 0.6 + sin(clock * 3.1 - at.x * 0.21 + seed * 6.0) * 0.4;
	vec2 lean = vec2(0.94, 0.34) * (0.10 + (0.30 + 0.22 * wave) * wind) * up * up * (1.2 - 0.8 * sage) * (0.6 + seed);
	VERTEX.xz += (inverse(mat3(MODEL_MATRIX)) * vec3(lean.x, 0.0, lean.y)).xz * 1.8;
	NORMAL = normalize(vec3(NORMAL.x * 0.3, 1.0, NORMAL.z * 0.3));
}
void fragment() {
	vec3 grass = mix(vec3(0.2, 0.125, 0.045), mix(vec3(0.6, 0.42, 0.17), vec3(0.72, 0.56, 0.28), seed), clamp(up * 1.6, 0.0, 1.0));
	vec3 bush = mix(vec3(0.10, 0.085, 0.06), mix(vec3(0.30, 0.29, 0.20), vec3(0.38, 0.35, 0.25), seed), clamp(up * 2.4, 0.0, 1.0));
	ALBEDO = mix(grass, bush, sage);
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	BACKLIGHT = mix(vec3(0.5, 0.33, 0.13), vec3(0.12, 0.11, 0.07), sage);
}
