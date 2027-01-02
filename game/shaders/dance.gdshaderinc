// The dance: the whole flock breathes with the bass, a ring runs outward on each beat, and the high
// notes glitter on single birds. All of it is drawn on top of the real flight, in every place.
uniform vec3 dance_c = vec3(0.0);
uniform float dance_on = 0.0;
uniform float dance_size = 1.0;           // smaller flocks dance in smaller metres
uniform float dance_bass = 0.0;
uniform float dance_mid = 0.0;
uniform float dance_high = 0.0;
uniform float dance_phase = 0.0;
uniform float dance_gold = 0.0;           // the birds of light are with them
uniform vec4 dance_rings = vec4(-100.0);  // how far each of the last four rings has run
uniform vec4 dance_hits = vec4(0.0);      // and how strong it is
uniform vec3 dance_col = vec3(1.0, 0.6, 0.3);

// Where a bird at o moves to (in the world), how far it leans and how it shines.
void dance(vec3 o, vec3 up, float id, float now, out vec3 move, out vec3 shine, out float lean) {
	move = vec3(0.0);
	shine = vec3(0.0);
	lean = 0.0;
	if (dance_on > 0.001) {
		vec3 rel = o - dance_c;
		float away = length(rel) + 0.01;
		vec3 dir = rel / away;
		move = rel * dance_bass * 0.34;
		move += up * sin((rel.x * 0.075 + rel.z * 0.05) / dance_size + dance_phase) * dance_mid * 7.0 * dance_size;
		float ring = 0.0;
		for (int i = 0; i < 4; i++) {
			float d = (away / dance_size - dance_rings[i]) / 6.0;
			ring += exp(-d * d) * dance_hits[i];
		}
		ring = min(ring, 1.3);
		move += dir * ring * 7.0 * dance_size;
		move *= dance_on;
		lean = ring * 0.9 * dance_on;
		float own = fract(id * 0.61803399);
		float tw = pow(max(sin(now * (3.0 + own * 4.0) + own * 71.0), 0.0), 10.0);
		shine = dance_col * (ring * 1.15 + dance_bass * 0.28 + 0.06) + vec3(1.0, 0.95, 0.85) * tw * dance_high * 0.9;
		shine += vec3(1.25, 0.74, 0.27) * dance_gold * 0.7;
		shine *= dance_on;
	}
}
