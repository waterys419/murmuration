shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light each star bird leaves behind it. No past is kept: the bend of the trail is worked out
// from how fast the bird goes and how far it leans, so it always follows the curve it is flying.
uniform float ahead = 0.0;
uniform float glow_scale = 1.0;
uniform float seconds = 0.62;
uniform float hop = 1.0;  // which bird of the flock each of these follows
varying float fade;
varying float across;
varying vec3 tone;

void vertex() {
	vec3 vel = INSTANCE_CUSTOM.xyz;
	float sp = length(vel);
	vec3 o = MODEL_MATRIX[3].xyz;
	if (sp < 3.0) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);
	} else {
		vec3 f = vel / sp;
		vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)) + vec3(0.0001, 0.0, 0.0));
		vec3 u = cross(r, f);
		vel = mat3(MODEL_MATRIX) * vel;
		f = mat3(MODEL_MATRIX) * f;
		r = mat3(MODEL_MATRIX) * r;
		u = mat3(MODEL_MATRIX) * u;
		vec3 off = VERTEX;  // where in its small group this bird flies
		float back = UV.x * seconds;
		// leaning over means turning: about this hard, to the side it leans
		float turn = clamp(INSTANCE_CUSTOM.w, -1.1, 1.1) * 20.0;
		vec3 at = o + r * off.x + u * off.y + f * (off.z - 0.35 + sp * ahead);
		at += -vel * back + r * turn * back * back * 0.5;
		vec3 way = normalize(-vel + r * turn * back);
		vec3 to = CAMERA_POSITION_WORLD - at;
		float dist = length(to);
		vec3 side = normalize(cross(way, to / dist) + vec3(0.0, 0.0001, 0.0));
		float wide = max(0.05, dist * 0.0011) * (1.0 - UV.x * 0.6);
		at += side * (UV.y - 0.5) * 2.0 * wide;
		fade = (1.0 - UV.x) * smoothstep(5.0, 16.0, dist) * min(1.0, 0.07 / max(dist * 0.0011, 0.0001) + 0.4);
		across = UV.y * 2.0 - 1.0;
		float hue = fract(COLOR.r * 13.7 + float(INSTANCE_ID) * hop * 0.618034);
		tone = hue < 0.5 ? vec3(0.392, 0.838, 1.0) : (hue < 0.82 ? vec3(1.0, 0.791, 0.418) : vec3(0.9, 0.5, 1.0));
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	}
}
void fragment() {
	float k = clamp(fade, 0.0, 1.0);
	ALBEDO = tone * k * k * max(1.0 - across * across, 0.0) * 0.42 * mix(0.45, 1.0, glow_scale);
}
