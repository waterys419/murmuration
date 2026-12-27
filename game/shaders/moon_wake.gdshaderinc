// 冰晶染色：最近八个经过的位置（xyz）与经过的时刻（w）。
uniform vec4 aura_trail[8];
uniform vec3 aura_a = vec3(0.020, 0.870, 0.580);
uniform vec3 aura_b = vec3(0.750, 0.095, 0.980);
uniform vec3 aura_c = vec3(1.000, 0.635, 0.130);

vec3 wake_on(vec3 p, float now) {
	float k = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = now - aura_trail[i].w;
		if (aura_trail[i].w > -500.0 && age >= 0.0 && age < 10.0) {
			k = max(k, smoothstep(32.0, 6.0, distance(p, aura_trail[i].xyz)) * (1.0 - smoothstep(4.0, 10.0, age)) * min(age * 2.0, 1.0));
		}
	}
	if (k <= 0.0) {
		return vec3(0.0);
	}
	float hue = fract(dot(p, vec3(0.021, 0.035, 0.017)) + now * 0.03) * 3.0;
	vec3 c = hue < 1.0 ? mix(aura_a, aura_b, smoothstep(0.0, 1.0, hue)) : (hue < 2.0 ? mix(aura_b, aura_c, smoothstep(0.0, 1.0, hue - 1.0)) : mix(aura_c, aura_a, smoothstep(0.0, 1.0, hue - 2.0)));
	return c * k * 0.85;
}
