shader_type spatial;
render_mode unshaded, fog_disabled;
// The ground of the ringed moon. Its hills and craters come from one height picture, which also
// throws their shadows; ever smaller pits are added as you come close.
#include "res://shaders/moon_light.gdshaderinc"
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D craters : filter_nearest, repeat_disable;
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

// Only a handful of strikes overlap each cell. Always evaluate the
// circular profile on the sphere itself, including across mesh boundaries.
vec4 record_at(int i) {
	return texelFetch(craters, ivec2(i % 512, i / 512), 0);
}

vec3 bowls(vec3 up, float footprint, inout vec3 normal, out float old_dust) {
	vec3 p = up * 160.0;
	ivec3 cell = ivec3(floor(p / 11.0)) + ivec3(16);
	vec2 entry = record_at(cell.x + 32 * cell.y + 1024 * cell.z).xy;
	vec3 wall = vec3(0.0);
	vec3 shade = vec3(0.0);
	old_dust = 1.0;
	// The atlas preserves impact order in every cell, oldest first.
	for (int i = 0; i < int(entry.y); i++) {
		vec4 strike = record_at(int(entry.x) + i);
		vec3 delta = p - strike.xyz;
		float radius = abs(strike.w);
		float k = length(delta) / radius;
		if (k >= 1.24) { continue; }
		float visible = 1.0 - smoothstep(0.24, 0.74, footprint / radius);
		vec3 outwards = delta - up * dot(up, delta);
		outwards /= max(length(outwards), 0.001);
		// The inner slope faces the centre. The outer skirt faces away.
		float inside = smoothstep(0.22, 0.86, k) * (1.0 - smoothstep(0.86, 1.0, k));
		float skirt = smoothstep(0.96, 1.045, k) * (1.0 - smoothstep(1.045, 1.24, k));
		float lip = 1.0 - smoothstep(0.018, 0.105, abs(k - 0.988));
		float floor_k = 1.0 - smoothstep(0.33, 0.96, k);
		float keep = 1.0 - visible * (1.0 - smoothstep(1.0, 1.15, k));
		wall *= keep;
		shade *= keep;
		old_dust *= keep;
		wall += outwards * (0.62 * skirt - 1.08 * inside) * visible;
		// Keep the relief legible on the unlit side, with a directional
		// blue bounce and a little luminous mineral on selected rims.
		float side = dot(outwards, normalize(sun_dir + vec3(-0.16,0.18,-0.38)));
		shade.x = max(shade.x, (0.44 * floor_k + inside * (0.23 + 0.27 * side)) * visible);
		shade.y += (lip * (0.36 + 0.22 * side) + inside * max(-side, 0.0) * 0.45) * visible;
		if (strike.w < 0.0 && k < 1.1) {
			float mineral = noise3(p * 0.39) + 0.27 * noise3(p * 1.6);
			shade.z += (lip + inside * 0.14) * visible * smoothstep(0.48, 0.79, mineral);
		}
	}
	normal = normalize(normal + wall);
	return min(shade, vec3(1.0));
}

// New ice sits on the actual terrain. No displaced geometry or floating decals.
uniform int ice_count = 0;
uniform vec4 ice_marks[13];
uniform vec4 ice_state[13];
// Measure distance to broken radial cuts in the tangent plane. Each sector
// has its own offset and fork point. The first and last sectors wrap together.
float fractures(vec3 v, vec3 axis, float k, float frost, float pixel) {
	vec3 east = normalize(cross(axis, abs(axis.y) < 0.9 ? vec3(0.0,1.0,0.0) : vec3(1.0,0.0,0.0)));
	vec2 xy = vec2(dot(v,east),dot(v,cross(axis,east)));
	if (dot(xy,xy) < 0.00001) { return 0.0; }
	float sector = atan(xy.y,xy.x) * (11.0 / 6.2831853) + 5.5;
	float seed = hash12(vec2(floor(sector),axis.z * 93.0));
	float cut = fract(sector) - 0.5 + (seed-0.5)*0.38;
	cut += 0.20*(frost-0.5) + 0.13*(noise3(v*2.4)-0.5) + 0.065*sin(seed*60.0+k*12.0);
	float fork = k - 0.18 - seed*0.36;
	float branch = cut + sign(seed-0.5)*fork*0.69;
	float d = length(xy)*0.5712;
	float width = mix(0.059,0.009,smoothstep(0.0,0.87,k));
	float line = 1.0-smoothstep(0.0,width+pixel,abs(cut)*d);
	float split = 1.0-smoothstep(0.0,width*0.62+pixel,abs(branch)*d);
	line = max(line,split*smoothstep(0.0,0.02,fork)*(1.0-smoothstep(0.14,0.34,fork)));
	return line*(1.0-smoothstep(0.47+seed*0.23,0.94,k))*width/(width+pixel);
}

