shader_type spatial;
render_mode cull_disabled, shadows_disabled, world_vertex_coords;
// For a moment small green leaves and flowers stand where the ashes were.
#include "res://shaders/lot_state.gdshaderinc"
varying flat vec3 who;  // seed, seed, how far it has grown
varying vec3 wpos;

void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 1.0 - UV.y);
	float s = INSTANCE_CUSTOM.y;
	float s2 = INSTANCE_CUSTOM.z;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 d = cell(int(INSTANCE_CUSTOM.x + 0.5), 3);
	float age = now - d.w - 0.7 - s * 0.9;
	float grow = smoothstep(0.0, 1.0, age) * (1.0 - smoothstep(3.6, 5.2, age));
	if (grow <= 0.01) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	} else {
		vec3 to = CAMERA_POSITION_WORLD - at;
		vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
		float tall = mix(0.55, 1.25, s2) * grow;
		float sway = sin(flick * 1.1 + s * 30.0) * 0.10 * (1.0 - quiet);
		VERTEX = at + side * (corner.x * mix(0.7, 1.05, s) * (0.4 + 0.6 * grow) + sway * corner.y * corner.y) + vec3(0.0, corner.y * tall, 0.0);
	}
	who = vec3(s, s2, grow);
	wpos = VERTEX;
}
float leaf(vec2 p, vec2 a, float turn, float l, float w) {
	p -= a;
	float c = cos(turn);
	float sn = sin(turn);
	p = vec2(p.x * c + p.y * sn, -p.x * sn + p.y * c);
	float v = p.y / l;
	p.x -= 0.25 * v * v * l * sign(turn);
	return step(0.0, v) * step(v, 1.0) * step(abs(p.x), w * sin(clamp(v, 0.0, 1.0) * 3.1416) * (1.0 - 0.35 * v));
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float s = who.x;
	float a = 0.0;
	float vein = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i);
		float side = mod(k, 2.0) * 2.0 - 1.0;
		a = max(a, leaf(p, vec2(0.0, 0.02 + 0.05 * k), side * (0.95 - 0.17 * k + 0.2 * s), 0.62 - 0.05 * k, 0.13));
	}
	float stem = step(abs(p.x - 0.05 * sin(p.y * 3.0 + s * 6.0)), 0.022) * step(p.y, 0.80);
	vec3 green = mix(vec3(0.10, 0.34, 0.05), vec3(0.26, 0.52, 0.08), p.y + 0.3 * who.y);
	vec3 col = green;
	// one of two has a flower
	float bloom = 0.0;
	if (who.y > 0.45) {
		vec2 q = (p - vec2(0.05 * sin(2.4 + s * 6.0), 0.80)) * vec2(1.0, 1.25);
		float r = length(q);
		float ang = atan(q.y, q.x) + s * 6.0;
		float petal = 0.10 + 0.13 * abs(cos(ang * 2.5));
		bloom = step(r, petal * smoothstep(0.45, 1.0, who.z));
		vec3 ink = s < 0.4 ? vec3(0.92, 0.80, 0.62) : (s < 0.75 ? vec3(0.90, 0.26, 0.30) : vec3(0.98, 0.58, 0.14));
		col = mix(col, mix(ink, vec3(1.0, 0.62, 0.10), step(r, 0.055)), bloom);
	}
	if (max(max(a, stem), bloom) < 0.5) { discard; }
	vec3 light = fire_light(wpos, vec3(0.0, 1.0, 0.0));
	ALBEDO = col;
	EMISSION = col * (light * 0.9 + vec3(0.20, 0.17, 0.12)) + col * bloom * 0.12;
	ROUGHNESS = 0.8;
}
