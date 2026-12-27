shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Feathers that burst out, slow at once and rock their way down. Packed like west_puff.
// Column 0: size, when, how long. Column 1: which way it is thrown. Column 2: tone, turn, own number.
uniform float clock = 0.0;
uniform vec3 wind = vec3(1.0, 0.0, 0.3);
uniform float day = 1.0;
varying flat vec2 own;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	float t = clock - a.y;
	float age = t / max(a.z, 0.01);
	if (age < 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0);
		own = vec2(0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(0.0), vec4(0.0), vec4(0.0), vec4(MODEL_MATRIX[3].xyz, 1.0));
	} else {
		float slow = (1.0 - exp(-3.2 * t)) / 3.2;
		float rock = sin(t * 2.6 + c.z * 40.0);
		vec3 at = MODEL_MATRIX[3].xyz + b * slow + wind * (t - slow) * 0.4;
		at += vec3(cos(c.z * 50.0), 0.0, sin(c.z * 50.0)) * rock * 0.55 * min(t, 1.0);
		at.y -= max(t - 0.25, 0.0) * 1.15 - 0.16 * cos(t * 5.2 + c.z * 80.0) * min(t, 1.0);
		at.y = max(at.y, 0.08);
		float turn = c.y + t * 0.7;
		vec3 x = normalize(vec3(cos(turn), 0.55 * rock, sin(turn)));
		vec3 y = normalize(cross(x, normalize(vec3(0.3 * rock, 1.0, 0.45))));
		own = vec2(c.x, smoothstep(0.0, 0.02, age) * (1.0 - smoothstep(0.75, 1.0, age)));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * a.x, 0.0), vec4(y * a.x * 0.32, 0.0), vec4(cross(x, y) * a.x, 0.0), vec4(at, 1.0));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float wide = 0.95 * pow(clamp(1.0 - q.x * q.x, 0.0, 1.0), 0.6) * (0.72 - 0.28 * q.x);
	float vane = abs(q.y);
	float split = 0.10 * step(0.6, fract(q.x * 3.0 + 0.4));
	ALPHA = own.y * (1.0 - smoothstep(wide - 0.12 - split, wide - split, vane));
	vec3 col = mix(vec3(0.055, 0.045, 0.045), vec3(0.42, 0.37, 0.31), own.x);
	col *= 0.85 + 0.25 * step(0.5, fract((vane * 0.6 - q.x) * 9.0));
	col = mix(col, vec3(0.6, 0.55, 0.48), 1.0 - smoothstep(0.02, 0.06, vane));
	ALBEDO = col * (0.35 + 0.65 * day);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
