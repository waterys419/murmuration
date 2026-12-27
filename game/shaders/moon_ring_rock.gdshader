shader_type spatial;
render_mode unshaded, fog_disabled;
// Everything hard in the rings: splinters of ice (r = 1), rocks (r = 0) and the loose boulders,
// which wear a crust of ice. The light is worked out here; there are no shadows to draw.
#include "res://shaders/moon_light.gdshaderinc"
#include "res://shaders/moon_wake.gdshaderinc"
uniform float bob = 0.18;  // how far they rise and sink, in metres
uniform float crust = 0.0;  // 1 for the loose boulders; less, but not nothing, for the stone you fly yourself
uniform float basalt = 0.0;  // 1 for the dark stone you fly yourself
uniform float warm = 0.0;  // how brightly its veins glow after a bump
uniform vec4 part = vec4(0.0, -1000.0, 0.0, 0.0);  // who flies past, and how far the small pieces move aside
varying flat vec4 who;
varying flat vec3 note;  // the colour of the note a loose boulder sings, while it sings
varying vec3 at;
varying vec3 own;
varying vec3 world_n;
varying vec3 wake;

void vertex() {
	who = INSTANCE_CUSTOM;
	note = vec3(0.0);
	if (who.r < -0.5) {
		// D teal, E blue, G gold, A coral, B violet
		const vec3 cols[5] = vec3[](vec3(0.028, 0.791, 0.552), vec3(0.078, 0.434, 1.0), vec3(1.0, 0.565, 0.063), vec3(1.0, 0.195, 0.147), vec3(0.474, 0.198, 1.0));
		note = cols[int(-who.r - 0.5)] * floor(who.a) * 0.01;
		who.a = fract(who.a);
		who.r = 0.0;
	}
	own = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = sin(clock * 0.4 + who.g * 40.0) * bob * (1.0 - crust);
	at.y += up;
	vec3 mid = MODEL_MATRIX[3].xyz;
	if (part.w > 0.001) {
		vec3 off = mid - part.xyz;
		float d = length(off);
		float k = 1.0 - smoothstep(2.0, 14.0, d);
		at += off / max(d, 0.5) * k * k * part.w;
	}
	wake = who.r > 0.5 || crust > 0.5 ? wake_on(mid, clock) * (who.r > 0.5 ? 1.0 : 0.35) : vec3(0.0);
	world_n = mat3(MODEL_MATRIX) * NORMAL;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (too_close(at, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 1.2, 4.0)) {
		discard;
	}
	vec3 n = normalize(world_n);
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float facing = clamp(dot(n, view), 0.0, 1.0);
	vec3 seed = who.gba * 37.0;
	vec3 col;
	if (who.r > 0.5) {
		// ice: dark and deep where you look into it, bright along its edges
		float cloudy = noise3(own * 5.0 + seed) * 0.6 + noise3(own * 17.0 + seed) * 0.4;
		vec3 tilt = vec3(noise3(own * 9.0 + seed), noise3(own * 9.0 + seed + 5.0), noise3(own * 9.0 + seed + 11.0)) - 0.5;
		vec3 m = normalize(n + tilt * 0.35);
		vec3 deep = srgb(vec3(0.18, 0.322, 0.471));
		vec3 core = srgb(vec3(0.663, 0.902, 1.0));
		vec3 edge = srgb(vec3(0.91, 0.98, 1.0));
		vec3 body = mix(deep, core, 0.35 + 0.6 * cloudy);
		// light gets in on one side and comes out on the other
		float through = pow(max(dot(-view, normalize(sun_dir + m * 0.5)), 0.0), 3.0);
		float sun = max(dot(m, sun_dir), 0.0);
		col = body * (all_light(at, m, 1.0) * 0.75 + space_light * 3.0);
		col += core * sun_light * (through * 0.34 + pow(sun, 3.0) * 0.10);
		// a cold glow from inside, so none of them is ever a dull grey card
		col += mix(core, vec3(0.10, 0.42, 0.95), 0.55) * (0.05 + 0.16 * cloudy * cloudy) * glow_scale;
		col += edge * pow(1.0 - facing, 3.5) * (0.22 * sun_light + earth_light * 1.6 + vec3(0.02));
		vec3 h = normalize(sun_dir + view);
		col += sun_light * pow(max(dot(m, h), 0.0), 90.0) * 0.9;
		col += star_on(at, m) * 0.4 * core;
		// whatever colour passed by stays in the ice for a while
		col = mix(col, wake * (0.45 + 0.6 * cloudy + 0.7 * pow(1.0 - facing, 2.0)), clamp(max(wake.r, max(wake.g, wake.b)), 0.0, 0.85));
	} else {
		float g1 = noise3(own * 3.2 + seed);
		float g2 = noise3(own * 8.5 + seed);
		vec3 tilt = vec3(g2, noise3(own * 8.5 + seed + 7.0), noise3(own * 8.5 + seed + 13.0)) - 0.5;
		vec3 fine = vec3(noise3(own * 27.0 + seed), noise3(own * 27.0 + seed + 7.0), noise3(own * 27.0 + seed + 13.0)) - 0.5;
		n = normalize(n + tilt * 0.75 + fine * 0.35);
		vec3 stone = mix(srgb(vec3(0.306, 0.322, 0.376)), srgb(vec3(0.482, 0.498, 0.549)), smoothstep(0.35, 0.65, g1 + n.y * 0.18));
		stone *= 0.7 + 0.6 * g2;
		float vein = 1.0 - smoothstep(0.0, 0.035, abs(noise3(own * 1.7 + seed + 3.0) - 0.5));
		stone = mix(stone, srgb(vec3(0.761, 0.698, 0.6)), vein * 0.55 * smoothstep(0.4, 0.6, g1));
		if (crust > 0.0) {
			float cold = smoothstep(0.54, 0.62, noise3(own * 1.3 + seed * 2.0) * mix(0.72, 1.0, crust) + n.y * 0.08);
			vec3 frost = srgb(vec3(0.549, 0.851, 0.973));
			stone = mix(stone * mix(1.0, 0.30, basalt), frost * (0.25 + 0.45 * g2) * mix(0.35, 1.0, crust), cold * 0.75);
			col = stone * all_light(at, n, 1.0);
			vec3 h = normalize(sun_dir + view);
			col += sun_light * pow(max(dot(n, h), 0.0), 40.0) * 0.35 * cold * crust;
			vec3 seam = mix(srgb(vec3(0.886, 0.718, 0.471)), srgb(vec3(0.298, 0.910, 0.816)), smoothstep(0.35, 0.65, noise3(own * 1.1 + seed)));
			col += seam * vein * (0.10 + 0.5 * (1.0 - crust) + 1.1 * warm + who.a * 1.2) * glow_scale;
		} else {
			col = stone * all_light(at, n, 1.0);
		}
		col += wake * 0.12;
		col += note * (0.42 + 0.9 * pow(1.0 - facing, 1.6) + 0.35 * g2) * glow_scale;
	}
	ALBEDO = min(col, vec3(1.6));
}
