shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 bird_col : source_color = vec3(0.03, 0.03, 0.045);
uniform vec3 glint_col : source_color = vec3(0.5, 0.35, 0.25);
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

// Light caught from the birds of the lake: it starts on one side and runs through the flock.
uniform vec3 catch_from = vec3(0.0);
uniform float catch_reach = 0.0;
uniform float catch_glow = 0.0;
uniform float catch_out = 0.0;   // 0 to 1: one by one they go dark again

#include "res://shaders/dance.gdshaderinc"
varying vec3 shine;
varying float glint;
varying float lit;

void vertex() {
	lit = 0.0;
	shine = vec3(0.0);
	vec3 vel = INSTANCE_CUSTOM.xyz;
	float sp = length(vel);
	if (sp < 0.001) {
		VERTEX = vec3(0.0);
		glint = 0.0;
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
		dance(o, vec3(0.0, 1.0, 0.0), float(INSTANCE_ID), clock, move, shine, lean);
		roll += lean;
		float cr = cos(roll);
		float srl = sin(roll);
		vec3 r2 = r * cr + u * srl;
		vec3 u2 = u * cr - r * srl;

		float seed = UV2.y;
		if (catch_glow > 0.001) {
			// every bird has its own moment to catch fire and its own moment to go out
			float own = fract(seed * 91.7 + float(INSTANCE_ID) * 0.61803399);
			float way = distance(o, catch_from) + own * 12.0;
			lit = catch_glow * smoothstep(0.0, 9.0, catch_reach - way);
			lit *= 1.0 - smoothstep(own * 0.75, own * 0.75 + 0.25, catch_out);
			lit *= 0.82 + 0.18 * sin(clock * 1.7 + own * 40.0);
		}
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
		glint = pow(max(dot(u2, normalize(sun_dir)), 0.0), 6.0) * 0.18 * (1.0 - wing * 0.5);
	}
}

void fragment() {
	ALBEDO = bird_col + glint_col * glint + vec3(1.25, 0.74, 0.27) * lit + shine;
}
