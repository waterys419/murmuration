shader_type spatial;
#include "res://shaders/snow_fx.gdshaderinc"
void fragment() {
	ALBEDO = sn_lin(max(COLOR.rgb, vec3(0.0))) * (0.8 + 0.4 * sn_noise(UV2 * 9.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	BACKLIGHT = vec3(0.25, 0.17, 0.08);
}
