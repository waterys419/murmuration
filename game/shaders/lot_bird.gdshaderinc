// How a bird of fire holds itself: see lot_bird.gd. Everything is worked out on the right side and then
// mirrored. Angles in radians.
uniform float beat = 0.0;  // where in the wing beat it is
uniform float amp = 0.0;  // how hard it beats: 0 is gliding
uniform float fold = 0.0;  // the wings closed, as in a dive
uniform float spread = 0.5;  // of the tail
uniform float tail_pitch = 0.0;
uniform float claw = 0.0;  // legs down
uniform vec2 gaze = vec2(0.0);  // where the head looks: round, and up
uniform float bank = 0.0;  // how far it leans; the head stays level
uniform float form = 1.0;  // how much of it is there already
uniform float glow = 1.0;
uniform float clock = 0.0;
uniform float quiet = 0.0;
uniform float phoenix = 0.0;
uniform vec3 shoulder = vec3(0.065, 0.035, -0.115);
uniform vec3 wrist = vec3(0.47, 0.05, -0.205);
uniform vec3 neck = vec3(0.0, 0.025, -0.20);
uniform vec3 rump = vec3(0.0, 0.0, 0.185);

vec3 round_y(vec3 p, float a) { float c = cos(a); float s = sin(a); return vec3(p.x * c - p.z * s, p.y, p.x * s + p.z * c); }  // from the wing tip to the tail
vec3 round_z(vec3 p, float a) { float c = cos(a); float s = sin(a); return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z); }  // the wing tip up
vec3 round_x(vec3 p, float a) { float c = cos(a); float s = sin(a); return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c); }

// root: where the feather sits and which way it points. how: joint, side, softness, how far out. v: along it
vec3 posed(vec3 p, vec4 root, vec4 how, float v) {
	int joint = int(how.x + 0.5);
	float up = sin(beat);  // the wing is up at 1 and down at -1
	float rising = max(cos(beat), 0.0);
	vec3 bob = vec3(0.0, -0.045 * amp * up, 0.0);
	if (joint == 1 || joint == 2) {
		p.x *= how.y;
		vec3 d = p - root.xyz;
		// closed, every feather lies back along the body; on the way up the hand closes a little
		float shut = clamp(fold + (joint == 2 ? 0.30 * amp * rising : 0.0), 0.0, 1.0);
		d = round_y(d, (1.49 - root.w) * shut);
		// the ends bend behind the stroke, and a little up while it glides
		float bend = v * v * how.z;
		d.y += bend * (0.045 * (1.0 - fold) - 0.17 * amp * cos(beat - 0.5));
		p = root.xyz + d;
		float a2 = amp * 0.52 * sin(beat - 1.05) - 0.06 * (1.0 - fold);
		if (joint == 2) {
			vec3 h = p - wrist;
			h = round_y(h, fold * 0.62 + 0.42 * amp * rising);
			p = wrist + round_z(h, a2);
		}
		vec3 r = p - shoulder;
		r.x *= 1.0 - 0.60 * fold;
		r = round_y(r, fold * 0.20);
		float a1 = 0.13 * (1.0 - fold) - 0.28 * fold + amp * 0.66 * up + 0.05 * amp;
		p = shoulder + round_z(r, a1);
		p.x *= how.y;
		return p + bob;
	}
	if (joint == 3) {
		vec3 d = p - root.xyz;
		d.y += v * v * how.z * (-0.05 * amp * cos(beat - 1.3));
		p = root.xyz + d - rump;
		p = round_y(p, -root.w * spread * (1.0 - 0.75 * fold));
		return rump + round_x(p, tail_pitch) + bob;
	}
	if (joint == 4) {
		vec3 d = p - neck;
		d = round_z(d, -bank * 0.85 * how.w);
		d = round_x(d, gaze.y * how.w);
		d = round_y(d, -gaze.x * how.w);
		return neck + d + bob;
	}
	if (joint == 5) {
		return root.xyz + round_x(p - root.xyz, 2.1 * claw) + bob;
	}
	return p + bob;
}
