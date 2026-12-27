shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The living trail of the star: nine fine strands that wind round the way it came. They open up as
// they grow older, and wherever it turned they curl out wide. COLOR.r: which strand.
// path: where it was, newest first; w is how old. curl: how hard it was turning there.
uniform vec4 path[26];
uniform float curl[26];
uniform float count = 24.0;
uniform float life = 2.6;  // longer when it flies fast
uniform float clock = 0.0;
uniform float swirl = 1.0;  // how lively: little with "less motion"
uniform float glow_scale = 1.0;
varying float age;
varying float near;
varying float across;
varying flat float strand;
varying float bright;
varying float old;  // in seconds

vec4 bend(float u) {
	float f = clamp(u, 0.0, count - 1.0001);
	int i = int(f);
	float t = f - float(i);
	vec4 a = path[max(i - 1, 0)];
	vec4 b = path[i];
	vec4 c = path[i + 1];
	vec4 d = path[min(i + 2, int(count))];
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
float curl_at(float u) {
	float f = clamp(u, 0.0, count - 1.0001);
	int i = int(f);
	return mix(curl[i], curl[min(i + 1, 25)], f - float(i));
}
vec3 place(float u, float s) {
	vec4 p = bend(u);
	vec3 way = bend(min(u + 0.25, count - 0.01)).xyz - bend(max(u - 0.25, 0.0)).xyz;
	vec3 side = cross(way, vec3(0.0, 1.0, 0.0));
	side = dot(side, side) > 0.000001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 up = cross(side, way);
	up = dot(up, up) > 0.000001 ? normalize(up) : vec3(0.0, 1.0, 0.0);
	float a = clamp(p.w / life, 0.0, 1.0);
	float c = curl_at(u);
	float hard = min(abs(c) * 1.6, 1.0);
	// winding round the path, tighter where it turned
	float own = fract(s * 0.618034);
	float turn = s * TAU / 9.0 + p.w * mix(1.4, 4.6 + 2.0 * own, swirl) * (mod(s, 3.0) < 0.5 ? -1.0 : 1.0) - clock * 0.4 * swirl;
	float open_ = 1.0 - exp(-p.w * 2.0);
	float wide = (0.10 + (0.80 + 1.7 * hard) * open_ + 0.7 * a) * (0.45 + 0.70 * own + 0.22 * sin(s * 2.1 + p.w * 2.6)) * mix(0.35, 1.0, swirl);
	vec3 at = p.xyz + (side * cos(turn) + up * sin(turn)) * wide;
	return at + side * c * a * a * 1.8 * swirl;  // thrown outward by the turn
}
void vertex() {
	strand = floor(COLOR.r * 16.0 + 0.5);
	float u = UV.x * (count - 0.01);
	vec3 at = place(u, strand);
	vec3 way = place(min(u + 0.12, count - 0.01), strand) - place(max(u - 0.12, 0.0), strand);
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 side = cross(way, to);
	side = dot(side, side) > 0.000001 ? normalize(side) : vec3(0.0);
	age = clamp(bend(u).w / life, 0.0, 1.0);
	near = smoothstep(2.5, 10.0, length(to));  // it never sweeps across your eyes
	across = UV.y * 2.0 - 1.0;
	old = bend(u).w;
	float beat = 0.5 + 0.5 * sin(old * 6.5 + strand * 2.4 - clock * 1.1 * swirl);
	bright = 0.16 + 0.80 * beat * beat;
	at += side * across * max(0.15, length(to) * 0.0042);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float r = across * across;
	float k = (exp(-r * 26.0) + 0.16 * exp(-r * 4.0) * (1.0 - r)) * pow(1.0 - age, 1.25) * smoothstep(0.0, 0.06, age) * near * bright;
	vec3 gold = vec3(1.0, 0.72, 0.30);
	vec3 rose = vec3(1.0, 0.27, 0.48);
	vec3 violet = vec3(0.50, 0.30, 1.0);
	vec3 teal = vec3(0.16, 0.80, 0.86);
	float c = mod(strand, 4.0);
	vec3 far = c < 0.5 ? rose : (c < 1.5 ? violet : (c < 2.5 ? teal : gold));
	ALBEDO = mix(gold, far, smoothstep(0.02, 0.55, old)) * k * 1.05 * mix(0.45, 1.0, glow_scale);
}
