shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The starling you fly, as starlight: midnight blue inside, with bright feather edges.
uniform float glow_scale = 1.0;
uniform vec3 star_col = vec3(1.0);
varying vec3 world_n;
varying vec3 at;

void vertex() {
	world_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	at = VERTEX;
}
void fragment() {
	vec3 n = world_n / max(length(world_n), 0.0001);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(abs(dot(n, view)), 0.0, 1.0);
	vec4 paint = clamp(COLOR, vec4(0.0), vec4(1.0));
	// the pale fringes, flecks and eyes of the real bird are where the light sits
	float pale = smoothstep(0.10, 0.62, dot(paint.rgb, vec3(0.35, 0.45, 0.2)));
	vec3 night = vec3(0.020, 0.055, 0.21);
	vec3 cool = vec3(0.343, 0.838, 1.0);
	vec3 warm = vec3(1.0, 0.791, 0.366);
	vec3 edge = mix(cool, warm, smoothstep(0.15, 0.75, fract(at.x * 0.7 + at.z * 0.9 + 0.5)));
	vec3 col = night * (0.8 + 1.8 * paint.a) + edge * pale * 0.85;
	col += edge * pow(1.0 - facing, 2.2) * 1.1;
	col += cool * paint.a * 0.10;
	ALBEDO = min(col, vec3(1.15)) * mix(0.55, 1.0, glow_scale);
}
