shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Round bushes. They wake up with a gentle glow when birds pass close by, then slowly fade.
#include "res://shaders/wake.gdshaderinc"

uniform vec3 leaf_col : source_color = vec3(0.07, 0.11, 0.066);
uniform vec3 lit_col : source_color = vec3(0.3, 0.38, 0.26);
uniform vec3 glow_col : source_color = vec3(0.55, 0.85, 0.32);
uniform float glow = 1.0;
uniform float clock;
uniform float wind = 0.2;
uniform vec3 haze_col : source_color = vec3(0.1, 0.12, 0.2);
uniform float haze = 0.002;
uniform float far = 0.0;
varying vec3 wpos;
varying float open;
varying float shade;
varying float lit;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5453); }

void vertex() {
	open = COLOR.r;
	shade = INSTANCE_CUSTOM.r;
	float hf = COLOR.g;
	float ph = INSTANCE_CUSTOM.g;
	VERTEX.x += hf * hf * sin(clock * 0.6 + ph) * (0.01 + wind * 0.02);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lit = 0.0;
	if (far < 0.5) {
		vec2 v;
		lit = wake_at(MODEL_MATRIX[3].xz, v);
	}
}

void fragment() {
	// small leafy speckles
	float speck = hash3(floor(wpos * 5.0));
	vec3 col = mix(leaf_col, lit_col, open * 0.8) * shade * (0.75 + 0.5 * speck);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.04, 0.05, 0.04) * open;
	// the light lives inside the leaves: strongest where they open to the sky
	EMISSION = glow_col * lit * glow * (0.12 + 0.35 * open) * (0.6 + 0.8 * speck);
	// a rim of night light round the leaves, so a bush stays round and is never a black hole
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION += haze_col * (1.0 - far) * (0.14 + 0.9 * rim) * (0.35 + 0.65 * open) * (0.6 + 0.8 * speck);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.6));
}
