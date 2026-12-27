shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The shimmer round everything that can sing: from a little way off a few slow glints in the colour
// of its note, and a round glow while it sounds. CUSTOM: the colour, and how loud it sings now.
uniform vec3 who = vec3(0.0, -1000.0, 0.0);  // whoever is listening
uniform float clock = 0.0;
uniform float turning = 1.0;  // 0 keeps the glints still
uniform float glow_scale = 1.0;
varying flat vec3 tint;
varying flat float song;
varying flat float far;
varying flat float seed;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	seed = fract(float(INSTANCE_ID) * 0.618034);
	float d = distance(mid, who);
	tint = INSTANCE_CUSTOM.rgb;
	song = INSTANCE_CUSTOM.a;
	far = smoothstep(110.0, 62.0, d) * smoothstep(size * 0.9 + 2.0, size * 2.6 + 6.0, distance(mid, CAMERA_POSITION_WORLD));
	size *= 1.0 + 0.5 * song;
	if (far < 0.002) {
		size = 0.0;
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(mid, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float edge = smoothstep(1.0, 0.45, d);
	float k = exp(-d * d * 7.0) * (0.030 + 0.44 * song) + exp(-d * 3.2) * (0.030 + 0.16 * song);
	for (int i = 0; i < 5; i++) {
		float s = fract(seed * 7.0 + float(i) * 0.381966);
		float a = TAU * s + clock * 0.16 * turning * (i % 2 == 0 ? 1.0 : -1.0) + float(i) * 1.3;
		vec2 o = q - vec2(cos(a), sin(a)) * (0.40 + 0.38 * fract(s * 5.3));
		float beat = 0.5 + 0.5 * sin(clock * (0.55 + 0.35 * s) * mix(0.5, 1.0, turning) + s * 40.0);
		float r = dot(o, o);
		float cross_ = exp(-abs(o.x) * 60.0 - abs(o.y) * 14.0) + exp(-abs(o.y) * 60.0 - abs(o.x) * 14.0);
		k += (exp(-r * 900.0) * 1.1 + cross_ * 0.30) * beat * beat * (0.75 + song);
	}
	ALBEDO = tint * k * edge * far * mix(0.45, 1.0, glow_scale);
}
