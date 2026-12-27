shader_type spatial;
render_mode cull_back;
// Everything built in the western town. UV.x says which material, UV.y one extra number, UV2 is a
// pattern in metres. Boards line up with the world, so neighbouring pieces match.
#include "res://shaders/snow_fx.gdshaderinc"
#include "res://shaders/west_space.gdshaderinc"
uniform vec3 dust_col : source_color = vec3(0.68, 0.52, 0.36);
uniform float lamps = 0.6;
uniform float day = 1.0;
varying vec3 wpos;
varying vec3 wn;
varying flat int kind;

vec3 bump(vec3 n, vec3 p, float h, float hx, float hy) {
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * ((hx - h) * r1 + (hy - h) * r2);
	return normalize(abs(det) * n - g + n * 1e-9);
}
// u runs along the grain
float grain(vec2 uv) {
	float w = sn_noise(uv * vec2(0.7, 3.0)) * 2.4;
	return sn_noise(vec2(uv.x * 0.9, uv.y * 17.0 + w)) * 0.6 + sn_noise(vec2(uv.x * 3.0, uv.y * 52.0)) * 0.4;
}
// boards across uv.y, each width w: height, own number, edge
vec3 boards(vec2 uv, float w, float lap) {
	float row = floor(uv.y / w);
	float f = fract(uv.y / w);
	float gap = min(f, 1.0 - f) * w;
	float h = lap > 0.5 ? (1.0 - f) * 0.022 : smoothstep(0.0, 0.012, gap) * 0.012;
	float len = 3.1 + sn_hash(vec2(row, 3.0)) * 1.5;
	float x = uv.x / len + sn_hash(vec2(row, 9.0));
	float butt = min(fract(x), 1.0 - fract(x)) * len;
	float edge = lap > 0.5 ? 1.0 - smoothstep(0.0, 0.028, f * w) : 1.0 - smoothstep(0.004, 0.014, gap);
	edge = max(edge, 1.0 - smoothstep(0.003, 0.012, butt));
	return vec3(h, sn_hash(vec2(row, floor(x))), edge);
}