vec3 frozen(vec3 up, vec3 lit, vec3 ground, float sunlit, float pixel, float lee_mix) {
	vec3 p = up * 160.0;
	for (int i = 0; i < ice_count; i++) {
		vec4 mark = ice_marks[i];
		vec3 v = p - mark.xyz;
		float k = length(v) / mark.w;
		vec3 state = ice_state[i].xyz;
		if (k > (state.x < 1.2 ? 2.5 : 1.24)) { continue; }
		float frost = noise3(p * 0.76);
		float ring = abs(k - 2.0 * state.x + frost * 0.08);
		vec3 dust = vec3(0.51,0.92,1.0) * (0.36 + frost);
		float flash = (1.0-smoothstep(0.01,0.15,ring)) * (1.0-smoothstep(0.2,1.2,state.x))
				+ (1.0-smoothstep(0.0,0.23,state.x)) * (1.0-smoothstep(0.0,1.6,k));
		if (k < 1.24) {
			// Match the inner slope and outer skirt of the atlas bowls.
			vec3 radial = v - up*dot(up,v);
			radial /= max(length(radial),0.001);
			float inside = smoothstep(0.22,0.86,k)*(1.0-smoothstep(0.86,1.0,k));
			float skirt = smoothstep(0.96,1.045,k)*(1.0-smoothstep(1.045,1.24,k));
			float lip = 1.0-smoothstep(0.012,0.088,abs(k-0.988));
			vec3 slope = normalize(up + radial*(0.62*skirt-1.08*inside));
			float side = dot(radial,normalize(sun_dir+vec3(-0.16,0.18,-0.38)));
			float floor_k = 1.0-smoothstep(0.30,0.92,k);
			float pool = 1.0-smoothstep(0.15,0.54,k+(frost-0.5)*0.21);
			vec3 soil = mix(ground,vec3(0.19,0.14,0.26)*(0.7+0.6*frost),lee_mix);
			soil = mix(soil,vec3(0.53,0.63,0.75),0.12+0.20*frost);
			soil = mix(soil,vec3(0.04,0.19,0.34)*(0.44+frost),pool);
			vec3 bowl = soil * all_light(at,slope,sunlit);
			bowl *= 1.0 - 0.46*floor_k - inside*(0.20+0.30*side);
			bowl += (bowl+vec3(0.08,0.10,0.15)) * (lip*(0.42+0.35*side) + inside*max(-side,0.0)*0.52);
			float heat = (1.0-smoothstep(0.15,3.0,state.x))*state.z;
			float glass = fractures(v,mark.xyz/160.0,k,frost,pixel);
			bowl += glow_scale * vec3(0.28,0.79,1.0) * (glass*(0.48+2.15*heat) + pool*(0.045+0.21*heat));
			lit = mix(lit,bowl,(1.0-smoothstep(1.0,1.24,k))*state.y*smoothstep(0.0,0.18,state.x));
		}
		lit += dust * state.z * glow_scale * flash;
	}
	return lit;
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
	vec3 up = normalize(at - vec3(0.0, -142.0, 0.0));
	// Stereographic coordinates preserve circles right down to the pole.
	float close_k = (1.0 - cap) * (1.0 - smoothstep(55.0, 165.0, dist));
	if (close_k > 0.0) {
		vec2 q = up.xz / max(1.0 - up.y, 0.001);
		vec3 east = vec3(1.0, q.x, 0.0) - up * q.x;
		vec3 north = vec3(0.0, q.y, 1.0) - up * q.y;
		float shadow;
		vec2 tilt = pits(q * 320.0, 8.0, 23.0, shadow) * 0.68;
		dark += shadow * 0.36 * close_k;
		float fine = 1.0 - smoothstep(14.0, 62.0, dist);
		tilt += pits(q * 320.0, 2.4, 10.0, shadow) * 0.46 * fine;
		dark += shadow * 0.28 * close_k * fine;
		n = normalize(n - close_k * (tilt.x * east + tilt.y * north));
	}
	float old_dust;
	float footprint = length(fwidth(up)) * 160.0;
	vec3 impact = bowls(up, footprint, n, old_dust);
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
		lit = mix(lit, lee * (1.0 - dark * 0.65), UV.x);
	}
	// Young rims and long, broken ejecta rays pick up the local light.
	lit += old_dust * UV.y * (lit * 0.86 + vec3(0.042,0.053,0.072));
	lit *= 1.0 - impact.x;
	lit += impact.y * (lit * 0.70 + vec3(0.085, 0.107, 0.145));
	lit += impact.z * UV.x * vec3(0.095,0.63,0.72) * glow_scale;
	ALBEDO = frozen(up,lit,ground,sunlit,footprint*0.55,UV.x);
}
