shader_type particles;
// Fireflies: each one drifts near its own home in the grass. When birds pass over, it is pulled
// along their wake and swirls a little, then drifts home and settles again.
#include "res://shaders/wake.gdshaderinc"

uniform vec3 center = vec3(0.0);
uniform float radius = 160.0;
uniform float clock = 0.0;
uniform float calm = 1.0;  // turned down by "less motion"

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

vec3 home_of(uint index) {
	float i = float(index);
	float a = hash(i * 1.37 + 0.1) * 6.2832;
	float r = sqrt(hash(i * 7.13 + 0.3)) * radius;
	return center + vec3(cos(a) * r, 0.5 + hash(i * 3.7) * 3.2, sin(a) * r);
}

void start() {
	vec3 home = home_of(INDEX);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = home;
	VELOCITY = vec3(0.0);
	CUSTOM = vec4(hash(float(INDEX) * 5.31) * 100.0, 0.0, 0.0, 0.0);
	COLOR = vec4(1.0, 1.0, 1.0, 0.0);
}

void process() {
	vec3 home = home_of(INDEX);
	float ph = CUSTOM.x;
	vec3 p = TRANSFORM[3].xyz;
	vec2 v;
	float w = wake_at(p.xz, v);
	float t = clock;
	vec3 wander = vec3(sin(t * 0.31 + ph) + sin(t * 0.13 + ph * 3.0), sin(t * 0.4 + ph * 5.0) * 0.5, cos(t * 0.27 + ph * 1.7) + cos(t * 0.11 + ph)) * 0.22;
	vec3 to_home = (home - p) * 0.07;
	vec3 along = vec3(v.x, 0.0, v.y);
	vec3 swirl = vec3(-v.y, 0.0, v.x) * sin(t * 1.3 + ph * 6.0);
	vec3 want = wander + to_home + (along * 0.11 + swirl * 0.08 + vec3(0.0, 0.7, 0.0) * w) * calm;
	VELOCITY = mix(VELOCITY, want, min(DELTA * 1.2, 1.0));
	// a slow glow, rising and falling over several seconds; brighter for a while when stirred
	float pulse = smoothstep(0.15, 1.0, 0.5 + 0.5 * sin(t * (0.55 + hash(ph) * 0.4) + ph));
	CUSTOM.y = mix(CUSTOM.y, w, min(DELTA * 0.8, 1.0));
	COLOR = vec4(1.0, 1.0, 1.0, clamp(pulse * 0.8 + CUSTOM.y * 0.6 + 0.08, 0.0, 1.0));
}
