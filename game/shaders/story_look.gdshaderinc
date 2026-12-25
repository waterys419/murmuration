// The look of everything made from the toy kit. story.gdshader and figure.gdshader share it.
// Everything built by hand in the village: painted wood, plaster, stone, glass, sweets and snow.
// UV.x says which material, UV.y is one extra number for it, UV2 is a pattern in metres.
#include "res://shaders/snow_fx.gdshaderinc"

uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 sky_col : source_color = vec3(0.7, 0.6, 0.75);
uniform vec3 low_col : source_color = vec3(0.9, 0.85, 0.9);
uniform vec3 haze_col : source_color = vec3(0.9, 0.75, 0.8);
uniform float haze = 0.001;
uniform float lamps = 1.0;  // how brightly windows and lanterns burn
uniform float glow_clock = 0.0;  // the slow clock of the coloured lights
uniform float cheer = 0.0;  // the lights brighten a little when a bird passes the big tree
varying vec3 wpos;
varying vec3 wn;
varying float glint;
varying float wrap_k;
varying float gloss;
varying flat int kind;

vec3 light_colour(float k) {
	float i = mod(k, 5.0);
	if (i < 1.0) { return vec3(1.0, 0.20, 0.13); }
	if (i < 2.0) { return vec3(1.0, 0.62, 0.16); }
	if (i < 3.0) { return vec3(0.22, 0.85, 0.32); }
	if (i < 4.0) { return vec3(0.22, 0.52, 1.0); }
	return vec3(1.0, 0.36, 0.62);
}

// height of a pattern at uv, for bump: x height, y a tint, z how much mortar
vec3 stones(vec2 uv) {
	vec2 g = uv * vec2(1.35, 1.75);
	vec2 id = floor(g);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 best = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			vec2 o = c + 0.5 + (sn_hash2(c) - 0.5) * 0.62;
			float d = length(g - o);
			if (d < d1) { d2 = d1; d1 = d; best = c; } else if (d < d2) { d2 = d; }
		}
	}
	float e = d2 - d1;
	return vec3(smoothstep(0.0, 0.32, e) * 0.11, sn_hash(best + 7.0), 1.0 - smoothstep(0.03, 0.11, e));
}
float grain(vec2 uv) {
	float w = sn_noise(uv * vec2(0.7, 3.0)) * 2.4;
	return sn_noise(vec2(uv.x * 0.8, uv.y * 13.0 + w)) * 0.65 + sn_noise(vec2(uv.x * 2.5, uv.y * 37.0)) * 0.35;
}
vec3 tiles(vec2 uv) {
	float row = floor(uv.y / 0.62);
	float v = fract(uv.y / 0.62);
	float x = uv.x / 0.7 + mod(row, 2.0) * 0.5;
	float u = fract(x) - 0.5;
	float cut = 0.55 * sqrt(max(0.0, 1.0 - u * u * 3.6));
	return vec3((1.0 - v) * 0.09 + 0.03 * cut, sn_hash(vec2(floor(x), row)), smoothstep(0.44, 0.5, abs(u)));
}

vec3 bump(vec3 n, vec3 p, float h, float hx, float hy) {
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * ((hx - h) * r1 + (hy - h) * r2);
	return normalize(abs(det) * n - g);
}

