shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A shoal of small lights just under the surface of the lake. Every one of them follows the same
// winding path, a little later and a little to the side, so they fold and stretch like the birds.
// INSTANCE_CUSTOM: how far back in the shoal, how far to the side, its own moment, its size.
const int POINTS = 64;
uniform vec2 trail[POINTS];
uniform float since = 0.0;  // how far the first one has come since the last point, 0..1
uniform float clock;
uniform float spread = 3.0;
uniform float trust = 0.0;
uniform float level = 0.0;
uniform float still = 0.0;  // less motion: no quick wriggle
uniform float bloom = 0.0;
uniform vec2 heart;
varying float glow;
varying vec3 tint;

vec2 path(float u) {
	if (u < since) {
		return mix(trail[0], trail[1], u / max(since, 0.001));
	}
	float v = clamp(u - since, 0.0, float(POINTS) - 2.01);
	int i = int(v);
	return mix(trail[i + 1], trail[min(i + 2, POINTS - 1)], v - float(i));
}

void vertex() {
	float lag = INSTANCE_CUSTOM.r;
	float ph = INSTANCE_CUSTOM.b * 6.2832;
	float u = clamp(lag + 0.02 * sin(clock * 0.37 + ph), 0.0, 1.0) * float(POINTS - 4);
	vec2 a = path(u);
	vec2 b = path(u + 1.5);
	vec2 along = a - b;
	along = length(along) > 0.001 ? normalize(along) : vec2(0.0, 1.0);
	vec2 across = vec2(-along.y, along.x);
	// wide in the middle, thin at both ends, and waves of it travel back through them all
	float wide = spread * (0.15 + sin(3.1416 * pow(lag, 0.65))) * (1.0 + 0.45 * sin(lag * 9.0 - clock * 0.7));
	vec2 at = a + across * (INSTANCE_CUSTOM.g * wide + sin(lag * 5.0 - clock * 0.5) * spread * 0.35 + 0.25 * sin(clock * 0.8 + ph * 3.0));
	at = heart + (at - heart) * (1.0 + bloom * (1.0 + INSTANCE_CUSTOM.b * 1.6));
	float dist = distance(CAMERA_POSITION_WORLD, vec3(at.x, 0.0, at.y));
	float size = INSTANCE_CUSTOM.a * (1.0 + dist / 110.0);
	vec2 q = VERTEX.xz;
	q.x += sin(clock * 6.0 + ph * 5.0 + q.y * 3.5) * 0.10 * (1.0 - still) * smoothstep(0.5, -0.6, q.y);
	vec2 w = at + (across * q.x + along * q.y) * size;
	VERTEX = vec3(w.x, 0.07, w.y);
	// a slow wave of light goes through the shoal, the way a turn goes through the flock
	float wave = 0.5 + 0.5 * sin(lag * 14.0 - clock * 1.1 + ph * 0.25);
	glow = 0.62 * level * (0.35 + 0.65 * wave * wave + 0.5 * bloom) * (0.7 + 0.5 * trust);
	tint = mix(vec3(0.13, 0.62, 0.78), vec3(1.0, 0.62, 0.24), clamp(trust * 1.25 - INSTANCE_CUSTOM.b * 0.8, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// a small bright body inside a soft halo
	float body = length(vec2(p.x * 3.6, (p.y + 0.05) * 1.5));
	float light = pow(smoothstep(1.0, 0.0, body), 1.4) * 0.85 + pow(max(1.0 - length(p), 0.0), 2.0) * 0.32;
	ALBEDO = tint * light * glow;
}