void vertex() {
	wpos = in_town((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = int(UV.x + 0.5);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 view = normalize(in_town(CAMERA_POSITION_WORLD) - wpos);
	float dist = length(wpos - in_town(CAMERA_POSITION_WORLD));
	float near = 1.0 - smoothstep(40.0, 110.0, dist);
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0)));
	vec3 raw = vec3(0.25, 0.195, 0.15);  // bare weathered wood
	vec3 emit = vec3(0.0);
	float rough = 0.92;
	float spec = 0.12;
	float dusty = 1.0;
	vec2 wall = abs(n.x) > abs(n.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	if (kind == 1 || kind == 2) {
		// 1 painted siding laid flat, 2 upright or floor planks. UV.y: how worn the paint is
		vec2 uv = wall;
		float w = 0.17;
		if (kind == 2) {
			uv = abs(n.y) > 0.7 ? (UV.y > 1.5 ? wpos.zx : wpos.xz) : wall.yx;
			w = abs(n.y) > 0.7 ? 0.24 : 0.27;
		}
		float lap = kind == 1 ? 1.0 : 0.0;
		vec3 b = boards(uv, w, lap);
		vec3 bx = boards(uv + dFdx(uv), w, lap);
		vec3 by = boards(uv + dFdy(uv), w, lap);
		float g = grain(uv + b.y * 17.0);
		float wear = fract(UV.y);
		float patch_ = sn_noise(uv * vec2(0.35, 1.1) + 11.0) * 0.55 + sn_noise(uv * vec2(1.3, 6.0)) * 0.25 + g * 0.3;
		float bare = smoothstep(1.02 - wear, 1.12 - wear, patch_ + (b.y - 0.5) * 0.25);
		vec3 wood = raw * (0.65 + 0.75 * g) * (0.75 + 0.5 * b.y);
		vec3 paint = col * (0.82 + 0.22 * b.y) * (0.9 + 0.18 * g);
		col = kind == 1 ? mix(paint, wood * 1.25, bare) : col * (0.5 + 0.7 * g) * (0.68 + 0.6 * b.y);
		col *= 1.0 - 0.62 * b.z * mix(0.5, 1.0, near);
		// rain streaks under ledges
		col *= 0.86 + 0.2 * sn_noise(vec2(wall.x * 5.0, wall.y * 0.3));
		n = mix(n, bump(n, wpos, b.x + g * 0.004, bx.x + g * 0.004, by.x + g * 0.004), near);
	} else if (kind == 3) {
		float g = grain(UV2);
		col *= 0.55 + 0.75 * g;
		n = mix(n, bump(n, wpos, g * 0.008, grain(UV2 + dFdx(UV2)) * 0.008, grain(UV2 + dFdy(UV2)) * 0.008), near * 0.8);
	} else if (kind == 4) {
		// split shingles down the slope
		float s = max(sqrt(1.0 - n.y * n.y), 0.15);
		vec2 uv = vec2(wall.x, wpos.y / s);
		float row = floor(uv.y / 0.3);
		float f = fract(uv.y / 0.3);
		float x = uv.x / 0.21 + sn_hash(vec2(row, 1.0)) * 7.0;
		float id = sn_hash(vec2(floor(x), row));
		float e = min(fract(x), 1.0 - fract(x));
		col *= (0.6 + 0.65 * id) * (1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.14, f))) * mix(0.8, 1.0, smoothstep(0.02, 0.1, e));
		dusty = 0.6;
	} else if (kind == 5) {
		// old glass: the sky in it, a dim room behind, UV2 runs -1 to 1
		vec3 r = reflect(-view, n);
		float f = 0.08 + 0.75 * pow(1.0 - max(dot(n, view), 0.0), 3.0);
		vec3 sky = mix(vec3(0.75, 0.5, 0.28), vec3(0.34, 0.42, 0.52), smoothstep(0.0, 0.5, r.y));
		vec3 room = mix(vec3(0.035, 0.022, 0.015), vec3(1.0, 0.52, 0.17) * 0.9, UV.y * lamps * exp(-dot(UV2 - vec2(0.1, 0.1), UV2 - vec2(0.1, 0.1)) * 0.9));
		float cur = smoothstep(0.45, 0.6, abs(UV2.x) + 0.2 * UV2.y);
		room = mix(room, vec3(0.2, 0.14, 0.095) * (0.2 + UV.y * 0.4) * (0.7 + 0.3 * sin(UV2.x * 40.0)), cur * 0.8);
		emit = mix(room, sky * 0.7 * day, f) * 0.6;
		col = vec3(0.03);
		rough = 0.25;
		spec = 0.5;
		dusty = 0.35;
	} else if (kind == 6) {
		col *= 0.75 + 0.4 * sn_noise(UV2 * 4.0);
		col = mix(col, vec3(0.2, 0.085, 0.04), smoothstep(0.45, 0.8, sn_noise(UV2 * 2.3 + 4.0)) * UV.y);
		rough = 0.55;
		spec = 0.4;
	} else if (kind == 7) {
		col *= 0.55 + 0.8 * sn_noise(UV2 * vec2(9.0, 40.0));
	} else if (kind == 8) {
		emit = col * (1.0 + UV.y * 3.0) * lamps;
		dusty = 0.0;
	} else if (kind == 9) {
		col *= 0.8 + 0.35 * sn_noise(UV2 * 26.0);
	}
	// dust has blown up the walls and lies on every ledge
	float low = 1.0 - smoothstep(0.0, 2.6, wpos.y + sn_noise(wall * 1.7) * 1.1 - 0.4);
	float top = smoothstep(0.55, 0.95, n.y);
	float dirt = clamp(low * 0.5 + top * 0.45 + 0.1, 0.0, 0.85) * dusty;
	col = mix(col, sn_lin(dust_col.rgb) * 2.0 * 0.62, dirt * (0.55 + 0.45 * sn_noise(wall * 3.1 + 5.0)));
	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
