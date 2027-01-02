shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Birds of warm golden light rising out of the lake bloom, with sparks falling back to the water.
// INSTANCE_CUSTOM: delay, seed, kind (0 bird, 1..2 spark), rank (fewer birds in calm).
// The whole flight lives here, so the script never touches an instance per frame.

uniform float clock = 0.0;
uniform vec3 heart = vec3(0.0);
uniform vec3 flock_pos = vec3(0.0, 34.0, 0.0);
uniform float life = 18.0;
uniform float rise_t = 9.5;
uniform float with_t = 5.0;
uniform float fade_t = 3.5;
uniform float top = 34.0;
uniform float ground = 0.0;     // where the water, the snow or the roof is
uniform float speed = 1.0;
uniform float delay_scale = 1.0;
uniform float density = 1.0;
uniform float spiral = 1.0;
uniform float flap = 1.0;
uniform float flock_r = 26.0;   // how wide the real flock is now: the guests mix in with it
uniform float brightness = 1.0;

varying float v_glow;
varying float v_flat;
varying float v_kind;
varying float v_seed;

float hash1(float n) {
	return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float delay = INSTANCE_CUSTOM.r * delay_scale;
	float seed = INSTANCE_CUSTOM.g;
	float kind = INSTANCE_CUSTOM.b;
	float rank = INSTANCE_CUSTOM.a;
	float age = (clock - delay) * speed;
	bool live = rank < density && age >= 0.0 && age < life;
	v_seed = seed;
	v_kind = kind;
	v_flat = 0.0;
	v_glow = 0.0;
	vec3 local = vec3(0.0, -10000.0, 0.0);
	if (live) {
		vec2 p = UV * 2.0 - 1.0;
		if (kind < 0.5) {
			// Start on the ring, rise in a loose widening spiral, then join the flock as guests.
			vec2 off = base.xz;
			float r0 = length(off);
			float a0 = atan(off.y, off.x);
			float v1 = hash1(seed + 2.3);
			float v2 = hash1(seed * 1.7 + 5.1);
			float v3 = hash1(seed * 2.9 + 9.7);
			float u = clamp((age - 0.35) / (rise_t - 0.35), 0.0, 1.0);
			float climb = smoothstep(0.0, 1.0, u);
			float ang = a0 + spiral * (1.0 + 0.35 * v1) * 6.2832 * u;
			float r = r0 + spiral * (7.0 + 15.0 * v2) * u;
			vec3 spos = vec3(heart.x + cos(ang) * r, ground + 0.10 + (top - 0.10) * climb, heart.z + sin(ang) * r);
			vec2 spoke = vec2(cos(a0), sin(a0));
			vec2 fwd_s = vec2(-sin(ang), cos(ang));
			vec2 fwd = normalize(mix(spoke, fwd_s, 0.35 + 0.55 * spiral));
			float g_ang = seed * 6.2832 + age * (0.16 + 0.12 * v1);
			float g_r = flock_r * (0.25 + 0.95 * v2);
			float g_y = flock_r * (-0.28 + 0.56 * v3) + 1.6 * sin(age * 0.8 + seed * 17.0);
			vec3 gpos = flock_pos + vec3(cos(g_ang) * g_r, g_y, sin(g_ang) * g_r);
			vec2 g_fwd = vec2(-sin(g_ang), cos(g_ang));
			float j = clamp((age - rise_t) / max(with_t, 0.001), 0.0, 1.0);
			float join = smoothstep(0.0, 0.34, j);
			vec3 c = mix(spos, gpos, join);
			fwd = normalize(mix(fwd, g_fwd, join));
			// like embers: a slow drift up and apart while the last light fades
			float tail = clamp((age - (life - fade_t)) / max(fade_t, 0.001), 0.0, 1.0);
			c.y += tail * (0.6 + 0.8 * v1);
			c.x += tail * 0.5 * sin(seed * 31.0 + age * 0.5);
			c.z += tail * 0.5 * cos(seed * 23.0 + age * 0.5);
			vec2 right = vec2(fwd.y, -fwd.x);
			// first a flat shape of light on the water, then wings that open and gently flap
			float open = smoothstep(0.12, 1.05, age);
			float span = (2.1 + 1.5 * v3 * v3) * mix(0.45, 1.0, open);
			float len = 1.1 + 0.3 * v2;
			float lift = smoothstep(0.45, 1.35, age);
			float beat = sin(age * 5.5 * flap + seed * 43.0 + abs(p.x) * 1.4);
			float wing = lift * (0.10 + 0.30 * flap) * abs(p.x) * beat;
			float dihedral = lift * 0.07 * abs(p.x);
			vec3 world = c + vec3(right.x, 0.0, right.y) * (p.x * span)
				- vec3(fwd.x, 0.0, fwd.y) * (p.y * len) + vec3(0.0, wing + dihedral, 0.0);
			float fade_in = smoothstep(0.0, 0.35, age);
			float fade_out = 1.0 - smoothstep(life - fade_t, life, age);
			float env = fade_in * fade_out * mix(1.0, 0.58, tail);
			float shimmer = 0.90 + 0.10 * sin(age * 1.6 + seed * 37.0) * (0.5 + 0.5 * flap);
			v_glow = env * shimmer * brightness;
			v_flat = 1.0 - smoothstep(0.25, 0.95, age);
			local = world - base;
		} else {
			// A small spark shed as the bird leaves the water, falling back to the surface.
			float which = kind - 0.5;
			float spawn = 0.35 + (which - 0.5) * 0.55 + 0.40 * hash1(seed * 3.1 + which);
			float sa = age - spawn;
			float h = hash1(seed * 7.3 + which * 4.1);
			float g = 1.6;
			float y0 = 0.35 + 0.9 * h + 0.45 * spawn;
			float tf = sqrt(2.0 * y0 / g);
			float slife = tf + 0.35;
			if (sa >= 0.0 && sa < slife) {
				vec2 p0 = heart.xz + base.xz;
				vec2 dir = normalize(base.xz + vec2(0.001, 0.001));
				float y = max(0.06, y0 + 0.08 * sa - 0.5 * g * sa * sa);
				vec2 xz = p0 + dir * (0.35 + 0.4 * h) * sa
					+ vec2(cos(seed * 21.0), sin(seed * 21.0)) * 0.18 * sa;
				vec3 c = vec3(xz.x, ground + y, xz.y);
				vec3 cr = INV_VIEW_MATRIX[0].xyz;
				vec3 cu = INV_VIEW_MATRIX[1].xyz;
				float size = 0.2 + 0.16 * h;
				vec3 world = c + cr * (p.x * size) + cu * (p.y * size);
				float env = smoothstep(0.0, 0.12, sa) * (1.0 - smoothstep(tf + 0.02, slife, sa));
				float twinkle = 0.84 + 0.16 * sin(sa * 4.5 + seed * 29.0);
				v_glow = env * twinkle * brightness * 0.75;
				v_flat = 1.0 - smoothstep(0.0, 0.5, y);
				local = world - base;
			}
		}
	}
	VERTEX = local;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float light = 0.0;
	if (v_kind < 0.5) {
		float ax = abs(p.x);
		float wing_y = mix(-0.16, 0.20, ax);
		float wing_th = mix(0.20, 0.07, ax);
		float wing = smoothstep(wing_th, 0.0, abs(p.y - wing_y)) * smoothstep(1.0, 0.78, ax);
		float body = smoothstep(0.17, 0.02, ax) * smoothstep(0.62, 0.40, abs(p.y + 0.10));
		float tail = smoothstep(0.16, 0.02, ax * 2.2) * smoothstep(0.82, 0.55, p.y) * step(0.25, p.y);
		float shape = max(max(wing, body), tail);
		float halo = pow(max(1.0 - length(p), 0.0), 2.0) * 0.6;
		float water = v_flat * exp(-dot(p, p) * 3.0) * 0.35;
		light = shape + halo + water;
	} else {
		float r = length(p);
		light = pow(max(1.0 - r, 0.0), 2.0) * 1.25 + smoothstep(0.45, 0.0, r) * 0.55;
	}
	vec3 warm = mix(vec3(1.0, 0.72, 0.32), vec3(1.0, 0.88, 0.58), v_seed);
	warm = mix(warm, vec3(1.0, 0.62, 0.26), v_flat * 0.25);
	ALBEDO = warm * light * v_glow;
}
