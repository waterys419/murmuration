// Where birds passed close by, and how long ago. Filled in by calm.gd: one texel per 4 m.
// r = when a bird last passed, g = when this pass began, b and a = its heading (x, z), longer when closer.
uniform sampler2D wake_tex : filter_nearest, repeat_disable;
uniform float wake_now = 0.0;
uniform float wake_half = 256.0;
uniform float wake_rise = 1.0;  // how long a place takes to wake up
uniform float wake_fade = 6.0;  // and to settle again

float wake_cell(ivec2 c, inout vec2 vel) {
	vec4 s = texelFetch(wake_tex, c, 0);
	float k = smoothstep(0.0, wake_rise, wake_now - s.g) * (1.0 - smoothstep(0.0, wake_fade, wake_now - s.r));
	vel += s.ba * k;
	return k * clamp(length(s.ba) / 12.0, 0.25, 1.0);
}

// Blended by hand, so the times never mix: a place that was never touched stays dark.
float wake_at(vec2 xz, out vec2 vel) {
	vel = vec2(0.0);
	int n = textureSize(wake_tex, 0).x;
	vec2 g = (xz + wake_half) / (2.0 * wake_half) * float(n) - 0.5;
	ivec2 c = ivec2(floor(g));
	if (c.x < 0 || c.y < 0 || c.x > n - 2 || c.y > n - 2) {
		return 0.0;
	}
	vec2 f = g - vec2(c);
	vec2 v00 = vec2(0.0); vec2 v10 = vec2(0.0); vec2 v01 = vec2(0.0); vec2 v11 = vec2(0.0);
	float a = wake_cell(c, v00);
	float b = wake_cell(c + ivec2(1, 0), v10);
	float d = wake_cell(c + ivec2(0, 1), v01);
	float e = wake_cell(c + ivec2(1, 1), v11);
	vel = mix(mix(v00, v10, f.x), mix(v01, v11, f.x), f.y);
	return mix(mix(a, b, f.x), mix(d, e, f.x), f.y);
}
