shader_type fog;
// Dust hanging over the town: thick near the ground, gone above the roofs, in slow patches.
uniform float thick = 0.02;
uniform vec3 tint : source_color = vec3(0.95, 0.78, 0.56);
uniform sampler3D clouds : repeat_enable;
uniform float clock = 0.0;
void fog() {
	float n = texture(clouds, WORLD_POSITION * vec3(0.022, 0.05, 0.022) + vec3(clock * 0.01, 0.0, clock * 0.004)).r;
	float h = exp(-max(WORLD_POSITION.y, 0.0) / 5.5);
	DENSITY = thick * h * smoothstep(0.28, 0.78, n) * 1.6 * smoothstep(0.0, 6.0, -SDF);
	ALBEDO = tint;
}
