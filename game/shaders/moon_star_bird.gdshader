shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The starlings as living starlight. They fly exactly as in bird.gdshader; only the light is new.

uniform float glow_scale = 1.0;
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform vec4 waves[4];
uniform float clock = 0.0;
uniform float mirror_sign = 1.0;
uniform float flap_rate = 5.5;
uniform float flap_amp = 0.55;
uniform float scale = 1.0;
uniform float wave_speed = 32.0;
uniform float ahead = 0.0;
uniform float glide_min = 0.0;
uniform float near_fade = 0.0;  // while you fly: birds this close to the camera shrink away

#include "res://shaders/dance.gdshaderinc"

varying vec3 shine;
varying float glint;
varying float tip;
varying float far_k;
varying vec3 tone;

void vertex() {
	shine = vec3(0.0);
	vec3 vel = INSTANCE_CUSTOM.xyz;
	float sp = length(vel);
	if (sp < 0.001) {
		VERTEX = vec3(0.0);
		glint = 0.0;
		tip = 0.0;
		far_k = 0.0;
		tone = vec3(0.0);
	} else {
		vec3 f = vel / sp;
		vec3 r = cross(f, vec3(0.0, 1.0, 0.0));
		float rl = length(r);
		r = rl > 0.0001 ? r / rl : vec3(1.0, 0.0, 0.0);
		vec3 u = cross(r, f);
		vec3 o = MODEL_MATRIX[3].xyz * vec3(1.0, mirror_sign, 1.0);
		float roll = INSTANCE_CUSTOM.w;
		for (int i = 0; i < 4; i++) {
			float age = clock - waves[i].w;
			if (age > 0.0 && age < 4.0) {
				float dd = distance(o, waves[i].xyz) - age * wave_speed;
				roll += exp(-dd * dd / 30.0) * 1.35 * (1.0 - age / 4.0);
			}
		}
		vec3 move;
		float lean;
		dance(o, normalize(MODEL_MATRIX[1].xyz), float(INSTANCE_ID), clock, move, shine, lean);
		roll += lean;
		move = transpose(mat3(MODEL_MATRIX)) * move;  // the sky may be turned
		float cr = cos(roll);
		float srl = sin(roll);
		vec3 r2 = r * cr + u * srl;
		vec3 u2 = u * cr - r * srl;

		float seed = UV2.y;
		vec3 off = vec3(UV.x, UV2.x, UV.y);
		off += vec3(sin(clock * 0.9 + seed * 31.0), sin(clock * 1.3 + seed * 17.0) * 0.5, sin(clock * 0.7 + seed * 23.0)) * 0.35;
		float wing = COLOR.r;
		float glide = max(smoothstep(-0.2, 0.6, sin(clock * 0.8 + seed * 50.0)), glide_min);
		float beat = sin(clock * flap_rate * (0.85 + 0.3 * fract(seed * 7.0)) + seed * 40.0);
		vec3 lp = VERTEX * scale * (1.0 + dance_on * (0.45 + 0.35 * dance_bass));
		if (near_fade > 0.0) {
			lp *= smoothstep(near_fade * 0.45, near_fade, distance(o, CAMERA_POSITION_WORLD));
		}
		lp.y += wing * beat * flap_amp * glide * scale;
		lp += off;
		lp.z += sp * ahead;
		VERTEX = r2 * lp.x + u2 * lp.y + f * lp.z + move;
		tip = wing;
		float hue = fract(seed * 13.7 + float(INSTANCE_ID) * 0.618034);
		vec3 a = vec3(0.200, 0.807, 1.0);
		vec3 b = vec3(1.0, 0.768, 0.367);
		vec3 c = vec3(0.922, 0.434, 1.0);
		tone = hue < 0.5 ? a : (hue < 0.82 ? b : c);
		// from far away each one is smaller than a dot on the screen, so it shines a little more
		far_k = smoothstep(40.0, 170.0, distance(o, CAMERA_POSITION_WORLD));
		glint = pow(max(dot(u2, normalize(sun_dir)), 0.0), 6.0) * 0.18 * (1.0 - wing * 0.5);
	}
}

void fragment() {
	// a pale heart, coloured wings that brighten to their tips, and deep blue in between
	float t = clamp(tip, 0.0, 1.0);
	vec3 near = mix(vec3(0.06, 0.15, 0.34) + tone * 0.10, tone * 1.05 + vec3(0.05), t * t * t);
	vec3 col = mix(near * 0.85, mix(tone, vec3(0.807, 0.947, 1.0), 0.25) * 0.95, far_k);
	col += tone * glint * 1.5;
	ALBEDO = min(col, vec3(1.15)) * mix(0.45, 1.0, glow_scale) * (1.0 - 0.45 * dance_on) + shine;
}
