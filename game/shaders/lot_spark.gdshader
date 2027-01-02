shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// The murmuration of fire. Every bird of the flock is a handful of sparks here. When the flock folds
// and turns, the light runs through it just as the dark runs through the starlings.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float shrink = 0.5;  // the flock flies in bigger metres than ours
uniform float ahead = 0.0;
uniform float clock = 0.0;
uniform float gather = 0.0;  // the big breath in
uniform float size = 1.0;
uniform vec3 tint = vec3(1.0, 0.42, 0.10);
uniform float tinted = 0.0;
uniform float quiet = 0.0;
uniform float fade = 1.0;
uniform float body = 1.0;  // how much of the soft round glow there is
uniform float close = 3.0;  // nearer to the camera than this there are none, so that you see where you go
#include "res://shaders/dance.gdshaderinc"
varying vec4 look;

void vertex() {
	vec2 corner = UV - 0.5;
	vec3 vel = INSTANCE_CUSTOM.xyz * shrink;
	float sp = length(vel);
	if (sp < 0.001) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		look = vec4(0.0);
	} else {
		vec3 f = vel / sp;
		vec3 o = MODEL_MATRIX[3].xyz;
		float seed = UV2.x;
		float s2 = fract(seed * 17.31 + float(INSTANCE_ID) * 0.618);
		vec3 off = vec3(sin(seed * 91.0 + clock * (0.9 + s2)), sin(seed * 57.0 + clock * 1.3) * 0.7, sin(seed * 33.0 + clock * (0.7 + s2)));
		o += off * mix(1.15, 0.45, gather) + vel * ahead;
		vec3 move;
		vec3 shine;
		float lean;
		dance(o, vec3(0.0, 1.0, 0.0), float(INSTANCE_ID), clock, move, shine, lean);
		o += move;
		vec3 to = CAMERA_POSITION_WORLD - o;
		float dist = length(to);
		vec3 side = normalize(cross(f, to) + vec3(0.00001));
		float big = step(0.95, s2);  // now and then a soft round glow, so the swarm has a body
		float w = mix(max(0.018 + 0.022 * s2 * s2, dist * 0.00085), 0.55 + 0.4 * seed, big);
		float l = mix(0.05 + sp * mix(0.034, 0.022, quiet) * (0.5 + 0.8 * s2), 0.0, big);
		vec3 up = mix(f, normalize(cross(to / dist, side)), big);
		VERTEX = o - f * l * (0.5 - corner.y) + (side * corner.x + up * corner.y * mix(0.8, 1.0, big)) * 2.0 * w * size;
		float fold = abs(INSTANCE_CUSTOM.w);
		float tw = 0.75 + 0.25 * sin(clock * (4.0 + 5.0 * s2) + s2 * 60.0) * (1.0 - quiet);
		vec3 hot = mix(vec3(1.0, 0.11, 0.008), vec3(1.0, 0.40, 0.065), smoothstep(0.10, 1.05, s2 + fold * 0.35));
		vec3 col = mix(hot, mix(tint, hot, s2 * 0.45), tinted * 0.85);
		float bright = mix((0.55 + 1.3 * fold + 1.4 * gather) * tw * 1.9, (0.050 + 0.05 * fold) * body, big);
		// far away every spark is drawn a little wider than it is, so it gives a little less light
		bright *= mix(1.0, clamp(24.0 / (dist * 0.85), 0.30, 1.0), 1.0 - big);
		col = mix(col, col * vec3(1.0, 0.55, 0.4), big * (1.0 - tinted));
		col += shine * (1.0 - 0.8 * big);
		look = vec4(col, bright * fade * smoothstep(close * 0.5, close, dist));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = dot(q, q);
	ALBEDO = look.rgb * look.a * exp(-d * 3.0) * smoothstep(1.0, 0.6, d);
}
