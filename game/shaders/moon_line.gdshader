shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One thin line of a constellation, from one star to another. Both keep gliding on between updates.
uniform float since = 0.0;  // seconds since the lines were last worked out
uniform float glow_scale = 1.0;
varying vec3 tint;
varying float along;
varying float across;

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * since;
	vec3 way = MODEL_MATRIX[0].xyz;
	vec3 at = a + way * UV.x;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float dist = length(to);
	vec3 side = normalize(cross(way, to) + vec3(0.0, 0.0001, 0.0));
	float wide = max(0.012, dist * 0.0009);
	at += side * (UV.y - 0.5) * 2.0 * wide * 2.0;
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a * smoothstep(3.0, 14.0, dist);
	along = UV.x;
	across = UV.y * 2.0 - 1.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float k = exp(-across * across * 5.0) * (1.0 - smoothstep(0.75, 1.0, abs(across)));
	// a little brighter at both ends, where the stars are
	k *= 0.7 + 0.8 * pow(clamp(abs(along * 2.0 - 1.0), 0.0, 1.0), 6.0);
	ALBEDO = tint * k * mix(0.45, 1.0, glow_scale);
}