#ifdef FIGURE
uniform float clock = 0.0;
varying flat float who;
vec3 turn_x(vec3 p, float a) { float s = sin(a); float c = cos(a); return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c); }
vec3 turn_z(vec3 p, float a) { float s = sin(a); float c = cos(a); return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z); }
// INSTANCE_CUSTOM: r step phase, g how briskly, b wave, a colours + 10 * pose
// poses: 0 free, 1 carrying, 2 patting snow, 3 skating, 4 sitting, 5 lying down
void joints(inout vec3 v, inout vec3 nn, vec4 j, vec4 how) {
	int limb = int(j.w + 0.5);
	int pose = int(how.a / 10.0 + 0.001);
	float ph = how.r;
	float go = how.g;
	float wave = how.b;
	float rx = 0.0;
	float rz = 0.0;
	if (limb == 1 || limb == 2) {
		float side = limb == 1 ? -1.0 : 1.0;
		rx = side * sin(ph) * 0.75 * go;
		if (pose == 1) { rx = -1.2 + 0.04 * sin(ph * 2.0); rz = -side * 0.22; }
		if (pose == 2) { rx = -1.15 + 0.3 * sin(clock * 3.2 + side * 1.4 + ph); }
		if (pose == 3) { rx = side * sin(ph) * 0.5; rz = side * 0.75; }
		if (pose == 4) { rx = -0.95 + 0.05 * sin(clock * 2.0 + side); rz = -side * 0.12; }
		if (limb == 2) {
			rx = mix(rx, -0.2, wave);
			rz = mix(rz, 2.45 + 0.32 * sin(clock * 6.0 + ph), wave);
		}
	} else if (limb == 3 || limb == 4) {
		float side = limb == 3 ? 1.0 : -1.0;
		rx = side * sin(ph) * 0.62 * go;
		if (pose == 3) { rx = max(side * sin(ph), 0.0) * 0.85 - 0.06; rz = side * -0.1 * max(side * sin(ph), 0.0); }
		if (pose == 4) { rx = -1.3; }
	} else if (limb == 5) {
		rx = -0.34 * wave + 0.03 * sin(clock * 0.9 + how.a * 3.0);
		rz = 0.05 * sin(ph) * go + 0.05 * sin(clock * 0.6 + how.a);
	} else if (limb >= 11 && limb <= 14) {
		float off = limb == 11 ? 0.0 : (limb == 12 ? 0.6 : (limb == 13 ? 2.6 : 3.2));
		rx = sin(ph + off) * 0.75 * go;
		if (pose == 5) { rx = limb <= 12 ? -1.45 : 1.45; }
	} else if (limb == 15) {
		rx = 0.07 * sin(ph * 1.0 + 1.0) * go + 0.09 * sin(clock * 0.45 + how.a * 2.0) * (1.0 - go);
	}
	if (limb > 0) {
		v = turn_z(turn_x(v - j.xyz, rx), rz) + j.xyz;
		nn = turn_z(turn_x(nn, rx), rz);
	}
	v.y += abs(cos(ph)) * 0.07 * go;
}
vec3 coat(float k) {
	int i = int(mod(floor(k + 0.5), 10.0) + 0.1) % 6;
	if (i == 0) { return vec3(0.76, 0.14, 0.16); }
	if (i == 1) { return vec3(0.16, 0.47, 0.32); }
	if (i == 2) { return vec3(0.2, 0.42, 0.68); }
	if (i == 3) { return vec3(0.9, 0.6, 0.2); }
	if (i == 4) { return vec3(0.55, 0.3, 0.6); }
	return vec3(0.16, 0.55, 0.56);
}
#endif

