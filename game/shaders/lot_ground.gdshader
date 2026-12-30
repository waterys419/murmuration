shader_type spatial;
render_mode cull_back;
// The floor of the lot: trodden earth, tar, bare concrete, and the soot that is left at the end.
#include "res://shaders/lot_state.gdshaderinc"
uniform vec4 road_line[16];  // from, to
uniform vec2 road_how[16];  // half as wide as this, and 1 for concrete
uniform int road_count = 0;
uniform float flood = 0.0;  // how far the water from the tower has run
uniform vec4 flood_from = vec4(0.0);  // place and direction
uniform float shine = 0.0;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = VERTEX;
	wn = NORMAL;
}
void fragment() {
	vec2 p = wpos.xz;
	vec3 n = normalize(wn);
	float dist = distance(wpos, CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(30.0, 110.0, dist);
	float n1 = sn_noise(p * 0.11);
	float n2 = sn_noise(p * 0.9 + 3.0);
	float n3 = sn_noise(p * 6.0);
	vec3 col = mix(vec3(0.085, 0.066, 0.048), vec3(0.125, 0.100, 0.072), n1 * 0.6 + n2 * 0.4) * (0.85 + 0.3 * n3 * near);
	float rough = 0.95;
	float best = -100.0;
	vec4 line = vec4(0.0);
	vec2 how = vec2(0.0);
	for (int i = 0; i < road_count; i++) {
		vec2 a = road_line[i].xy;
		vec2 b = road_line[i].zw;
		float u = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
		float d = road_how[i].x - distance(p, mix(a, b, u));
		if (d > best) { best = d; line = road_line[i]; how = road_how[i]; }
	}
	float on_road = smoothstep(-0.25, 0.25, best + (n2 - 0.5) * 0.5);
	vec3 tar = vec3(0.030, 0.031, 0.036) * (0.75 + 0.5 * n2) * (0.9 + 0.25 * n3 * near);
	vec3 stone = vec3(0.150, 0.146, 0.138) * (0.80 + 0.3 * n2);
	vec2 dir = normalize(line.zw - line.xy + vec2(0.0001));
	float along = dot(p - line.xy, dir);
	float across = dot(p - line.xy, vec2(-dir.y, dir.x));
	float px = max(fwidth(across), 0.02);
	float mid = smoothstep(0.10 + px, 0.10, abs(across)) * step(0.45, fract(along / 5.0));
	if (how.y > 0.5) {
		mid = max(smoothstep(0.09 + px, 0.09, abs(abs(across) - 1.8)) * step(0.5, fract(along / 6.0)), 0.0);
		stone *= 1.0 - 0.4 * smoothstep(0.06 + px, 0.05, abs(fract(along / 8.0) - 0.5) * 8.0);
	}
	vec3 road = mix(tar, stone, how.y);
	road = mix(road, vec3(0.42, 0.36, 0.20), mid * 0.55 * (0.6 + 0.4 * n3));
	col = mix(col, road, on_road);
	rough = mix(rough, 0.62 - 0.1 * n2, on_road);
	// painted kerb
	float kerb = smoothstep(0.35, 0.15, abs(best + 0.1)) * (1.0 - how.y);
	col = mix(col, vec3(0.16, 0.155, 0.15), kerb * 0.7);
	// soot, with a few embers in it
	float soot = soot_at(p / SPAN + 0.5);
	col *= 1.0 - 0.78 * soot * (0.6 + 0.4 * n2);
	float breath = 0.5 + 0.5 * sin(flick * 0.5 + n1 * 20.0 + n2 * 9.0);
	float ember = (1.0 + 1.4 * hush) * soot * soot * smoothstep(0.88, 0.99, sn_noise(p * 9.0 + 9.0)) * (0.15 + 0.85 * breath * breath) * smoothstep(0.45, 0.75, n2) * (1.0 - on_road * 0.7);
	// the flood
	float wet = 0.0;
	if (flood > 0.0) {
		vec2 f = p - flood_from.xy;
		float fa = dot(f, flood_from.zw);
		float fc = abs(dot(f, vec2(-flood_from.w, flood_from.z)));
		wet = smoothstep(0.0, 4.0, flood - fa + (n2 - 0.5) * 5.0) * smoothstep(-9.0, -3.0, fa) * smoothstep(11.5, 8.0, fc + (n1 - 0.5) * 5.0) * smoothstep(0.0, 0.2, shine);
		col = mix(col, vec3(0.012, 0.018, 0.026), wet * 0.8 * shine);
		rough = mix(rough, 0.08, wet * shine);
		ember *= 1.0 - wet;
	}
	vec3 light = fire_light(wpos, n);
	vec3 emit = col * light * 0.8 * (0.75 + 0.5 * n2);
	// wet tar and water give the light back in long streaks
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float glossy = max(wet * shine, on_road * (1.0 - how.y) * 0.22);
	if (glossy > 0.01) {
		vec2 r = normalize(v.xz + vec2(0.0001));
		float grazing = pow(1.0 - abs(v.y), 3.0);
		vec3 sum = vec3(0.0);
		for (int k = 1; k <= 4; k++) {
			sum += glow_at((p + r * float(k) * 7.0 + (n2 - 0.5) * 2.0) / SPAN + 0.5).rgb;
		}
		emit += sum * 0.055 * glossy * (0.25 + grazing);
	}
	// past the fence the ground goes over into the dark valley
	float away = smoothstep(228.0, 282.0, length(p));
	ALBEDO = col * (1.0 - away);
	EMISSION = (emit + vec3(1.0, 0.22, 0.03) * ember * (0.8 + 2.4 * smoothstep(70.0, 170.0, dist))) * (1.0 - away) + vec3(0.012, 0.013, 0.020) * away;
	ROUGHNESS = rough;
	SPECULAR = (0.25 + 0.3 * wet) * (1.0 - away);
}
