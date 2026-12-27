shader_type spatial;
render_mode cull_disabled;
// The sheriff. UV.x: 0 skin, 1 cloth, 2 the vest (open in front), 6 polished metal, 9 leather,
// 10 hair, 12 an eye, 13 hat felt. UV2 is where a point is when he stands still: z and y.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float fill = 0.26;
uniform vec3 fill_col : source_color = vec3(1.0, 0.89, 0.75);
uniform float blink = 0.0;
varying flat int kind;
void vertex() {
	kind = int(UV.x + 0.5);
}
void fragment() {
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0)));
	float rough = 0.85;
	float spec = 0.15;
	vec3 shine = vec3(0.0);
	if (kind == 2 && UV2.x < 0.0) {
		// open down the front, closing toward the lowest button
		float gap = 0.030 + 0.062 * smoothstep(1.12, 1.42, UV2.y) + 0.05 * smoothstep(1.10, 1.03, UV2.y);
		if (abs(UV.y) < gap) {
			discard;
		}
		col *= 1.0 + 0.7 * (1.0 - smoothstep(0.0, 0.006, abs(UV.y) - gap));  // the stitched edge
	}
	if (kind == 0) {
		rough = 0.62;
		spec = 0.25;
		col *= 0.95 + 0.08 * sn_noise(UV2 * 60.0);
	} else if (kind == 1 || kind == 2) {
		float weave = sn_noise(UV2 * vec2(260.0, 90.0)) * 0.5 + sn_noise(UV2 * vec2(18.0, 7.0)) * 0.5;
		col *= 0.80 + 0.36 * weave;
		// soft folds
		col *= 0.90 + 0.16 * sn_noise(UV2 * vec2(9.0, 22.0));
	} else if (kind == 6) {
		rough = 0.25;
		spec = 0.6;
	} else if (kind == 9) {
		col *= 0.80 + 0.35 * sn_noise(UV2 * 30.0);
		rough = 0.55;
		spec = 0.3;
	} else if (kind == 13) {
		col *= 0.90 + 0.16 * sn_noise(UV2 * 14.0);
		rough = 0.95;
	}
	if (kind == 12) {
		float a = UV2.x;
		float b = UV2.y;
		float top = mix(0.44 - 0.52 * a * a, -0.42 + 0.35 * a * a, blink);
		float low = -0.60 + 0.52 * a * a;
		float open = smoothstep(-0.05, 0.05, top - b) * smoothstep(-0.05, 0.05, b - low);
		float r = length(vec2(a * 1.20, b));
		vec3 white = vec3(0.72, 0.68, 0.62) * (0.62 + 0.38 * smoothstep(0.75, 0.2, b));
		vec3 iris = mix(vec3(0.06, 0.028, 0.014), vec3(0.26, 0.13, 0.055), smoothstep(0.30, -0.35, b));
		vec3 ball = mix(iris, white, smoothstep(0.50, 0.56, r));
		ball = mix(vec3(0.008), ball, smoothstep(0.20, 0.26, r));
		vec3 lid = mix(col, vec3(0.16, 0.07, 0.045), 0.35 + 0.5 * smoothstep(0.10, 0.0, abs(b - top)));
		col = mix(lid, ball, open);
		rough = mix(0.6, 0.12, open);
		spec = mix(0.25, 0.5, open);
		shine = open * fill_col * (0.18 + 1.5 * fill) * (1.0 - smoothstep(0.08, 0.15, length(vec2(a - 0.12, b - 0.20))));
	}
	col = mix(col, vec3(0.42, 0.30, 0.18), clamp(COLOR.a, 0.0, 1.0) * (kind == 12 ? 0.0 : 0.32));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	vec3 n = normalize(NORMAL);
	float edge = pow(clamp(1.0 - dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = (col + 0.03) * fill_col * edge * fill + col * fill_col * fill * 0.6 + shine;
}
