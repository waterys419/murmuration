// The coloured lights: every bulb drifts slowly from one colour to the next, never together, never fast.
uniform float glow_clock = 0.0;
uniform float cheer = 0.0;  // the big tree's own glow, when a bird passes close
uniform float lamps = 1.0;

vec3 fairy_pick(float i) {
	i = mod(i, 5.0);
	if (i < 0.5) { return vec3(1.0, 0.09, 0.05); }
	if (i < 1.5) { return vec3(1.0, 0.42, 0.06); }
	if (i < 2.5) { return vec3(0.07, 0.72, 0.16); }
	if (i < 3.5) { return vec3(0.07, 0.28, 1.0); }
	return vec3(1.0, 0.14, 0.42);
}
// who: r which colour first, g its own time, b 1 on the big tree, a how bright
vec3 fairy_colour(vec4 who) {
	float t = glow_clock * 0.045 + who.g;
	float step_ = floor(t);
	vec3 c = mix(fairy_pick(who.r + step_), fairy_pick(who.r + step_ + 1.0), smoothstep(0.35, 1.0, fract(t)));
	if (who.r > 9.5) { c = vec3(1.0, 0.6, 0.24); }  // plain warm lights
	float slow = 0.88 + 0.12 * sin(glow_clock * 0.35 + who.g * 17.0);
	return c * slow * who.a * (1.0 + cheer * who.b * 0.9);
}
