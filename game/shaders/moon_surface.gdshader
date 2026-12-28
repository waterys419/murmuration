shader_type spatial;
render_mode unshaded, fog_disabled;
// The ground of the ringed moon. Its hills and craters come from one height picture, which also
// throws their shadows; ever smaller pits are added as you come close.
#include "res://shaders/moon_light.gdshaderinc"
uniform sampler2D relief : filter_linear, repeat_disable;
uniform float crystal_glow = 0.0;  // how brightly the middle crater is lit from its crystals
varying vec3 at;
varying vec3 round_n;

float land(vec2 p) {
	float r2 = dot(p, p);
	return sqrt(max(25600.0 - r2, 0.0)) - 142.0 + textureLod(relief, p / 320.0 + 0.5, 0.0).r;
}
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	round_n = NORMAL;
}

// Small round pits, each with a soft rim: which way the ground leans because of them.
vec2 pits(vec2 p, float cell, float seed, out float floor_dark) {
	vec2 q = p / cell;
	vec2 i = floor(q - 0.5);
	vec2 lean = vec2(0.0);
	floor_dark = 0.0;
	for (int y = 0; y < 2; y++) {
		for (int x = 0; x < 2; x++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 h = hash22(c + seed);
			float size = mix(0.12, 0.46, h.x * h.x);
			vec2 d = q - (c + 0.5 + (h - 0.5) * (0.96 - size * 2.0));
			float k = length(d) / size;
			if (k < 1.0 && fract(h.y * 7.3) < 0.62) {
				// down into a bowl, up over the rim, and gone at the edge
				float slope = k < 0.62 ? k * 1.5 : 0.93 - (k - 0.62) * 6.0;
				slope *= smoothstep(1.0, 0.86, k);
				lean += d / max(length(d), 0.0001) * slope * (0.4 + 0.6 * h.x);
				floor_dark = max(floor_dark, smoothstep(0.6, 0.0, k));
			}
		}
	}
	return lean;
}

void fragment() {
	vec3 n = normalize(round_n);
	float sunlit = 1.0;
	float r = length(at.xz);
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float dark = 0.0;
	float cap = smoothstep(-58.0, -22.0, at.y);
	if (cap > 0.0) {
		float e = 1.3;
		vec2 slope = vec2(land(at.xz + vec2(e, 0.0)) - land(at.xz - vec2(e, 0.0)), land(at.xz + vec2(0.0, e)) - land(at.xz - vec2(0.0, e))) / (2.0 * e);
		vec2 lean = vec2(0.0);
		float f1; float f2; float f3;
		lean += pits(at.xz, 11.0, 3.0, f1) * 0.5;
		dark += f1 * 0.35;
		float near = 1.0 - smoothstep(60.0, 150.0, dist);
		if (near > 0.0) {
			lean += pits(at.xz + 5.0, 4.1, 17.0, f2) * 0.42 * near;
			dark += f2 * 0.25 * near;
		}
		near = 1.0 - smoothstep(18.0, 55.0, dist);
		if (near > 0.0) {
			lean += pits(at.xz + 2.0, 1.25, 41.0, f3) * 0.34 * near;
			vec2 g = at.xz * 3.1;
			lean += (vec2(noise2(g), noise2(g + 71.0)) - 0.5) * 0.34 * near;
		}
		vec2 g2 = at.xz * 0.55;
		lean += (vec2(noise2(g2), noise2(g2 + 31.0)) - 0.5) * 0.09;
		float flat_k = cap;
		dark *= cap;
		n = normalize(mix(n, normalize(vec3(-slope.x - lean.x, 1.0, -slope.y - lean.y)), flat_k));
		// walk toward the sun and see whether a hill stands in the way
		float t = 1.4;
		for (int i = 0; i < 14; i++) {
			vec3 q = at + sun_dir * t + vec3(0.0, 0.25, 0.0);
			if (dot(q.xz, q.xz) > 24000.0 || q.y > 34.0) {
				break;
			}
			sunlit = min(sunlit, 0.5 + (q.y - land(q.xz)) * 7.0 / t);
			t *= 1.33;
		}
		sunlit = mix(1.0, smoothstep(0.0, 1.0, clamp(sunlit, 0.0, 1.0)), cap);
	}
	// dark old seas, pale highlands, and bright dust thrown out by the youngest craters
	vec3 q3 = at * 0.017;
	float seas = noise3(q3) * 0.55 + noise3(q3 * 2.3 + 9.0) * 0.3 + noise3(q3 * 6.1) * 0.15;
	float grain = noise3(at * 0.32) * 0.6 + noise3(at * 1.3) * 0.4;
	vec3 ground = mix(srgb(vec3(0.365, 0.388, 0.447)), srgb(vec3(0.62, 0.639, 0.682)), smoothstep(0.38, 0.58, seas));
	float rays = smoothstep(0.62, 0.8, noise2(vec2(atan(at.z - 58.0, at.x - 38.0) * 5.0, 2.0))) * smoothstep(80.0, 24.0, distance(at.xz, vec2(38.0, 58.0)));
	ground = mix(ground, srgb(vec3(0.843, 0.871, 0.91)), rays * 0.35);
	ground *= (0.78 + 0.44 * grain) * (1.0 - dark * 0.4);
	vec3 lit = ground * all_light(at, n, sunlit);
	// the crystals round the middle crater colour its walls
	float in_bowl = 1.0 - smoothstep(20.0, 50.0, r);
	lit += ground * vec3(0.55, 0.42, 0.6) * in_bowl * (0.05 + 0.5 * crystal_glow) * glow_scale * step(0.0, at.y);
	// a thin bright line where the sun catches the edge of the round moon
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float rim = pow(clamp(1.0 - dot(normalize(round_n), view), 0.0, 1.0), 5.0);
	lit += srgb(vec3(0.843, 0.871, 0.91)) * rim * (0.10 * sun_light * max(dot(round_n, sun_dir) + 0.25, 0.0) + earth_light * 0.8);
	// The lee: blue basalt, rose highlands and little rifts of luminous tide.
	// UV.x carries the irregular transition across both meshes.
	if (UV.x > 0.0) {
		float depth = length(at - vec3(0.0, -142.0, 0.0)) - 160.0;
		float seam = abs(fract(0.18 * depth + 1.7 * seas + grain * 0.24) - 0.5);
		float line = 1.0 - smoothstep(0.01, 0.055 + fwidth(seam), seam);
		vec3 dusk = mix(vec3(0.032,0.065,0.15),vec3(0.25,0.105,0.23),smoothstep(-3.0,8.0,depth + seas * 3.0));
		vec3 lee = dusk * (0.56 + 0.6 * grain) * (0.52 + 0.46 * all_light(at,n,1.0));
		lee += vec3(0.02,0.29,0.33) * glow_scale * (0.12 + 0.88 * line) * (1.0 - smoothstep(-5.0,2.0,depth));
		lit = mix(lit, lee, UV.x);
	}
	// Young rims and long, broken ejecta rays pick up the local light.
	lit += UV.y * (lit * 0.86 + vec3(0.042,0.053,0.072));
	ALBEDO = lit;
}
