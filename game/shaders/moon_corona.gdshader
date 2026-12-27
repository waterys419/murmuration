shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The glow round the star, the ring of light when it shines, and twelve small sparks that circle it.
// COLOR.r: which piece this is (0 the glow, 1 the ring, above that the sparks).
uniform float clock = 0.0;
uniform float flare = 0.0;
uniform float ring = 0.0;  // 0 to 1 while a wave of light runs outward
uniform float glow_scale = 1.0;
varying flat float piece;
varying float dim;

void vertex() {
	piece = floor(COLOR.r * 20.0 + 0.5);
	vec3 mid = MODEL_MATRIX[3].xyz;
	float size = 2.1 * (1.0 + 0.55 * flare);
	dim = 1.0;
	if (piece > 0.5 && piece < 1.5) {
		size = mix(1.5, 26.0, 1.0 - (1.0 - ring) * (1.0 - ring));
		dim = ring > 0.0 ? 1.0 - ring : 0.0;
	} else if (piece > 1.5) {
		float s = piece * 1.618;
		float a = clock * (0.35 + 0.25 * fract(s)) * (mod(piece, 2.0) < 0.5 ? 1.0 : -1.0) + s * 7.0;
		float r = 1.6 + fract(s * 3.3);
		vec3 up = normalize(vec3(sin(s * 5.0) * 0.6, 1.0, cos(s * 4.0) * 0.6));
		vec3 x = normalize(cross(up, vec3(0.0, 0.0, 1.0)));
		mid += (x * cos(a) + cross(up, x) * sin(a)) * r;
		size = 0.17;
		dim = 0.8 + 0.2 * sin(clock * 0.9 + s * 9.0);
	} else {
		mid += normalize(CAMERA_POSITION_WORLD - mid) * 0.2;
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(mid, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	vec3 col;
	if (piece < 0.5) {
		float rays = 0.86 + 0.14 * sin(atan(q.y, q.x) * 6.0 + sin(clock * 0.21) * 1.5) * smoothstep(0.2, 0.7, d);
		float k = exp(-d * d * 7.0) * 0.75 + exp(-d * 3.4) * 0.30;
		col = mix(vec3(1.0, 0.80, 0.42), vec3(1.0, 0.42, 0.16), smoothstep(0.2, 0.9, d)) * k * rays * (1.0 + 0.8 * flare);
	} else if (piece < 1.5) {
		float k = exp(-pow((d - 0.86) * 13.0, 2.0)) + exp(-pow((d - 0.72) * 6.0, 2.0)) * 0.18;
		col = vec3(1.0, 0.74, 0.36) * k * dim * dim * 0.38;
	} else {
		col = vec3(1.0, 0.86, 0.6) * (exp(-d * d * 14.0) * 1.3 + exp(-d * d * 3.0) * 0.2) * dim;
	}
	ALBEDO = col * smoothstep(1.0, 0.82, d) * mix(0.45, 1.0, glow_scale);
}
