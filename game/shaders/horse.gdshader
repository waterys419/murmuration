shader_type spatial;
#include "res://shaders/snow_fx.gdshaderinc"
// Hide, hair and leather. UV.x: 9 hide or leather, 10 hair, 11 the woven blanket, 6 polished.
varying vec3 op;
void vertex() {
	op = VERTEX;
	if (!(dot(NORMAL, NORMAL) > 0.01)) { NORMAL = vec3(0.0, 1.0, 0.0); }
}
void fragment() {
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0)));
	int kind = int(UV.x + 0.5);
	float fur = sn_noise(op.zy * vec2(38.0, 130.0)) * 0.5 + sn_noise(op.zy * 6.0) * 0.5;
	col *= 0.86 + 0.28 * fur;
	float rough = 0.7;
	float spec = 0.3;
	if (kind == 11) {
		float band = floor(UV2.y * 9.0);
		vec3 a = mod(band, 3.0) < 1.0 ? vec3(0.27, 0.04, 0.028) : (mod(band, 3.0) < 2.0 ? vec3(0.42, 0.33, 0.2) : vec3(0.035, 0.05, 0.075));
		col = a * (0.75 + 0.35 * sn_noise(UV2 * vec2(160.0, 50.0)));
		rough = 0.95;
		spec = 0.05;
	} else if (kind == 6) {
		rough = 0.12;
		spec = 0.6;
	} else if (kind == 10) {
		rough = 0.5;
	}
	col = mix(col, vec3(0.36, 0.24, 0.13), (1.0 - smoothstep(0.1, 1.0, op.y)) * 0.35);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	// the bright dusty air catches the edge of his coat
	float edge = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = (col + 0.03) * vec3(1.0, 0.78, 0.52) * edge * 0.35;
	// warm light thrown back up by the sunny street
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION += col * vec3(1.0, 0.77, 0.53) * 0.26 * (0.7 - 0.3 * up);
}
