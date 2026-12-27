shader_type spatial;
#include "res://shaders/snow_fx.gdshaderinc"
// Hide, hair and leather. UV.x: 0 hide, 9 leather, 10 hair, 11 the woven blanket, 6 polished.
// COLOR.a is how dusty he is there; UV2 is where a point of the hide is when he stands still.
uniform vec3 flow = vec3(0.0);  // the wind of his own running, for mane and tail
uniform float clock = 0.0;
uniform float fill = 0.26;  // warm light thrown back up by the sunny street
uniform vec3 fill_col : source_color = vec3(1.0, 0.89, 0.75);
varying flat int kind;
void vertex() {
	kind = int(UV.x + 0.5);
	if (kind == 10) {
		float free_ = UV.y * UV.y;
		float k = VERTEX.y * 9.0 + VERTEX.z * 5.0 + float(VERTEX_ID / 25) * 0.7;
		float w = 0.35 + length(flow) * 1.6;
		VERTEX += flow * free_ + vec3(sin(clock * 5.0 + k), 0.4 * sin(clock * 7.3 + k * 1.7), sin(clock * 6.1 + k * 1.3)) * 0.012 * free_ * w;
	}
}
void fragment() {
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0)));
	float rough = 0.7;
	float spec = 0.3;
	if (kind == 0) {
		float fur = sn_noise(UV2 * vec2(38.0, 130.0)) * 0.5 + sn_noise(UV2 * 6.0) * 0.5;
		col *= 0.86 + 0.28 * fur;
	} else if (kind == 11) {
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
	col = mix(col, vec3(0.30, 0.20, 0.11), clamp(COLOR.a, 0.0, 1.0) * 0.5);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	vec3 n = normalize(NORMAL);
	// the bright dusty air catches the edge of his coat
	float edge = pow(clamp(1.0 - dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	EMISSION = (col + 0.03) * fill_col * edge * fill * 1.3 + col * fill_col * fill * (0.7 - 0.3 * up);
}
