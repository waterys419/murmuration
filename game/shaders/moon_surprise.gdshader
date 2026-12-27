shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// 半透明的夜空身体，背部有流动的星云，翼缘是极光。位移公式与 moon_surprise.gd 一致。
uniform float flap_phase = 0.0;
uniform float amp_scale = 1.0;
uniform float glide_arch = 0.0;
uniform float lean = 0.0;
uniform float clock = 0.0;
uniform float glow_scale = 1.0;
uniform float boost = 1.0;
varying float a;
varying float edge_mask;
varying vec3 world_n;
varying vec3 own;
varying flat float kind;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return noise2(p) * 0.5 + noise2(p * 2.1 + 3.7) * 0.28 + noise2(p * 4.3 + 9.1) * 0.15 + noise2(p * 9.0 + 1.3) * 0.07;
}

void vertex() {
	a = UV2.x;
	edge_mask = UV2.y;
	kind = COLOR.a;
	own = VERTEX;
	vec3 n = NORMAL;
	float v = min(UV.y, 1.0);
	if (kind < 0.25) {
		float t = clamp(UV.y - 1.0, 0.0, 1.0);
		float w = sin(flap_phase - 1.15 - t * 2.6);
		VERTEX.y += 0.55 * t * w * amp_scale;
		VERTEX.x += lean * 1.2 * t * t;
	} else {
		float at = flap_phase - a * 1.85 - v * 1.15;
		float w = sin(at);
		float side = sign(VERTEX.x);
		float up = 1.42 * pow(max(a, 0.0001), 1.45);
		VERTEX += vec3(-side * 0.28 * pow(max(a, 0.0001), 1.8) * w * w * amp_scale, up * w * amp_scale + glide_arch * a * a,
			0.22 * pow(max(a, 0.0001), 1.6) * cos(flap_phase - a * 1.85) * amp_scale);
		// 法线随波面倾斜
		float slope_x = (1.42 * 1.45 * pow(max(a, 0.0001), 0.45) * w - up * cos(at) * 1.85) * amp_scale + 2.0 * glide_arch * a;
		float slope_z = -up * cos(at) * 1.15 * amp_scale;
		n = normalize(n - vec3(side * slope_x / 7.0, 0.0, slope_z / 6.0) * n.y);
	}
	world_n = mat3(MODEL_MATRIX) * n;
	NORMAL = n;
}

void fragment() {
	vec3 n = normalize(world_n);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(abs(dot(n, view)), 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.2);
	float back = COLOR.b;
	float v = clamp(UV.y, 0.0, 1.0);
	float s = clamp(a, 0.0, 1.0);
	vec3 teal = vec3(0.020, 0.870, 0.580);
	vec3 pink = vec3(0.750, 0.095, 0.980);
	vec3 gold = vec3(1.000, 0.635, 0.130);
	vec3 col;
	float alpha;
	if (kind > 0.75) {
		// 夜空底色
		vec3 deep = mix(vec3(0.002, 0.004, 0.012), vec3(0.005, 0.011, 0.047), smoothstep(0.0, 0.9, s));
		col = mix(vec3(0.003, 0.006, 0.024), deep, back);
		alpha = mix(0.66, 0.80, back);
		// 星云：以米为单位铺在背上，慢慢向后流
		vec2 q = vec2(own.x * 0.34, own.z * 0.30 - clock * 0.045);
		vec2 bend = vec2(fbm(q + 7.0), fbm(q + 21.0)) - 0.5;
		float c1 = fbm(q * 1.25 + bend * 1.7);
		float c2 = fbm(q * 2.3 - bend * 1.4 + 13.0);
		float c3 = fbm(q * 3.6 + bend * 2.0 + 31.0);
		float mid = smoothstep(0.98, 0.20, s) * smoothstep(0.0, 0.14, v) * smoothstep(1.02, 0.80, v);
		vec3 cloud = vec3(0.050, 0.022, 0.200) * smoothstep(0.30, 0.65, c1) * 1.2;
		cloud += vec3(0.672, 0.098, 0.871) * pow(smoothstep(0.46, 0.80, c2), 1.4) * 0.42;
		cloud += vec3(0.016, 0.784, 0.565) * pow(smoothstep(0.50, 0.82, c1 * 0.6 + c3 * 0.4), 1.3) * 0.50;
		cloud += vec3(1.0, 0.590, 0.120) * pow(1.0 - smoothstep(0.0, 0.06, abs(c3 - 0.52)), 3.0) * smoothstep(0.45, 0.65, c2) * 0.35;
		cloud *= mid * mix(0.5, 1.0, glow_scale) * mix(0.28, 1.0, back);
		col += cloud;
		alpha += clamp(dot(cloud, vec3(0.5)), 0.0, 0.16);
		// 细小的星粒
		vec2 g = own.xz * 5.5;
		vec2 cell = floor(g);
		float h = hash12(cell + 11.0);
		vec2 spot = vec2(hash12(cell + 3.0), hash12(cell + 47.0)) * 0.6 + 0.2;
		float grain = smoothstep(0.16, 0.0, length(fract(g) - spot)) * step(0.84, h);
		col += vec3(0.723, 0.855, 1.0) * grain * 0.55 * (0.75 + 0.25 * sin(clock * 0.8 + h * 90.0)) * smoothstep(60.0, 20.0, length(VERTEX)) * mix(0.35, 1.0, back);
		// 远处太阳掠过湿润般的背脊
		vec3 hv = normalize(vec3(0.840, 0.309, -0.446) + view);
		col += vec3(0.45, 0.60, 0.95) * pow(clamp(dot(n, hv), 0.0, 1.0), 22.0) * 0.20 * back;
		// 翼缘极光
		float band = sin(v * 4.5 - clock * 0.55 + s * 3.0) * 0.5 + 0.5;
		vec3 light = band < 0.5 ? mix(teal, pink, smoothstep(0.0, 0.5, band)) : mix(pink, gold, smoothstep(0.5, 1.0, band));
		light = mix(light, teal, 0.35 * smoothstep(0.7, 1.0, s));
		float rays = 0.62 + 0.38 * noise2(vec2(own.x * 2.6 + own.z * 1.1, clock * 0.25)) + 0.25 * noise2(vec2(own.x * 7.0, clock * 0.4 + 9.0));
		float rim = pow(clamp(edge_mask, 0.0, 1.0), 3.2);
		// 最外的一线最亮
		float line = smoothstep(0.90, 1.0, s) + smoothstep(0.93, 1.0, v) * 0.8 + smoothstep(0.05, 0.0, v) * 0.7;
		vec3 glow = light * (rim * 0.62 * rays + fres * 0.30 + line * 0.55) * (0.9 + 0.25 * sin(flap_phase - s * 1.8)) * glow_scale * boost;
		col += glow;
		alpha += clamp(dot(glow, vec3(0.4)), 0.0, 0.25);
	} else {
		float t = clamp(edge_mask, 0.0, 1.0);
		col = mix(vec3(0.003, 0.006, 0.022), vec3(0.008, 0.016, 0.06), t);
		if (kind > 0.25) {
			col += teal * (0.08 + 0.75 * t * t + 0.55 * fres) * glow_scale * boost;
		} else {
			col += mix(teal * 0.5, gold, t) * (0.10 + 0.95 * pow(t, 3.0) + 0.45 * fres) * glow_scale * boost;
		}
		alpha = 0.90;
	}
	ALBEDO = min(col, vec3(1.35));
	ALPHA = clamp(alpha, 0.0, 0.96) * smoothstep(1.5, 5.0, length(VERTEX));
}