void vertex() {
#ifdef FIGURE
	joints(VERTEX, NORMAL, CUSTOM0, INSTANCE_CUSTOM);
	who = INSTANCE_CUSTOM.a;
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = int(UV.x + 0.5);
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = normalize(wn);
	vec3 col = sn_lin(COLOR.rgb);
#ifdef FIGURE
	if (kind == 10 && UV.y > 0.5) { col = sn_lin(UV.y > 1.5 ? coat(who + 1.0) : coat(who)); }
#endif
	vec3 emit = vec3(0.0);
	float rough_wrap = 0.18;
	float shine = 0.0;
	float shade = COLOR.a;
	glint = 0.0;
	vec2 uv = UV2;
	vec2 ux = uv + dFdx(uv);
	vec2 uy = uv + dFdy(uv);
	float near = 1.0 - smoothstep(35.0, 90.0, dist);
	if (kind == 1) {
		// snow, softly lumpy
		rough_wrap = 0.38;
		if (near > 0.0) {
			vec3 q = wpos * 1.6;
			float e = 0.12;
			vec2 s = abs(n.y) > 0.5 ? q.xz : (abs(n.x) > abs(n.z) ? q.zy : q.xy);
			float a = sn_noise(s) + sn_noise(s * 3.1) * 0.25;
			vec2 g = vec2(sn_noise(s + vec2(e, 0.0)) + sn_noise((s + vec2(e, 0.0)) * 3.1) * 0.25 - a, sn_noise(s + vec2(0.0, e)) + sn_noise((s + vec2(0.0, e)) * 3.1) * 0.25 - a) / e;
			vec3 t = abs(n.y) > 0.5 ? vec3(g.x, 0.0, g.y) : (abs(n.x) > abs(n.z) ? vec3(0.0, g.y, g.x) : vec3(g.x, g.y, 0.0));
			n = normalize(n - t * 0.16 * near);
		}
		glint = sn_glints(wpos, n, view, sun_dir, dist);
	} else if (kind == 2) {
		float m = sn_noise(uv * 0.55 + wpos.xz * 0.1) * 0.65 + sn_noise(uv * 2.3) * 0.35;
		col *= 0.9 + 0.2 * m;
		// a little darker and damper toward the ground
		float h = sn_noise(uv * 5.0);
		n = mix(n, bump(n, wpos, h * 0.012, sn_noise(ux * 5.0) * 0.012, sn_noise(uy * 5.0) * 0.012), near);
	} else if (kind == 3) {
		float g = grain(uv);
		col *= mix(1.0, 0.72 + 0.56 * g, near);
		n = mix(n, bump(n, wpos, g * 0.018, grain(ux) * 0.018, grain(uy) * 0.018), near);
	} else if (kind == 4) {
		vec3 s = stones(uv);
		vec3 tone = mix(vec3(0.82, 0.86, 1.0), vec3(1.16, 1.02, 0.9), s.y) * (0.75 + 0.45 * fract(s.y * 7.3));
		col = mix(col * tone, vec3(0.62, 0.6, 0.62) * 0.75, s.z * 0.7);
		if (near > 0.0) {
			n = mix(n, bump(n, wpos, s.x, stones(ux).x, stones(uy).x), near);
			col *= 0.88 + 0.24 * sn_noise(uv * 9.0);
		}
	} else if (kind == 5) {
		vec3 s = tiles(uv);
		col *= (0.7 + 0.5 * s.y) * (1.0 - 0.5 * s.z);
		n = mix(n, bump(n, wpos, s.x, tiles(ux).x, tiles(uy).x), near);
	} else if (kind == 6) {
		// a window: a warm room behind old glass, with curtains drawn aside. uv runs -1 to 1
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec2 look = vec2(dot(view, side), view.y) / max(dot(view, n), 0.25);
		vec2 r = uv - look * 0.32;  // the room lies a little behind the glass
		float seed = fract(UV.y);
		float lampx = (seed - 0.5) * 0.9;
		float halo = exp(-dot((r - vec2(lampx, -0.05)) * vec2(1.0, 1.1), (r - vec2(lampx, -0.05)) * vec2(1.0, 1.1)) * 1.4);
		vec3 room = mix(vec3(0.62, 0.23, 0.07), vec3(1.0, 0.66, 0.28), halo);
		// something homely in the room: a shelf, a table, a little fir
		float shelf = (1.0 - smoothstep(0.03, 0.05, abs(r.y - 0.45))) * step(0.15, r.x * sign(0.5 - seed) + 0.3);
		float table = 1.0 - smoothstep(-0.62, -0.55, r.y);
		float cone = 1.0 - smoothstep(0.0, 0.05, abs(r.x + lampx * 1.1) - max(0.0, 0.2 - r.y) * 0.34);
		cone *= step(-0.62, r.y) * step(r.y, 0.2);
		room *= 1.0 - 0.55 * max(max(shelf, table), cone * 0.85);
		float fold = 0.5 + 0.5 * sin(uv.x * 26.0 + sin(uv.y * 2.0) * 1.2);
		float cur = smoothstep(0.42 + 0.22 * uv.y * uv.y, 0.5 + 0.22 * uv.y * uv.y, abs(uv.x));
		cur = max(cur, smoothstep(0.7, 0.76, uv.y));
		vec3 cloth = col * (0.45 + 0.55 * fold) * vec3(1.0, 0.75, 0.5) * 1.1;
		room = mix(room, cloth, cur);
		emit = room * lamps * 1.25;
		col = vec3(0.05, 0.05, 0.07);
		// frost creeping in from the corners
		float frost = smoothstep(0.95, 1.5, abs(uv.x) + abs(uv.y) + (sn_noise(uv * 7.0) - 0.5) * 0.5 + (sn_noise(uv * 23.0) - 0.5) * 0.25);
		col = mix(col, vec3(0.75, 0.82, 0.92), frost * 0.75);
		emit = mix(emit, emit * 0.45, frost);
		shine = 0.5;
	} else if (kind == 7) {
		shine = 1.0;
	} else if (kind == 8) {
		// a sweet: red and white, wound round and round
		float w = fract(uv.x * 1.05 + uv.y);
		float f = fwidth(uv.x * 1.05) + 0.004;
		float red = smoothstep(0.5 - f, 0.5 + f, abs(w - 0.5) * 2.0);
		float thin = smoothstep(0.075, 0.075 - f, abs(abs(w - 0.5) * 2.0 - 0.27));
		col = mix(vec3(0.9, 0.87, 0.84), vec3(0.72, 0.035, 0.05), max(red, thin * 0.85));
		shine = 0.6;
		rough_wrap = 0.3;
	} else if (kind == 9) {
		emit = col * lamps * (1.0 + UV.y);
		col = vec3(0.1);
		shine = 0.4;
	} else if (kind == 10) {
		float fuzz = sn_noise(uv * 21.0) * 0.5 + sn_noise(uv * 47.0) * 0.5;
		col *= mix(1.0, 0.86 + 0.28 * fuzz, near);
		rough_wrap = 0.34;
		emit = col * sky_col * pow(1.0 - max(dot(n, view), 0.0), 3.0) * 0.35;
	} else if (kind == 11) {
		shine = 1.4;
		col = mix(col, vec3(0.7, 0.83, 0.95), 0.6);
		emit = sky_col * 0.18;
		rough_wrap = 0.5;
	}
	if (shine > 0.0) {
		// a soft picture of the sky on anything polished
		vec3 r = reflect(-view, n);
		float f = 0.05 + 0.6 * pow(1.0 - max(dot(n, view), 0.0), 4.0);
		vec3 env = mix(low_col * 0.8, sky_col, smoothstep(-0.15, 0.35, r.y));
		emit += env * f * shine * 0.8;
	}
	ALBEDO = col;
	EMISSION = emit;
	AO = shade;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	wrap_k = rough_wrap;
	gloss = shine;
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.75));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lit = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lit * (sn_wrap(ndl, wrap_k) + glint * 8.0 * step(0.0, ndl));
	if (gloss > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += lit * pow(max(dot(NORMAL, h), 0.0), 90.0) * 5.0 * gloss * smoothstep(0.0, 0.1, ndl);
	}
}
