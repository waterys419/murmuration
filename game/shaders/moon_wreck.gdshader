shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The three old ships: grey wood, brown copper, frost, and a lamp that can wake up again.
#include "res://shaders/moon_light.gdshaderinc"
uniform float lamp[4];
uniform vec3 lamp_at = vec3(0.0, -1000.0, 0.0);
varying vec3 at;
varying vec3 world_n;
varying vec3 paint;
varying flat float kind;
varying flat float extra;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = mat3(MODEL_MATRIX) * NORMAL;
	paint = COLOR.rgb;
	kind = UV.x;
	extra = UV.y;
}
void fragment() {
	if (too_close(at, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 0.8, 2.6)) {
		discard;
	}
	vec3 n = normalize(world_n) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	vec3 col = srgb(paint);
	float inside = FRONT_FACING ? 1.0 : 0.45;
	vec3 lit;
	if (kind < 0.5) {
		// old wood: grain along the plank, darker toward its ends
		float g = noise2(vec2(UV2.x * 0.7 + extra * 40.0, UV2.y * 34.0)) * 0.6 + noise2(vec2(UV2.x * 3.0, UV2.y * 90.0 + extra * 9.0)) * 0.4;
		col *= 0.55 + 0.9 * g;
		n = normalize(n + (vec3(noise3(at * 6.0), noise3(at * 6.0 + 9.0), noise3(at * 6.0 + 21.0)) - 0.5) * 0.3);
		lit = col * all_light(at, n, inside);
	} else if (kind < 1.5) {
		// copper gone brown, with green in its corners
		float old = smoothstep(0.42, 0.7, noise3(at * 2.3));
		col = mix(col, srgb(vec3(0.33, 0.55, 0.50)), old * 0.55) * (0.7 + 0.6 * noise3(at * 9.0));
		lit = col * all_light(at, n, inside);
		vec3 h = normalize(sun_dir + view);
		lit += col * sun_light * pow(max(dot(n, h), 0.0), 24.0) * 1.4 * (1.0 - old) * inside;
	} else if (kind < 2.5) {
		lit = col * (all_light(at, n, 1.0) * 1.2) + col * pow(max(1.0 - abs(dot(n, view)), 0.0), 3.0) * 0.12;
	} else {
		float on = lamp[int(extra * 4.0 + 0.5)];
		lit = col * (0.05 + 1.9 * on);
	}
	// the lamp's own light on the wood around it
	vec3 to = lamp_at - at;
	float d2 = dot(to, to);
	lit += srgb(paint) * vec3(1.0, 0.48, 0.15) * lamp[1] * 9.0 / (4.0 + d2) * (dot(n, normalize(to)) * 0.4 + 0.6);
	ALBEDO = min(lit, vec3(2.0));
}
