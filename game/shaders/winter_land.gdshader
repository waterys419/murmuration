shader_type spatial;
render_mode cull_back, specular_disabled;
// Snow over rolling hills, trodden paths in the village, and bare rock where the mountains are too steep to hold it.
// Snow sparkles a little where the sun or a lamp touches it, and glitters where birds pass low.
#include "res://shaders/wake.gdshaderinc"
#include "res://shaders/snow_fx.gdshaderinc"

uniform sampler2D plan : filter_linear_mipmap, repeat_disable;  // r path, g shade close to things, b ploughed ice edge
uniform float plan_half = 128.0;
uniform vec3 snow_col : source_color = vec3(0.93, 0.945, 0.975);
uniform vec3 deep_snow : source_color = vec3(0.8, 0.86, 0.96);
uniform vec3 rock_col : source_color = vec3(0.42, 0.38, 0.44);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 haze_col : source_color = vec3(0.9, 0.75, 0.8);
uniform vec3 haze_high : source_color = vec3(0.7, 0.7, 0.85);
uniform float haze = 0.001;
uniform float sparkle = 1.0;
varying vec3 wpos;
varying vec3 wn;
varying float glint;
varying float wrap_k;

// the small shapes the wind leaves: long low ripples and soft lumps
float relief(vec2 p, float near) {
	float a = sn_noise(p * vec2(0.22, 0.5) + 3.0) * 0.55 + sn_noise(p * vec2(0.5, 0.9)) * 0.14;
	float rip = sn_noise(p * vec2(0.9, 3.1) + sn_noise(p * 0.4) * 2.0) * 0.022;
	return a * 0.42 + rip * near;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	vec2 puv = (wpos.xz + plan_half) / (2.0 * plan_half);
	vec4 pl = texture(plan, puv);
	bool inside = all(greaterThan(puv, vec2(0.01))) && all(lessThan(puv, vec2(0.99)));
	float path = 0.0;
	float shade = 0.0;
	if (inside) {
		path = smoothstep(0.32, 0.62, pl.r + (sn_noise(wpos.xz * 1.3) - 0.5) * 0.28);
		shade = pl.g;
	}
	// relief, softened away with distance so it never shimmers
	float close = 1.0 - smoothstep(25.0, 90.0, dist);
	float mid = 1.0 - smoothstep(120.0, 420.0, dist);
	if (mid > 0.0) {
		float e = mix(0.35, 0.06, close);
		vec2 p = wpos.xz;
		float h0 = relief(p, close);
		vec2 g = vec2(relief(p + vec2(e, 0.0), close) - h0, relief(p + vec2(0.0, e), close) - h0) / e;
		if (path > 0.0 && close > 0.0) {
			// trodden snow: many small round hollows
			vec2 fp = p * 1.15;
			float t0 = sn_noise(fp) + sn_noise(fp * 2.3) * 0.5;
			vec2 tg = vec2(sn_noise(fp + vec2(0.1, 0.0)) + sn_noise((fp + vec2(0.1, 0.0)) * 2.3) * 0.5 - t0,
				sn_noise(fp + vec2(0.0, 0.1)) + sn_noise((fp + vec2(0.0, 0.1)) * 2.3) * 0.5 - t0) / 0.1;
			g = mix(g, g * 0.4 + tg * 0.13, path * close);
		}
		n = normalize(n - vec3(g.x, 0.0, g.y) * mid * 0.8);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// rock shows where it is steep, broken up along its own ledges
	float ledge = sn_noise(vec2(wpos.y * 0.16 + sn_noise(wpos.xz * 0.02) * 6.0, (wpos.x + wpos.z) * 0.012));
	float crag = sn_noise(wpos.xz * 0.06 + wpos.y * 0.05) * 0.6 + sn_noise(wpos.xz * 0.23 + wpos.y * 0.2) * 0.4;
	float hold = wn.y + (ledge - 0.5) * 0.16 + (crag - 0.5) * 0.2;
	float rock = (1.0 - smoothstep(0.66, 0.74, hold)) * smoothstep(24.0, 60.0, wpos.y);
	vec3 col = mix(deep_snow, snow_col, 0.35 + 0.65 * sn_noise(wpos.xz * 0.07));
	col = mix(col, vec3(0.47, 0.5, 0.64), path * 0.62);
	col = mix(col, rock_col * (0.62 + 0.7 * crag), rock);
	ALBEDO = col;
	AO = 1.0 - shade * 0.62;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.95;
	wrap_k = mix(0.3, 0.0, rock);
	glint = sn_glints(wpos, n, view, sun_dir, dist) * (1.0 - rock) * (1.0 - path * 0.5) * sparkle;
	if (dist < 240.0) {
		vec2 vel;
		float w = wake_at(wpos.xz, vel);
		glint *= 1.0 + w * 2.0;
	}
	// low haze lies in the valleys; the summits stay clearer
	float up = clamp(wpos.y / 260.0, 0.0, 1.0);
	FOG = vec4(mix(haze_col, haze_high, up), 1.0 - exp(-dist * haze * mix(0.75, 0.42, up)));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * sn_wrap(ndl, wrap_k);
	DIFFUSE_LIGHT += lit * glint * 9.0 * step(0.0, ndl);
}
