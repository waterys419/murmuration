shader_type spatial;
render_mode cull_disabled;
// The meadow floor: grass, stone and wood under the moon. Where birds pass close by, the grass
// gives off a little warm light of its own, then settles back to dark.
#include "res://shaders/wake.gdshaderinc"

uniform vec3 haze_col : source_color = vec3(0.1, 0.12, 0.2);
uniform float haze = 0.002;
uniform vec3 glow_col : source_color = vec3(0.55, 0.85, 0.32);
uniform float glow = 1.0;
varying vec3 wpos;
varying vec3 mpos;
varying float side;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.91, 78.23))) * 43758.5453); }

void vertex() {
	mpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = sign(MODEL_MATRIX[1].y);
}

void fragment() {
	// below the water line belongs to neither the meadow nor its reflection
	if (wpos.y * side < 0.0) {
		discard;
	}
	int kind = int(UV.x + 0.5);
	vec3 alb = COLOR.rgb;
	if (kind == 0) {
		alb *= 0.8 + 0.35 * hash(floor(mpos.xz * 1.5));
	} else if (kind == 1) {
		alb *= 0.85 + 0.3 * hash(floor(mpos.xz * 3.0 + mpos.y));
	}
	ALBEDO = alb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	if (kind == 0 && side > 0.0 && dist < 260.0) {
		vec2 v;
		float w = wake_at(wpos.xz, v);
		EMISSION = glow_col * w * glow * 0.11;
	}
	if (kind == 3) {
		FOG = vec4(haze_col, (1.0 - exp(-dist * haze * 0.6)) * mix(0.75, 0.9, UV.y));
	} else {
		FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.6));
	}
}
