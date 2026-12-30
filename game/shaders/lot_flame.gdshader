shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Tongues of flame on whatever burns. Each knows its cell and its place on it, and stands up when the
// fire has walked that far. It sways and licks; it never flashes.
#include "res://shaders/lot_state.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec4 who;  // seed, how strong, how old, colour
varying flat float wide_k;

void vertex() {
	vec2 corner = vec2(UV.x - 0.5, 0.5 - UV.y);
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 a = cell(id, 0);
	vec4 b = cell(id, 1);
	vec4 c = cell(id, 2);
	vec3 at = MODEL_MATRIX[3].xyz;
	float age = now - a.x - distance(at, b.xyz) / b.w;
	float life = a.z * (a.w > 2.5 ? 1.0 : 1.25);
	float p = 0.0;
	if (age > 0.0 && now < a.y && age < life) {
		p = min(age / min(0.3 * life, 1.4) + 0.1, 1.0) * smoothstep(0.0, 0.5, (life - age) / life);
	}
	// put out: it goes down in half a second
	float cold = now - a.y;
	if (cold >= 0.0 && cold < 0.6) {
		float was = a.y - a.x - distance(at, b.xyz) / b.w;
		if (was > 0.0 && was < life) { p = (1.0 - cold / 0.6) * 0.7; }
	}
	float dist = distance(at, CAMERA_POSITION_WORLD);
	// she comes, and they lie down
	p *= 1.0 - 0.6 * rush * smoothstep(60.0, 26.0, dist);
	p *= (1.0 - hush) * (1.0 - mended(cell(id, 3), at));
	// far away every third one is enough, and it is bigger
	float keep = fract(INSTANCE_CUSTOM.y * 7.31);
	float far = smoothstep(110.0, 190.0, dist);
	if (keep < far * 0.6) { p = 0.0; }
	who = vec4(INSTANCE_CUSTOM.y, p, age, c.y);
	if (p <= 0.004) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	} else {
		int m = int(c.x + 0.5);
		if (m > 0) { at = moved(m, at); }
		vec3 to = CAMERA_POSITION_WORLD - at;
		vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
		float sway = sin(flick * (1.3 + who.x) + who.x * 40.0);
		float tall = INSTANCE_CUSTOM.z * (0.45 + 0.75 * p) * (1.0 + 0.10 * sway) * (1.0 + far * 0.5);
		float w = tall * (0.80 + 0.45 * fract(who.x * 13.0));
		wide_k = 1.0;
		vec3 lean = vec3(drift[1].x, 0.0, drift[1].z) * 0.32;
		at -= normalize(to) * -0.35;
		VERTEX = at + side * corner.x * w + vec3(0.0, (corner.y + 0.42) * tall, 0.0) + lean * max(corner.y + 0.5, 0.0) * tall * 0.5;
		// nothing stands between you and the camera
		vec3 v = me - CAMERA_POSITION_WORLD;
		float l = length(v);
		float along = clamp(dot(at - CAMERA_POSITION_WORLD, v / max(l, 0.01)), 0.0, l);
		float beside = distance(at, CAMERA_POSITION_WORLD + v / max(l, 0.01) * along);
		who.y *= mix(0.10, 1.0, smoothstep(1.0, 5.0, beside + max(along - l + 3.0, 0.0))) * smoothstep(3.0, 13.0, dist);
	}
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = flick * mix(1.25, 0.55, quiet) + who.x * 31.0;
	float n1 = sn_noise(vec2(p.x * 1.3 + who.x * 9.0, p.y * 1.4 - t * 1.05));
	float n2 = sn_noise(vec2(p.x * 3.1 - who.x * 5.0, p.y * 2.7 - t * 2.0));
	float n3 = sn_noise(vec2(p.x * 7.0 + who.x * 3.0, p.y * 5.2 - t * 3.3));
	// it bends more the higher it gets, and tears into tongues at its top
	float x = p.x + ((n1 - 0.5) * 1.25 + (n2 - 0.5) * 0.45) * p.y;
	float w = mix(0.80, 0.16, smoothstep(0.0, 1.0, p.y)) * smoothstep(-0.10, 0.16, p.y);
	float body = 1.0 - abs(x) / max(w, 0.02);
	float f = body * 0.85 + (n2 * 0.8 + n3 * 0.6 - 0.70) * (0.45 + p.y * 1.5) - p.y * p.y * 0.55;
	f = clamp(f, 0.0, 1.0) * smoothstep(0.0, 0.22, p.y) * smoothstep(1.0, 0.70, p.y) * smoothstep(1.0, 0.65, abs(p.x));
	float hot = f * (1.10 - p.y * 0.75);
	vec3 tint = fire_tint(who.w);
	vec3 rim = who.w > 0.5 ? tint * vec3(0.70) : vec3(0.90, 0.10, 0.010);
	vec3 mid = who.w > 0.5 ? mix(tint, vec3(1.0), 0.10) : vec3(1.0, 0.30, 0.030);
	vec3 core = who.w > 0.5 ? mix(tint, vec3(1.0), 0.50) : vec3(1.0, 0.62, 0.20);
	vec3 col = mix(rim, mid, smoothstep(0.05, 0.40, hot));
	col = mix(col, core, smoothstep(0.45, 1.0, hot));
	float a = smoothstep(0.0, 0.55, f) * who.y;
	// no hard cut where a tongue goes through a wall or a beam
	float z = texture(depth_tex, SCREEN_UV).r;
	if (z > 0.0) {
		vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		a *= smoothstep(-0.05, 0.75, VERTEX.z - there.z / there.w);
	}
	ALBEDO = col * a * (0.35 + 1.25 * hot);
	ALPHA = a * 0.62;
	PREMUL_ALPHA_FACTOR = 1.0;
}
