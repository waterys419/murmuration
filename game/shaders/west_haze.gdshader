shader_type fog;
// Dust hanging over the town: thick near the ground, gone above the roofs, in slow patches. The
// low sun shining through it between the houses is what makes the beams of light.
#include "res://shaders/west_space.gdshaderinc"
uniform float thick = 0.0128;
uniform float tall = 5.5;
uniform vec3 tint : source_color = vec3(0.95, 0.78, 0.56);
uniform sampler3D clouds : repeat_enable;
uniform float drift = 0.0;
uniform vec3 half_size = vec3(150.0, 54.0, 240.0);
void fog() {
	vec3 p = in_town(WORLD_POSITION);
	float n = texture(clouds, p * vec3(0.022, 0.05, 0.022) - vec3(drift * 0.0205, 0.0, drift * 0.0075)).r;
	float h = exp(-max(p.y, 0.0) / tall);
	vec3 e = (half_size - abs(WORLD_POSITION - OBJECT_POSITION)) / 40.0;
	float out_of_town = smoothstep(26.0, 60.0, abs(p.x));  // thinner over the open prairie
	DENSITY = thick * (1.0 - 0.6 * out_of_town) * h * smoothstep(0.28, 0.78, n) * 1.6 * clamp(min(e.x, e.z), 0.0, 1.0);
	ALBEDO = tint;
}
