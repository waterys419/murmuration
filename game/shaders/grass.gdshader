shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;
// Tall meadow grass and its night flowers: a slow sway, moonlit tips, and a warm glow that wakes
// as birds pass. COLOR.b marks a petal; INSTANCE_CUSTOM.b picks its colour.
#include "res://shaders/wake.gdshaderinc"

uniform vec3 base_col : source_color = vec3(0.045, 0.068, 0.04);
uniform vec3 tip_col : source_color = vec3(0.3, 0.38, 0.27);
uniform vec3 sheen_col : source_color = vec3(0.5, 0.58, 0.72);
uniform vec3 petal_a : source_color = vec3(0.93, 0.94, 1.0);
uniform vec3 petal_b : source_color = vec3(0.78, 0.7, 0.98);
uniform vec3 glow_col : source_color = vec3(0.55, 0.85, 0.32);
uniform float glow = 1.0;
uniform float clock;
uniform float wind = 0.2;
uniform vec3 haze_col : source_color = vec3(0.1, 0.12, 0.2);
uniform float haze = 0.002;
varying vec3 wpos;
varying float hf;
varying float lit;
varying float shade;
varying float petal;
varying float tint;
varying float gust;

void vertex() {
	hf = COLOR.g;
	shade = INSTANCE_CUSTOM.r * COLOR.r;
	petal = COLOR.b;
	tint = INSTANCE_CUSTOM.b;
	float ph = INSTANCE_CUSTOM.g;
	vec3 o = MODEL_MATRIX[3].xyz;
	// a slow wave of wind moving across the meadow
	float wave = sin(clock * 0.55 + o.x * 0.05 + o.z * 0.035) * 0.6 + sin(clock * 1.3 + ph) * 0.25;
	// where the wind leans the grass over, the blades show the moon their pale side
	gust = smoothstep(0.25, 1.0, sin(clock * 0.55 + o.x * 0.05 + o.z * 0.035 + sin(o.z * 0.11) * 0.7));
	float bend = hf * hf * (0.06 + wind * 0.12) * wave;
	vec2 v;
	lit = wake_at(o.xz, v);
	VERTEX.x += bend;
	VERTEX.z += bend * 0.4;
	// the blades lean along the birds' wake for a moment
	VERTEX.xz += v * hf * hf * 0.02;
	wpos = VERTEX;
}

void fragment() {
	vec3 col = mix(base_col, tip_col, hf) * shade;
	col = mix(col, sheen_col * shade, gust * hf * hf * 0.3);
	col = mix(col, mix(petal_a, petal_b, tint), petal);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	// far away the blades are thinner than a pixel: let them melt into the meadow, or they sparkle
	float near = 1.0 - smoothstep(35.0, 130.0, dist) * 0.8;
	col = mix(mix(base_col, tip_col, 0.22), col, max(near, petal));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.05, 0.06, 0.04) * hf;
	EMISSION = glow_col * lit * glow * hf * hf * 0.5 + col * petal * (0.13 + lit * 0.35)
		// the night sky shines through the tips, so the grass never goes black against the moon
		+ haze_col * hf * hf * (0.5 + 0.5 * gust) * (1.0 - petal) * near;
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.6));
}
