shader_type canvas_item;
render_mode blend_add, unshaded, skip_vertex_transform;
// The light of all fires, painted from above into one small picture, 512 metres wide. Three fields
// side by side: its colour, how high it burns, and what has already burned.
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D movers : filter_nearest, repeat_disable;
uniform float now = 0.0;
uniform float flick = 0.0;
uniform float quiet = 0.0;
uniform float hush = 0.0;
uniform float neon = 1.0;
uniform vec4 swarm[8];  // where you are, a few places in the swarm, and how bright
uniform vec4 swarm_tint = vec4(1.0, 0.45, 0.12, 1.0);
const float SPAN = 512.0;
const float SIDE = 128.0;
varying flat vec4 ink;
varying vec2 q;
varying flat float field;

vec3 fire_tint(float k) {
	if (k < 0.5) { return vec3(1.0, 0.36, 0.075); }
	if (k < 1.5) { return vec3(0.16, 1.0, 0.36); }
	if (k < 2.5) { return vec3(0.14, 0.42, 1.0); }
	if (k < 3.5) { return vec3(0.66, 0.20, 1.0); }
	return vec3(0.62, 0.80, 1.0);
}
void vertex() {
	// custom: cell, height, strength of a lamp (0: this is a fire), field
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	field = INSTANCE_CUSTOM.w;
	vec2 at = MODEL_MATRIX[3].xy;  // world x and z
	float y = INSTANCE_CUSTOM.y;
	float r = 15.0;
	vec3 col = vec3(0.0);
	if (id >= 60000) {
		vec4 s = swarm[id - 60000];
		at = s.xz;
		y = s.y;
		r = 17.0;
		col = swarm_tint.rgb * s.w;
	} else {
		vec4 a = texelFetch(cells, ivec2((id % 64) * 4, id / 64), 0);
		vec4 c = texelFetch(cells, ivec2((id % 64) * 4 + 2, id / 64), 0);
		float mend = smoothstep(0.0, 2.4 + c.z * 0.10, now - texelFetch(cells, ivec2((id % 64) * 4 + 3, id / 64), 0).w);
		int m = int(c.x + 0.5);
		if (m > 0) {
			vec4 p = vec4(at.x, y, at.y, 1.0);
			at = vec2(dot(texelFetch(movers, ivec2(0, m), 0), p), dot(texelFetch(movers, ivec2(2, m), 0), p));
			y = dot(texelFetch(movers, ivec2(1, m), 0), p);
		}
		float age = now - a.x;
		if (INSTANCE_CUSTOM.z > 0.0) {
			// a neon sign or a lit window: it shines until its cell burns
			r = 9.0;
			col = COLOR.rgb * INSTANCE_CUSTOM.z * neon * max(1.0 - smoothstep(0.0, 1.0, age), mend * mend);
		} else if (field > 1.5) {
			r = 2.5 + c.z * 0.75;
			col = vec3(smoothstep(0.0, 6.0, age), 0.0, 0.0) * 0.6 * (1.0 - mend);
		} else {
			float p = 0.0;
			if (age > 0.0 && age < c.w && now < a.y) {
				p = min(age / min(0.25 * c.w, 1.6) + 0.15, 1.0) * clamp((c.w - age) / (c.w * 0.4), 0.0, 1.0);
			}
			float sway = 1.0 + 0.16 * sin(flick * 2.1 + float(id)) * sin(flick * 1.3 + float(id) * 2.7) * (1.0 - quiet);
			// long after, a little of the light stays
			float late = smoothstep(c.w * 0.7, c.w * 1.1, age) * step(2.5, a.w) * step(a.w, 3.5) * (now < a.y ? 1.0 : 0.0) * 0.030 * exp(-max(age - c.w, 0.0) / 160.0);
			col = fire_tint(c.y) * (p * sway * min(c.z, 7.0) * 0.105 * (1.0 - 0.94 * hush) + late * (1.0 + 0.8 * hush)) * (1.0 - mend);
			// while she mends it, it shines warm and soft
			col += vec3(1.0, 0.60, 0.30) * mend * (1.0 - mend) * min(c.z, 6.0) * 0.020 * step(now, 900000.0);
		}
	}
	if (field > 0.5 && field < 1.5) { col = vec3(max(col.r, max(col.g, col.b)) * max(y, 0.0) / 32.0, 0.0, 0.0); }
	if (max(col.r, max(col.g, col.b)) < 0.0005) { r = 0.0; }
	ink = vec4(col, 1.0);
	q = VERTEX * 2.0;
	vec2 px = (at / SPAN + 0.5) * SIDE;
	px.x = clamp(px.x, 0.0, SIDE) + field * SIDE;
	VERTEX = px + q * r / SPAN * SIDE * 2.0;
}
void fragment() {
	float d = dot(q, q);
	float g = field > 1.5 ? smoothstep(0.34, 0.10, d) : exp(-d * 9.0) + 0.16 * exp(-d * 2.6) * smoothstep(1.0, 0.6, d);
	// do not paint into the next field
	float x = FRAGCOORD.x / SIDE;
	if (x < field || x >= field + 1.0 || d > 1.0) { discard; }
	COLOR = vec4(ink.rgb * g, 1.0);
}
