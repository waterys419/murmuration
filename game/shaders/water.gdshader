shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_always;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 deep_col : source_color = vec3(0.04, 0.05, 0.07);
uniform vec3 haze_col : source_color = vec3(0.8, 0.6, 0.5);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.5);
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform float clock = 0.0;
uniform float rain;
uniform float wind = 0.3;
uniform float haze = 0.002;
// rings on still water, each x, z, when it began and how strong
uniform vec4 ripples[8];
uniform int ripple_count = 0;
// frozen: a still, frosted sheet that shows the sky softly
uniform float ice = 0.0;

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float height(vec2 p) {
	float t = clock;
	float h = 0.0;
	h += vnoise(p * 0.35 + vec2(t * 0.30, t * 0.11)) * 0.55;
	h += vnoise(p * 0.9 - vec2(t * 0.42, -t * 0.27)) * 0.30;
	h += vnoise(p * 2.3 + vec2(t * 0.8, t * 0.5)) * 0.15;
	return h;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.15;
	float h0 = height(p);
	float hx = height(p + vec2(e, 0.0));
	float hz = height(p + vec2(0.0, e));
	float dist = distance(CAMERA_POSITION_WORLD, wpos);
	float amp = (0.12 + wind * 0.5) / (1.0 + dist * 0.012);
	vec3 n = normalize(vec3((h0 - hx) / e * amp, 1.0, (h0 - hz) / e * amp));
	float frost = 0.0;
	if (ice > 0.0) {
		frost = vnoise(p * 0.35) * 0.6 + vnoise(p * 1.4) * 0.3 + vnoise(p * 5.0) * 0.1;
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), ice * 0.92) + vec3(vnoise(p * 2.0) - 0.5, 0.0, vnoise(p * 2.0 + 9.0) - 0.5) * 0.04 * ice);
	}
	float shine = 0.0;
	for (int i = 0; i < ripple_count; i++) {
		vec4 rp = ripples[i];
		float age = clock - rp.z;
		if (age <= 0.0 || age > 7.0) {
			continue;
		}
		vec2 to = p - rp.xy;
		float d = length(to) + 0.001;
		float front = d - age * 1.3;
		float fade = rp.w * (1.0 - age / 7.0) * exp(-age * 0.25);
		float wave = sin(front * 3.6) * exp(-front * front * 0.4) * fade;
		n = normalize(n + vec3(to.x / d, 0.0, to.y / d) * wave * 0.35);
		shine += max(wave, 0.0);
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = 0.25 + 0.75 * pow(1.0 - max(dot(n, v), 0.0), 3.0);
	vec2 off = n.xz * 0.06 / (1.0 + dist * 0.01);
	vec3 refl = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	vec3 col = mix(deep_col, refl * vec3(0.88, 0.9, 0.95), clamp(fres, 0.0, 0.92));
	if (ice > 0.0) {
		// pale frost and a dusting of snow, thicker toward the shore
		vec3 frost_col = vec3(0.42, 0.48, 0.6) * (0.75 + 0.25 * frost);
		float dust = smoothstep(0.55, 0.85, frost);
		col = mix(col, refl * 0.75 + deep_col, 0.3 * ice);
		col = mix(col, frost_col, (0.12 + 0.35 * dust) * ice);
		// a few long, faint cracks
		float crack = abs(vnoise(p * 0.08) - 0.5);
		col *= 1.0 - (1.0 - smoothstep(0.0, 0.012, crack)) * 0.25 * ice;
	}
	vec3 rd = reflect(-v, n);
	vec3 sd = normalize(sun_dir);
	float g = pow(max(dot(rd, sd), 0.0), 220.0) * 3.5 + pow(max(dot(rd, sd), 0.0), 30.0) * 0.25;
	col += sun_col * g * smoothstep(-0.02, 0.03, sd.y);
	col += vec3(0.5, 0.55, 0.62) * shine * 0.03;
	col = mix(col, haze_col, 1.0 - exp(-dist * haze));
	if (rain > 0.0 && dist < 145.0) {
		vec2 cell = p * 0.78;
		float phase = fract(clock*1.8 + hash2(floor(cell)));
		float ring = abs(length(fract(cell)-0.5) - phase*0.47);
		float edge = 1.0-smoothstep(0.0,0.028+dist*0.0006,ring);
		col += vec3(0.15,0.19,0.24)*edge*rain*(1.0-phase)*(1.0-smoothstep(55.,145.,dist));
	}
	ALBEDO = col;
	ALPHA = 1.0;
	if (ice > 0.0) {
		// the snow creeps over the rim of the ice, so the pond has no cut-out edge
		float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
		vec4 under = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		vec3 floor_at = (INV_VIEW_MATRIX * vec4(under.xyz / under.w, 1.0)).xyz;
		float deep = wpos.y - floor_at.y + (vnoise(p * 1.7) - 0.5) * 0.16;
		ALPHA = mix(1.0, smoothstep(0.02, 0.34, deep), ice);
	}
}
