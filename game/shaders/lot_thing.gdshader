shader_type spatial;
render_mode cull_disabled;
// A branch, a palm leaf or a loose letter: what the hawk can carry. It shines when he could take it.
#include "res://shaders/lot_state.gdshaderinc"
instance uniform float shine = 0.0;
instance uniform float burnt = 0.0;
varying vec3 wpos;
varying vec3 wn;
varying vec3 rest;
void vertex() {
	rest = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) { n = -n; }
	vec3 col = sn_lin(max(COLOR.rgb, vec3(0.0))) * (0.75 + 0.4 * sn_noise(UV2 * vec2(3.0, 9.0)));
	vec3 emit = col * UV.y * 0.5 * (1.0 - smoothstep(0.0, 0.3, burnt));
	float g = sn_noise(rest.xy * 3.0 + rest.z * 2.0);
	float hot = smoothstep(0.0, 0.2, burnt) * smoothstep(0.35, 0.75, sn_noise(rest.xz * 5.0 + rest.y * 4.0 + vec2(0.0, flick * 0.5)));
	col = mix(col, vec3(0.010), smoothstep(0.0, 0.45, burnt * (0.6 + 0.8 * g)));
	emit += mix(vec3(1.0, 0.10, 0.012), vec3(1.0, 0.42, 0.08), hot) * hot * 1.6;
	// a slow golden light that runs along it
	float run = 0.55 + 0.45 * sin(flick * mix(2.6, 1.2, quiet) - rest.x * 2.4);
	float rim = pow(1.0 - abs(dot(normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), n)), 1.5);
	emit += vec3(1.0, 0.50, 0.12) * shine * (0.45 * run + 0.9 * rim);
	if (burnt > 0.7 && g < (burnt - 0.7) * 3.4) { discard; }
	ALBEDO = col;
	EMISSION = emit + col * fire_light(wpos, n);
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
