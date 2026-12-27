shader_type spatial;
render_mode unshaded, fog_disabled;
// The glowing crystals: pale at the heart, coloured at the edges, brighter when they sing.
#include "res://shaders/moon_light.gdshaderinc"
#include "res://shaders/moon_wake.gdshaderinc"
uniform float sing[8];  // how loud each of the seven round the middle crater is just now
uniform float nest = 0.0;  // the birds asleep in them make them glow
varying flat vec4 who;
varying flat float ring;
varying flat float lit;
varying vec3 at;
varying vec3 own;
varying vec3 world_n;
varying vec3 wake;

void vertex() {
	who = INSTANCE_CUSTOM;
	own = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	int k = int(floor(who.a * 8.0 + 0.02));
	lit = clamp((who.a * 8.0 - float(k)) / 0.9, 0.0, 1.0);  // it sings: the colour of its note comes with it
	ring = (k > 0 && k < 8) ? sing[k] + nest * 0.5 : nest * 0.2;
	wake = wake_on(MODEL_MATRIX[3].xyz, clock);
	world_n = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	if (too_close(at, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 1.0, 3.2)) {
		discard;
	}
	vec3 n = normalize(world_n);
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float facing = abs(dot(n, view));
	vec3 tint = who.rgb * who.rgb;
	tint = mix(tint, wake, clamp(dot(wake, vec3(0.6)), 0.0, 0.8) * (1.0 - 0.85 * lit));
	float along = clamp(UV.x, 0.0, 1.0);
	float cloudy = noise3(own * 9.0 + who.g * 31.0);
	float breath = 0.92 + 0.08 * sin(clock * 0.5 + who.r * 50.0 + at.x);
	vec3 heart = mix(srgb(vec3(1.0, 0.965, 0.898)), tint, lit * 0.75);
	vec3 col = tint * (0.16 + 0.34 * along * along + 0.18 * cloudy);
	col += mix(tint, heart, 0.35) * pow(clamp(1.0 - facing, 0.0, 1.0), 2.4) * 0.75;
	col += heart * smoothstep(0.55, 1.0, along) * facing * 0.10;
	col *= breath * glow_scale * (0.72 + 1.5 * ring + 0.9 * lit);
	col += tint * lit * (0.45 + 0.5 * along) * glow_scale;
	col += tint * 0.35 * all_light(at, n, 1.0);
	vec3 h = normalize(sun_dir + view);
	col += sun_light * pow(max(dot(n, h), 0.0), 70.0) * 0.5;
	col += star_on(at, n) * tint * 0.4;
	ALBEDO = min(col, vec3(1.7));
}
