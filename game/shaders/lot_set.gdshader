shader_type spatial;
render_mode cull_back;
// Everything on the film set that can burn, and most of what cannot. Each point knows its cell; the
// cell knows when it caught fire and where; the rest is worked out here, from the film clock.
#include "res://shaders/lot_state.gdshaderinc"
uniform float neon = 1.0;
uniform float still_there = 1.0;
uniform float tiny = 0.0;  // 1 for the little model of the whole lot
varying vec3 rest;
varying vec3 wpos;
varying vec3 wn;
varying vec3 rest_n;
varying flat vec4 A;
varying flat vec4 B;
varying flat vec4 C;
varying flat vec4 D;
varying flat vec4 own;

float grain(vec2 uv) {
	float w = sn_noise(uv * vec2(0.6, 2.6)) * 2.2;
	return sn_noise(vec2(uv.x * 0.8, uv.y * 13.0 + w)) * 0.6 + sn_noise(vec2(uv.x * 2.6, uv.y * 41.0)) * 0.4;
}

void vertex() {
	own = CUSTOM0;
	int id = int(own.x + 0.5);
	int m = int(own.y + 0.5);
	A = cell(id, 0);
	B = cell(id, 1);
	C = cell(id, 2);
	D = cell(id, 3);
	rest = VERTEX;
	rest_n = NORMAL;
	vec3 p = VERTEX;
	if (id > 0 && own.w > 0.0) {
		// burned timber gives way and sinks into itself
		float age = min(now, A.y) - A.x - distance(rest, B.xyz) / B.w;
		float k = smoothstep(A.z * 0.55, A.z * 1.7, age + sin(rest.x * 1.7 + rest.z * 2.1) * 3.0) * own.w * (1.0 - mended(D, rest));
		float low = max(p.y - own.z, 0.0);
		p.y -= low * k * 0.62;
		p.xz += vec2(sin(rest.y * 0.7 + rest.x), cos(rest.y * 0.9 + rest.z)) * k * min(low, 6.0) * 0.10;
	}
	if (m > 0) {
		p = moved(m, p);
		NORMAL = turned(m, NORMAL);
	}
	VERTEX = p;
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	int kind = int(UV.x + 0.5);
	vec3 n = normalize(wn);
	if (!FRONT_FACING) { n = -n; }
	float dist = distance(wpos, CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(35.0, 90.0, dist);
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0)));
	vec3 emit = vec3(0.0);
	float rough = 0.9;
	float spec = 0.15;
	if (kind == 0) {
		// painted plywood: brush strokes and a seam every sheet
		col *= 0.80 + 0.28 * sn_noise(UV2 * vec2(1.3, 0.5)) + 0.10 * sn_noise(UV2 * vec2(30.0, 3.0)) * near;
		vec2 s = abs(fract(UV2 / vec2(1.22, 2.44)) - 0.5) * vec2(1.22, 2.44);
		col *= 1.0 - 0.35 * smoothstep(0.590, 0.605, s.x) * near;
	} else if (kind == 1 || kind == 4) {
		float g = grain(UV2.yx * vec2(1.0, 1.0));
		vec2 q = kind == 1 ? UV2 : UV2.yx;
		float board = floor(q.x / 0.24);
		float f = fract(q.x / 0.24);
		col *= (0.55 + 0.7 * mix(0.5, g, 0.4 + 0.6 * near)) * (kind == 1 ? 0.75 + 0.45 * sn_hash(vec2(board, 3.0)) : 1.0);
		if (kind == 1) { col *= 1.0 - 0.55 * near * (1.0 - smoothstep(0.0, 0.07, min(f, 1.0 - f))); }
		emit = col * UV.y * neon;  // the big letters stand in the light of their own lamps
	} else if (kind == 2) {
		// canvas: a weave, and folds where it hangs
		col *= 0.82 + 0.2 * sn_noise(vec2(UV2.x * 1.1, UV2.y * 0.25)) + near * 0.12 * (sn_hash(floor(UV2 * 60.0)) - 0.5);
	} else if (kind == 3 || kind == 11) {
		col *= 0.86 + 0.2 * sn_noise(UV2 * 1.7) + 0.05 * sin(UV2.x * 90.0) * near * (kind == 3 ? 1.0 : 0.0);
	} else if (kind == 5) {
		col *= 0.75 + 0.35 * sn_noise(UV2 * 3.0);
		rough = 0.45; spec = 0.5;
	} else if (kind == 6 || kind == 12) {
		// neon glass and bulbs shine until the fire has them
		float hum = 0.94 + 0.06 * sin(flick * 3.0 + UV.y * 20.0) * (1.0 - quiet);
		emit = col * (kind == 6 ? 5.5 : 7.0) * neon * hum;
		if (kind == 12 && UV.y > 0.0) {
			// bulbs that run round the marquee, one after another
			emit *= 0.35 + 0.65 * smoothstep(0.2, 0.9, 0.5 + 0.5 * sin(flick * mix(2.6, 0.7, quiet) - UV.y * 6.2832));
		}
		col *= 0.3;
	} else if (kind == 7) {
		// a painted window: warm colour on thin cloth with a lamp behind it
		vec2 q = UV2;
		float cur = 0.75 + 0.25 * sn_noise(q * vec2(9.0, 0.7));
		emit = col * UV.y * cur * 1.7 * neon;
		col *= 0.25;
		rough = 0.35; spec = 0.5;
	} else if (kind == 8) {
		col *= 0.7 + 0.5 * sn_noise(UV2 * vec2(3.0, 14.0));
	} else if (kind == 9) {
		// film: a dark strip with small bright pictures and holes at its edges
		vec2 q = vec2(UV2.x * 2.2, UV2.y);
		col = mix(vec3(0.012, 0.010, 0.016), vec3(0.32, 0.24, 0.16), step(0.14, fract(q.x)) * step(fract(q.x), 0.86) * step(abs(q.y), 0.30));
		rough = 0.25; spec = 0.6;
	} else if (kind == 10) {
		col *= 0.8 + 0.35 * sn_noise(UV2 * 1.1) + 0.1 * sn_noise(UV2 * 9.0) * near;
	} else if (kind == 13) {
		col *= 0.8 + 0.3 * sn_noise(rest.xz * 0.7) + 0.12 * sn_noise(rest.xz * 7.0) * near;
	} else if (kind == 14) {
		rough = 0.6; spec = 0.3;
	} else if (kind == 15) {
		// a tower: sheets of painted plywood with rows of windows, some with a lamp behind them
		vec2 sheet = abs(fract(UV2 / vec2(1.22, 2.44)) - 0.5) * vec2(1.22, 2.44);
		col *= (0.80 + 0.28 * sn_noise(UV2 * vec2(1.3, 0.5))) * (1.0 - 0.3 * smoothstep(0.585, 0.605, sheet.x) * near);
		vec2 g = UV2 / vec2(1.55, 2.35);
		vec2 id = floor(g);
		vec2 f = abs(fract(g) - vec2(0.5, 0.46));
		float w = fwidth(g.x) * 0.7;
		float win = smoothstep(0.27 + w, 0.27 - w, f.x) * smoothstep(0.31 + w, 0.31 - w, f.y) * step(1.0, id.y);
		float who = sn_hash(id + vec2(floor(UV.y * 71.0 + 0.5), floor(UV.y * 13.0 + 0.5)));
		float lamp = smoothstep(0.52, 0.60, who) * (0.35 + 0.65 * fract(who * 17.0));
		vec3 warm = mix(vec3(1.0, 0.50, 0.17), vec3(0.62, 0.72, 0.95), step(0.90, who));
		col = mix(col, vec3(0.020, 0.024, 0.034), win);
		emit = warm * win * lamp * 1.15 * neon * (0.7 + 0.3 * smoothstep(0.31, 0.0, f.y));
	} else if (kind == 16) {
		// the paper moon: craters in soft paint, lit from behind. It is only paint.
		float cr = sn_noise(UV2 * 0.42 + 3.0) * 0.6 + sn_noise(UV2 * 1.1) * 0.4;
		col *= 0.62 + 0.5 * smoothstep(0.30, 0.72, cr);
		emit = col * 1.25 * neon;
		col *= 0.4;
	}

	// ---------------- the fire
	float hot = 0.0;  // how brightly this spot glows
	vec3 fire_col = vec3(1.0);
	if (own.x > 0.5 && A.x < 900000.0) {
		vec2 q = abs(rest_n.y) > 0.7 ? rest.xz : (abs(rest_n.x) > abs(rest_n.z) ? rest.zy : rest.xy);
		float wob = sn_noise(q * 0.9 + own.x) * 0.55 + sn_noise(q * 3.1) * 0.3 + sn_noise(q * 11.0) * 0.15;
		float slow = clamp(A.z / 24.0, 0.05, 1.0);
		float age = min(now, A.y) - A.x - distance(rest, B.xyz) / B.w - wob * mix(0.5, 3.2, slow);
		float cold = max(now - A.y, 0.0);  // since the water came
		float alive = exp(-cold * 1.6);
		float what = A.w;
		fire_col = fire_tint(C.y);
		// what the Phoenix has mended looks as if nothing had been; along the edge of her light it shines
		float home = clamp(mended(D, rest) * 1.35 - wob * 0.35, 0.0, 1.0);
		vec3 as_new = col;
		vec3 shone = emit;
		bool thin = what < 2.5 || what == 6.0 || what == 8.0;  // paper, cloth, card, film and tufts burn away
		float hold = thin ? A.z * 0.22 : A.z;
		// it browns just before the flame gets there
		float brown = smoothstep(-hold * 0.7 - 0.25, 0.0, age);
		col *= mix(vec3(1.0), vec3(0.16, 0.085, 0.045), brown);
		emit *= 1.0 - smoothstep(-0.3, 0.1, age);
		if (thin) {
			float gone = smoothstep(hold * 0.55, hold * 1.5, age) * (1.0 - home);
			float hole = sn_noise(q * 1.5 + 7.0) * 0.72 + sn_noise(q * 6.0) * mix(0.04, 0.28, near);
			if (gone > hole * 0.92 + 0.04) { discard; }
			hot = smoothstep(-0.25, 0.05, age) * (0.75 * exp(-max(age, 0.0) * 5.0 / max(hold, 0.3)) + 0.10 * hole
				+ 1.3 * smoothstep(0.07 + 0.06 * near, 0.0, hole * 0.92 + 0.04 - gone) * smoothstep(0.0, 0.05, gone)) * alive;
			col = mix(col, vec3(0.012), smoothstep(0.0, hold * 0.6, age));
		} else {
			// timber turns to scales of charcoal; the cracks between them glow, here more and there less,
			// and long after there are embers that breathe
			vec2 g = q * vec2(2.6, 1.3) + sn_noise(q * 1.7) * 0.6;
			vec2 cellp = floor(g);
			vec2 f = fract(g);
			float d1 = 9.0;
			float d2 = 9.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = vec2(float(x), float(y));
					vec2 r = o + 0.15 + 0.7 * sn_hash2(cellp + o) - f;
					float d = dot(r, r);
					if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
				}
			}
			float crack = sqrt(d2) - sqrt(d1);
			float px = clamp(fwidth(g.x) + fwidth(g.y), 0.0, 1.0);
			float open_ = (1.0 - smoothstep(0.0, 0.10 + px, crack)) * (1.0 - 0.6 * px);
			float soft = rush * smoothstep(62.0, 26.0, dist);
			open_ = mix(open_, 0.16, soft * 0.95);
			float heat = sn_noise(q * 0.55 + vec2(0.0, -flick * mix(0.22, 0.08, quiet)) + own.x) * 0.65 + sn_noise(q * 1.6 - vec2(0.0, flick * 0.3) + own.x) * 0.35;
			float patch_ = smoothstep(0.38 - 0.22 * soft, 0.74 + 0.16 * soft, heat);
			float front = exp(-abs(age - 0.3) * 2.2) * smoothstep(-0.4, 0.1, age);
			float deep = smoothstep(0.0, A.z * 0.2, age) * (1.0 - smoothstep(A.z * 0.6, A.z * 1.5, age));
			float late = smoothstep(A.z * 0.7, A.z * 1.3, age);
			float breath = 0.5 + 0.5 * sin(flick * 0.5 + sn_noise(q * 0.5 + own.x) * 14.0 + own.x);
			float ember = (1.0 + 0.9 * hush) * late * (0.25 + 0.75 * breath * breath) * smoothstep(0.42, 0.70, sn_noise(q * 0.9 + own.x * 3.0));
			// from far away the coals are many small points that come and go, like a second sky
			float off = smoothstep(55.0, 130.0, dist);
			ember *= mix(1.0, 0.12, off);
			vec2 gp = q * 1.15;
			vec2 gid = floor(gp);
			vec2 gh = sn_hash2(gid + own.x);
			float gl = length(fract(gp) - 0.25 - 0.5 * gh) - 0.05;
			float gw = clamp(length(fwidth(q)) * 0.8, 0.10, 0.5);
			float tw = 0.5 + 0.5 * sin(flick * (0.35 + 0.5 * gh.x) + gh.y * 6.2832);
			float glint = late * off * (1.0 - smoothstep(0.0, gw, gl)) * step(0.62, sn_hash(gid + 5.0)) * (0.25 + 0.75 * tw * tw) * (0.12 / gw);
			hot = (glint * 2.6 + (1.0 - 0.8 * hush) * front * 0.85 + (1.0 - 0.82 * hush) * deep * patch_ * (0.10 + 0.62 * open_) * mix(1.0, 0.8, off) + deep * open_ * 0.10 * (1.0 - 0.3 * hush) + ember * (0.05 + 0.36 * open_)) * alive * (1.0 - 0.42 * soft);
			col = mix(col, vec3(0.012, 0.010, 0.010) * (0.5 + smoothstep(0.0, 0.5, crack)), smoothstep(-0.1, 1.0, age));
			rough = 0.95;
		}
		if (cold > 0.0) { rough = mix(rough, 0.25, exp(-cold * 0.12)); spec = 0.5; }
		vec3 deep_red = mix(vec3(1.0, 0.085, 0.010), fire_col * 0.6, C.y > 0.5 ? 0.7 : 0.0);
		emit += mix(deep_red, mix(vec3(1.0, 0.55, 0.16), fire_col, C.y > 0.5 ? 0.6 : 0.0), smoothstep(0.35, 1.1, hot)) * hot * 2.6 * (1.0 - home);
		col = mix(col, as_new, home);
		emit = mix(emit, shone, home);
		float rim = home * (1.0 - home) * 4.0;
		emit += mix(vec3(1.0, 0.34, 0.22), vec3(1.0, 0.66, 0.26), wob) * rim * rim * 0.55;
	}
	// nothing ever stands between you and the camera: it opens softly
	vec3 to_me = me - CAMERA_POSITION_WORLD;
	float len = length(to_me);
	vec3 dir = to_me / max(len, 0.001);
	float along = dot(wpos - CAMERA_POSITION_WORLD, dir);
	float beside = length(wpos - CAMERA_POSITION_WORLD - dir * along);
	float shut = smoothstep(2.4, 4.6, beside + max(along - len + 2.5, 0.0) * 1.8);
	shut = min(shut, smoothstep(2.0, 5.0, dist));
	if (tiny < 0.5 && shut < 0.99) {
		float bay = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (shut < bay) { discard; }
	}
	vec3 glow = tiny > 0.5 ? vec3(0.10, 0.045, 0.015) : fire_light(wpos, n);
	ALBEDO = col;
	EMISSION = emit + col * glow;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
