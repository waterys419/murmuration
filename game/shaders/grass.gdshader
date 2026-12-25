shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;
// Tall meadow grass: a slow sway, moonlit tips, and a warm glow that wakes as birds pass.
#include "res://shaders/wake.gdshaderinc"

uniform vec3 base_col : source_color = vec3(0.03, 0.045, 0.022);
uniform vec3 tip_col : source_color = vec3(0.15, 0.19, 0.1);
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

void vertex() {
	hf = COLOR.g;
	shade = INSTANCE_CUSTOM.r * COLOR.r;
	float ph = INSTANCE_CUSTOM.g;
	vec3 o = MODEL_MATRIX[3].xyz;
	// a slow wave of wind moving across the meadow
	float wave = sin(clock * 0.55 + o.x * 0.05 + o.z * 0.035) * 0.6 + sin(clock * 1.3 + ph) * 0.25;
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
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.05, 0.06, 0.04) * hf;
	EMISSION = glow_col * lit * glow * hf * hf * 0.5;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.6));
}
