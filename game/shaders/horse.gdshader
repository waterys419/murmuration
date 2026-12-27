shader_type spatial;
#include "res://shaders/snow_fx.gdshaderinc"
// Hide, hair and leather. UV.x: 0 hide, 12 an eye, 9 leather, 10 hair, 11 the woven blanket, 6 polished.
// COLOR.a is how dusty he is there; UV2 is where a point of the hide is when he stands still.
uniform vec3 flow = vec3(0.0);  // the wind of his own running, for mane and tail
uniform float clock = 0.0;
uniform float fill = 0.26;  // warm light thrown back up by the sunny street
uniform vec3 fill_col : source_color = vec3(1.0, 0.89, 0.75);
uniform float blink = 0.0;  // 1 when his eyes are shut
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
		// soft darker hair round his eyes
		float ring = length((UV2 - vec2(-1.158, 1.848)) * vec2(1.0, 1.1));
		col = mix(col, vec3(0.075, 0.032, 0.02), 0.45 * (1.0 - smoothstep(0.03, 0.075, ring)));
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
	vec3 shine = vec3(0.0);
	float lit = 1.0;
	if (kind == 12) {
		float a = UV2.x;
		float b = UV2.y;
		float top = mix(0.54 - 0.50 * a * a, -0.50 + 0.38 * a * a, blink);
		float low = -0.76 + 0.62 * a * a;
		float open = smoothstep(-0.03, 0.03, top - b) * smoothstep(-0.03, 0.03, b - low);
		vec3 lid = mix(col, vec3(0.03, 0.018, 0.014), 0.55);
		float r = length(vec2(a * 0.92, b));
		// deep brown, warmer toward the bottom where the light comes through
		float ray = sn_noise(vec2(atan(b, a) * 9.0, r * 3.0));
		vec3 brown = mix(vec3(0.016, 0.007, 0.004), vec3(0.085, 0.032, 0.012), smoothstep(0.45, -0.55, b) * (0.7 + 0.5 * ray));
		brown = mix(brown, vec3(0.03, 0.013, 0.008), smoothstep(0.62, 0.88, r));
		float pupil = 1.0 - smoothstep(0.85, 1.15, length(vec2(a / 0.50, (b + 0.04) / 0.34)));
		brown = mix(brown, vec3(0.006, 0.004, 0.006), pupil * 0.93);
		col = mix(lid, brown, open);
		rough = mix(0.7, 0.06, open);
		spec = mix(0.3, 0.32, open);
		lit = 1.0 - 0.8 * open;
		// a light in his eye, always
		float spark = 1.0 - smoothstep(0.12, 0.20, length(vec2(a - 0.16, (b - 0.17) * 1.1)));
		float second = 1.0 - smoothstep(0.03, 0.09, length(vec2(a + 0.22, b + 0.24)));
		shine = open * (fill_col * (0.22 + 1.9 * fill) * spark + fill_col * fill * 0.7 * second);
	}
	col = mix(col, vec3(0.30, 0.20, 0.11), clamp(COLOR.a, 0.0, 1.0) * 0.5);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	vec3 n = normalize(NORMAL);
	// the bright dusty air catches the edge of his coat
	float edge = pow(clamp(1.0 - dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	EMISSION = ((col + 0.03) * fill_col * edge * fill * 1.3 + col * fill_col * fill * (0.7 - 0.3 * up)) * lit + shine;
}
