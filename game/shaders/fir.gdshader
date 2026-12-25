shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Fir boughs: deep green inside, lighter at the tips, fine needles up close, and snow lying on top.
#include "res://shaders/snow_fx.gdshaderinc"

uniform vec3 needle_col : source_color = vec3(0.09, 0.27, 0.20);
uniform vec3 tip_col : source_color = vec3(0.30, 0.47, 0.34);
uniform vec3 bark_col : source_color = vec3(0.30, 0.21, 0.17);
uniform vec3 snow_col : source_color = vec3(0.93, 0.945, 0.98);
uniform vec3 haze_col : source_color = vec3(0.9, 0.75, 0.8);
uniform float haze = 0.001;
uniform float clock = 0.0;
uniform float wind = 0.2;
uniform float snow = 1.0;  // how much lies on the boughs
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
varying vec3 wpos;
varying vec3 wn;
varying float glint;
varying float wrap_k;
varying float tone;

void vertex() {
	float hf = COLOR.g;
	float ph = INSTANCE_CUSTOM.g;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(clock * (0.6 + wind * 0.5) + ph) + 0.4 * sin(clock * 1.7 + ph * 3.0 + wpos.y);
	VERTEX.x += hf * hf * sway * wind * 0.012;
	VERTEX.z += hf * hf * sway * wind * 0.007 * cos(ph);
	tone = mix(0.86, 1.14, INSTANCE_CUSTOM.r);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = normalize(wn);
	// boughs are thin: light the side we see, but keep them facing up so they read as soft
	if (dot(n, view) < 0.0 && UV.x < 0.5) { n = normalize(n - 2.0 * dot(n, view) * view * 0.6); }
	int kind = int(UV.x + 0.5);
	float open = COLOR.r;
	float tip = COLOR.b;
	float near = 1.0 - smoothstep(20.0, 60.0, dist);
	vec3 col;
	float cover = 0.0;
	if (kind == 1) {
		col = bark_col * (0.75 + 0.5 * sn_noise(UV2 * vec2(9.0, 2.0)));
	} else if (kind == 2) {
		col = snow_col;
		cover = 1.0;
	} else if (kind == 3) {
		// a brush of needles: fine strokes that sweep out and forward from the twig
		float a = abs(fract(UV2.y * 2.0) - 0.5) * 2.0;
		float st = 0.5;
		if (near > 0.0) {
			st = sn_noise(vec2(UV2.y * 46.0, UV2.x * 5.0 - a * 2.2)) * 0.6 + sn_noise(vec2(UV2.y * 90.0 + 7.0, UV2.x * 11.0 - a * 4.0)) * 0.4;
		}
		float rim = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 2.0);
		col = mix(needle_col * 0.32, needle_col * 1.25, open);
		col = mix(col, tip_col, clamp(tip * 0.45 + rim * 0.35, 0.0, 1.0) * open);
		col *= mix(1.0, 0.45 + 1.1 * st, near * 0.85);
		float lump = sn_noise(wpos.xz * 2.3 + wpos.y * 1.7) * 0.65 + sn_noise(wpos.xz * 7.0 + wpos.y * 3.0) * 0.35;
		cover = smoothstep(0.74, 0.84, wn.y + (lump - 0.5) * 0.75 + (st - 0.5) * 0.25 * near) * open * snow * 0.92;
		col = mix(col, snow_col, cover);
	} else {
		float strand = 0.5;
		if (near > 0.0) { strand = sn_noise(UV2 * vec2(3.5, 34.0)) * 0.6 + sn_noise(UV2 * vec2(9.0, 70.0)) * 0.4; }
		col = mix(needle_col * (0.35 + 0.85 * open), tip_col, tip * 0.75);
		col *= mix(1.0, 0.62 + 0.8 * strand, near);
		col *= tone;
		float lump = sn_noise(wpos.xz * 1.7 + wpos.y * 0.9) * 0.6 + sn_noise(wpos.xz * 5.0 + wpos.y) * 0.4;
		cover = smoothstep(0.5, 0.62, wn.y * sign(dot(wn, vec3(0.0, 1.0, 0.0))) * 0.55 + open * 0.3 + (lump - 0.5) * 0.55 * snow) * snow;
		if (wn.y < 0.0) { cover = 0.0; }
		col = mix(col, snow_col, cover);
	}
	ALBEDO = col;
	AO = 0.35 + 0.65 * open;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = tip_col * 0.12 * tip * (1.0 - cover);
	wrap_k = 0.35;
	glint = cover * sn_glints(wpos, n, view, sun_dir, dist);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.75));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * (sn_wrap(ndl, wrap_k) + glint * 8.0 * step(0.0, ndl));
	DIFFUSE_LIGHT += lit * BACKLIGHT * max(-ndl, 0.0) / max(ALBEDO, vec3(0.02));
}
