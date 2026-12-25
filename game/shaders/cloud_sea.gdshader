shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// The sea of cloud: soft billows shaped here from slow noise, lit warm by a low sun, with pale
// lavender shade. Where the flock skims through, the tops part in a trail that slowly closes.
#include "res://shaders/wake.gdshaderinc"

uniform int kind = 0;  // 0 the fine sea, 1 the far sea, 2 the towers
uniform float clock;
uniform vec3 sun_dir = vec3(0.5, 0.1, -0.8);
uniform vec3 lit_col : source_color = vec3(1.0, 0.8, 0.66);
uniform vec3 shade_col : source_color = vec3(0.6, 0.5, 0.65);
uniform vec3 top_col : source_color = vec3(0.9, 0.75, 0.8);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 haze_col : source_color = vec3(1.0, 0.75, 0.6);
uniform float haze = 0.0012;
uniform float breath = 0.0;
uniform vec4 peaks[2];  // x, z and radius of the tips the cloud parts around
uniform float trail_depth = 6.0;
varying vec3 wpos;
varying vec3 nrm;
varying float trail;
varying float hgt;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

// billows: big rounded domes with smaller puffs on them, drifting very slowly
float billow(vec2 p, float detail) {
	vec2 q = p + vec2(clock * 0.45, clock * 0.18);
	float b = vnoise(q / 46.0) * 0.6 + vnoise(q / 19.0 + 3.1) * 0.28;
	b += vnoise(q / 7.5 + 7.7) * 0.12 * detail;
	float h = 11.0 * pow(b, 1.6) - 4.0;
	for (int i = 0; i < 2; i++) {
		float d = length(p - peaks[i].xy);
		h = mix(-9.0, h, smoothstep(peaks[i].z * 0.5, peaks[i].z * 1.05, d));
	}
	return h;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	trail = 0.0;
	hgt = 4.0;
	if (kind == 2) {
		hgt = 2.0 + COLOR.r * 10.0;
		// towers keep their own shape and just breathe a little
		nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		VERTEX += NORMAL * sin(clock * 0.2 + wpos.y * 0.05 + wpos.x * 0.01) * 1.5;
	} else {
		float far_k = 1.0 - smoothstep(900.0, 3000.0, length(wpos.xz - CAMERA_POSITION_WORLD.xz));
		float detail = kind == 0 ? 1.0 : 0.4;
		float h = billow(wpos.xz, detail);
		float e = 2.5;
		float hx = billow(wpos.xz + vec2(e, 0.0), detail);
		float hz = billow(wpos.xz + vec2(0.0, e), detail);
		if (kind == 0) {
			vec2 v;
			trail = wake_at(wpos.xz, v);
			float tx = wake_at(wpos.xz + vec2(e, 0.0), v);
			float tz = wake_at(wpos.xz + vec2(0.0, e), v);
			h -= trail * trail_depth;
			hx -= tx * trail_depth;
			hz -= tz * trail_depth;
		} else {
			h -= 2.0;
			hx -= 2.0;
			hz -= 2.0;
		}
		h *= far_k;
		hgt = h;
		VERTEX.y += h;
		wpos.y += h;
		nrm = normalize(vec3((h - hx * far_k) / e, 1.0, (h - hz * far_k) / e));
	}
}

void fragment() {
	vec3 n = normalize(nrm);
	// small puffs on the big billows
	float dist0 = length(wpos - CAMERA_POSITION_WORLD);
	if (dist0 < 260.0) {
		vec2 q = wpos.xz / 3.2 + vec2(clock * 0.1, 0.0) + wpos.y * 0.3;
		float a0 = vnoise(q);
		float ax = vnoise(q + vec2(0.35, 0.0));
		float az = vnoise(q + vec2(0.0, 0.35));
		float k = (1.0 - smoothstep(60.0, 260.0, dist0)) * 0.55;
		n = normalize(n + vec3(a0 - ax, 0.0, a0 - az) * 2.0 * k);
	}
	vec3 sd = normalize(sun_dir);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	if (kind == 1 && max(abs(wpos.x), abs(wpos.z)) < 560.0) {
		discard;
	}
	// soft wrapped light: clouds scatter, so even the far side keeps some colour
	float wrap = kind == 2 ? clamp(dot(n, sd) * 0.5 + 0.55, 0.0, 1.0) : pow(clamp(dot(n, sd) * 0.85 + 0.3, 0.0, 1.0), 1.3);
	vec3 col = mix(shade_col, lit_col, wrap);
	// the hollows between billows sit in soft shade
	col *= mix(0.72, 1.06, smoothstep(-4.0, 6.5, hgt));
	col = mix(col, top_col, smoothstep(0.75, 1.0, n.y) * 0.35);
	// thin edges glow when you look toward the sun through them
	float toward = pow(max(dot(-v, sd), 0.0), 6.0);
	col += sun_col * toward * (1.0 - n.y * 0.6) * 0.35;
	// a trail is a softer, cooler furrow
	col = mix(col, shade_col * 0.92, trail * 0.35);
	// soft edges: a cloud's outline melts into the air behind it
	float edge = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.5);
	col = mix(col, mix(top_col, haze_col, 0.5), edge * (kind == 2 ? 0.75 : 0.3));
	if (kind == 2) {
		col = mix(col, top_col * 1.05, 0.25);
	}
	col *= 1.0 + breath * 0.03;
	col = mix(col, haze_col, 1.0 - exp(-dist * haze));
	ALBEDO = col;
}
