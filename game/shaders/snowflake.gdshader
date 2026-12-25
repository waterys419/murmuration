shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Falling snow. Close by, each flake is a six-armed crystal of its own shape, slowly turning; far away it is a soft round dot.
uniform vec4 tint : source_color = vec4(0.95, 0.95, 1.0, 1.0);
uniform float grow = 1.8;

varying flat vec4 own;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	own = vec4(hash(id), hash(id * 1.7), hash(id * 2.3), hash(id * 3.1));
	float turn = own.x * TAU + TIME * (own.y - 0.5) * 1.2;
	float c = cos(turn);
	float s = sin(turn);
	// a little tilt, so not every flake lies flat to the eye
	float wide = 2.0 * abs(VERTEX.x) * grow * mix(0.75, 1.15, own.z);
	// some flakes keep a size that shows their arms however far they are, and none fills the view close by
	float away = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	float showy = step(0.95, hash(id * 4.7));
	wide = max(wide, showy * away * mix(0.013, 0.03, own.y));
	wide = min(wide, away * 0.05);
	vec2 flat_at = sign(VERTEX.xy) * wide * 0.5;
	flat_at = vec2(c * flat_at.x - s * flat_at.y, s * flat_at.x + c * flat_at.y);
	flat_at.y *= mix(0.72, 1.0, own.w);
	VERTEX = vec3(flat_at, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float line_to(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float px = max(length(dFdx(q)), length(dFdy(q)));
	float r = length(q);
	float dot_a = exp(-r * r * 7.0);
	float crystal = smoothstep(0.24, 0.12, px);
	float a = dot_a;
	if (crystal > 0.0) {
		// one twelfth of the flake, mirrored round
		float sector = PI / 3.0;
		float ang = r > 0.0001 ? atan(q.y, q.x) : 0.0;
		ang = abs(mod(ang + sector * 0.5, sector) - sector * 0.5);
		vec2 p = r * vec2(cos(ang), sin(ang));
		vec2 lean = vec2(0.5, 0.8660254);
		float tip = 0.9;
		float d = line_to(p, vec2(0.0), vec2(tip, 0.0)) - 0.045;
		float at_1 = mix(0.3, 0.42, own.x);
		float at_2 = mix(0.54, 0.68, own.y);
		d = min(d, line_to(p, vec2(at_1, 0.0), vec2(at_1, 0.0) + lean * mix(0.14, 0.3, own.z)) - 0.036);
		d = min(d, line_to(p, vec2(at_2, 0.0), vec2(at_2, 0.0) + lean * mix(0.12, 0.26, own.w)) - 0.034);
		// a small plate in the middle: full on some, a ring on others
		float plate = dot(p, vec2(0.8660254, 0.5)) - mix(0.12, 0.24, own.w);
		d = min(d, own.x > 0.5 ? plate : abs(plate) - 0.03);
		float shape = smoothstep(px, -px, d);
		a = mix(dot_a, max(shape * 0.95, exp(-r * r * 5.0) * 0.14), crystal);
	}
	// nothing right at the quad's edge
	a *= smoothstep(1.0, 0.93, r);
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
