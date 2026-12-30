shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Feathers of fire. Each one is solid, dark at its root and bright along its shaft, with fine barbs; its
// end tears off in small flames. So wings stay wings, with every feather to be seen, and still burn.
#include "res://shaders/snow_fx.gdshaderinc"
#include "res://shaders/lot_bird.gdshaderinc"
varying flat vec2 what;
varying flat vec4 lie;
varying float far_out;
varying vec3 rest;

void vertex() {
	what = UV2;
	lie = COLOR;
	far_out = CUSTOM1.w;
	rest = VERTEX;
	VERTEX = posed(VERTEX, CUSTOM0, CUSTOM1, UV.y);
}

void fragment() {
	int k = int(what.x + 0.5);
	float seed = what.y;
	float t = clock * mix(1.0, 0.5, quiet);
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float facing = abs(dot(n, normalize(VIEW)));
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(24.0, 70.0, away);
	float u = UV.x;
	float v = UV.y;
	vec3 col = vec3(0.0);
	float there = 1.0;
	// colours: from the root to the end of a feather, for him and for her
	float o = far_out;
	vec3 deep = mix(vec3(0.022, 0.0016, 0.0006), mix(vec3(0.20, 0.030, 0.003), vec3(0.075, 0.002, 0.006), o), phoenix);
	vec3 mid = mix(vec3(0.26, 0.018, 0.0015), mix(vec3(0.72, 0.19, 0.016), vec3(0.42, 0.014, 0.014), smoothstep(0.0, 0.65, o)), phoenix);
	vec3 tip = mix(vec3(0.92, 0.120, 0.006), mix(vec3(0.95, 0.38, 0.050), vec3(0.86, 0.082, 0.048), smoothstep(0.0, 0.7, o)), phoenix);
	vec3 core = mix(vec3(1.0, 0.33, 0.035), vec3(1.0, 0.50, 0.12), phoenix);
	if (k == 1 || k == 2) {
		float flame = lie.a;
		float edge = abs(u);
		// barbs run out and forward from the shaft
		float barb = sn_noise(vec2((v * 2.2 - edge * 0.42) * (k == 1 ? 46.0 : 22.0), seed * 40.0 + edge * 2.0));
		float n1 = sn_noise(vec2(u * 2.4 + seed * 31.0, v * 5.0 - t * 1.7));
		float n2 = sn_noise(vec2(u * 5.5 - seed * 17.0, v * 11.0 - t * 3.3));
		// the end burns away into tongues
		float from = 1.0 - flame;
		float x = clamp((v - from * 0.92) / (1.0 - from * 0.92), 0.0, 1.0);
		float tongue = (n1 * 0.62 + n2 * 0.38) * 1.25 + 0.30 * (1.0 - edge) - 0.10;
		there = step(x * 1.05, tongue + 0.18 * (1.0 - x));
		// a rounded end under the flames, and a split here and there, as in any feather that is used
		float slit = smoothstep(0.90, 0.97, sn_noise(vec2(v * 9.0 - edge * 2.0, seed * 60.0 + step(0.0, u) * 7.0))) * smoothstep(0.25, 0.7, edge) * near;
		there *= 1.0 - step(0.5, slit) * step(float(k), 1.5);
		// the small ones on breast, back and neck have no dark roots, or gaps would show between them
		float down = float(k == 2) * step(abs(rest.x), 0.115) * step(lie.g, 0.01);
		float along = mix(smoothstep(0.05, 0.95, v), 0.62 + 0.30 * v, down * 0.85);
		col = mix(deep, mid, smoothstep(0.10, 0.62, along + (n1 - 0.5) * 0.30));
		col = mix(col, tip, smoothstep(0.55, 1.0, along + (n2 - 0.5) * 0.25));
		// bars, as on a real hawk
		float bar = smoothstep(0.35, 0.62, 0.5 + 0.5 * sin(v * (k == 1 ? 30.0 : 13.0) + seed * 1.6 + edge * 1.3)) * lie.g * (1.0 - smoothstep(0.75, 0.95, v)) * (1.0 - phoenix);
		col *= 1.0 - 0.62 * bar;
		col *= 0.62 + 0.66 * mix(0.5, barb, near);
		// the shaft, and a glow that runs along it to the end
		float shaft = exp(-u * u * mix(26.0, 90.0, near)) * (1.0 - smoothstep(0.80, 1.0, v));
		float run = 0.5 + 0.5 * sin(v * 5.0 - t * mix(3.2, 1.9, phoenix) + seed * 6.3 + o * 4.0);
		col += core * shaft * (0.10 + 0.45 * run) * (0.3 + 0.7 * v) * (k == 1 ? 1.0 : 0.45);
		// thin bright edges, so that each one stands off from the next
		col += tip * smoothstep(0.72, 1.0, edge) * (0.10 + 0.22 * run) * (0.25 + 0.75 * v);
		col += mix(tip, core, 0.5) * x * (k == 1 ? 1.05 : 0.22) * (0.5 + 0.9 * n2);
		// under the other feathers it is darker
		col *= mix(mix(0.30, 1.0, smoothstep(0.0, 0.55, v)), 1.0, max(lie.r * 0.55, down * 0.92));
		if (phoenix > 0.5) {
			// rose along the middle of the wing, and a little blue at the very ends
			float blue = smoothstep(0.55, 1.0, o) * smoothstep(0.66, 0.98, v) * step(float(k), 1.5);
			col = mix(col, vec3(0.045, 0.16, 0.95) * (0.6 + 0.9 * n2), blue * 0.80);
			col = mix(col, col * vec3(1.04, 0.78, 1.10), 0.60 * smoothstep(0.15, 0.45, o) * smoothstep(0.85, 0.5, o));
		}
	} else if (k == 0) {
		// the fine down of the body: short soft strokes that lie back, with only a hint of rows under them
		float back = rest.z + 0.010 * sn_noise(vec2(u * 40.0, rest.z * 30.0));
		float hair = sn_noise(vec2(u * 95.0 + 6.0 * sn_noise(vec2(u * 12.0, back * 20.0)), back * 34.0));
		float tuft = sn_noise(vec2(u * 34.0, back * 62.0 - t * 0.5));
		float glim = sn_noise(vec2(u * 9.0, rest.z * 16.0 - t * 1.1));
		col = mix(mid, tip, 0.18 + 0.62 * mix(0.5, hair * 0.55 + tuft * 0.45, near) + 0.25 * (glim - 0.4)) * mix(0.66, 0.85, phoenix);
		col = mix(col, deep, smoothstep(0.52, 0.22, tuft * 0.6 + hair * 0.4) * 0.55 * near);
		col += core * smoothstep(0.66, 0.92, tuft) * 0.10 * near;
		// darker over the back and the crown, brighter at the throat and the breast
		float top = abs(u * 2.0 - 1.0);
		col *= mix(1.18, 0.62, smoothstep(0.35, 0.95, top) * (1.0 - 0.6 * phoenix));
		if (phoenix < 0.5 && rest.z < -0.22) {
			// a dark cap, and the dark stroke behind the eye that every falcon and hawk wears
			vec2 e = vec2(rest.z + 0.326, rest.y - 0.064);
			float mask = smoothstep(0.019, 0.006, abs(e.y + e.x * 0.30 - 0.004)) * smoothstep(-0.030, -0.004, e.x) * smoothstep(0.085, 0.040, e.x);
			float beard = smoothstep(0.013, 0.004, abs(e.x + 0.004 + e.y * 0.25)) * smoothstep(-0.050, -0.030, e.y) * smoothstep(0.004, -0.006, e.y);
			col = mix(col, deep * 1.6, clamp(mask * 0.85 + beard * 0.8, 0.0, 0.92));
		}
		col += tip * pow(1.0 - facing, 2.5) * 0.30;
	} else if (k == 3) {
		col = mix(vec3(0.055, 0.020, 0.012), vec3(0.50, 0.22, 0.05), pow(1.0 - facing, 2.0));
		col = mix(col, vec3(0.70, 0.40, 0.14) * (0.5 + 0.5 * facing), phoenix * 0.8);
	} else {
		// a dark pupil in a hot ring, with one point of light
		vec2 q = phoenix > 0.5 ? (rest.zy - vec2(-0.477, 0.118)) / vec2(0.0100, 0.0085) : (rest.zy - vec2(-0.326, 0.064)) / vec2(0.0145, 0.0125);
		float r = length(q);
		col = mix(vec3(0.010, 0.005, 0.003), vec3(1.0, 0.60, 0.10) * (0.65 + 0.5 * (1.0 - r)), smoothstep(0.54, 0.64, r) * smoothstep(0.98, 0.86, r));
		col += vec3(1.0, 0.9, 0.7) * smoothstep(0.15, 0.06, length(q - vec2(-0.20, 0.26))) * 0.9;
	}
	// it comes out of sparks, from the middle to the ends, and goes back the same way
	if (form < 0.999) {
		float reach = clamp(length(rest.xz) * 0.72 + (k == 1 || k == 2 ? v * 0.22 : 0.0), 0.0, 1.0);
		float grain = sn_noise(vec2(u * 3.0 + seed * 50.0, v * 9.0 + rest.z * 30.0)) * 0.35;
		float open_ = form * 1.40 - reach - grain;
		if (open_ < 0.0) { discard; }
		col += mix(tip, core, 0.4) * (1.0 - smoothstep(0.0, 0.16, open_)) * 1.3;
	}
	if (there < 0.5) { discard; }
	// far away it gives a little more light, so that you still see what it is
	ALBEDO = col * glow * mix(1.0, 1.35, smoothstep(30.0, 110.0, away)) * mix(1.30, 1.22, phoenix);
}
