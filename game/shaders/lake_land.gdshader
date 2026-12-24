shader_type spatial;
render_mode cull_disabled;
// The lake shore: needle floor, rock, wood and one window that lights up as evening comes.

uniform float snow;
uniform float night;
uniform float dusk;
uniform vec3 haze_col : source_color = vec3(0.6, 0.55, 0.6);
uniform float haze = 0.0026;
varying vec3 wpos;
varying vec3 mpos;
varying float up;
// +1 for the shore, -1 for its reflection under the water
varying flat float side;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.91, 78.23))) * 43758.5453); }

void vertex() {
	mpos = VERTEX;
	up = NORMAL.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = sign(MODEL_MATRIX[1].y);
}

void fragment() {
	// whatever sits below the water line belongs to neither the shore nor its reflection
	if (wpos.y * side < 0.0) {
		discard;
	}
	int kind = int(UV.x + 0.5);
	vec3 alb = COLOR.rgb;
	if (kind == 0) {
		alb *= 0.85 + 0.3 * hash(floor(mpos.xz * 0.5));
	} else if (kind == 1) {
		alb *= 0.8 + 0.3 * hash(floor(mpos.xz * 2.0 + mpos.y));
	}
	float pockets = 0.1 * sin(mpos.x * 0.4 + mpos.z * 0.7) + 0.07 * sin(mpos.z * 1.7);
	float cover = smoothstep(0.05, 0.9, snow) * smoothstep(0.3, 0.85, up + pockets);
	if (kind == 3) {
		cover = 0.0;
	}
	if (kind == 4) {
		cover = smoothstep(0.05, 0.9, snow) * smoothstep(0.2, 0.6, up);
	}
	ALBEDO = mix(alb, vec3(0.75, 0.8, 0.92), cover) * mix(1.0, 0.42, night);
	ROUGHNESS = 1.0;
	SPECULAR = 0.12;
	if (kind == 3) {
		EMISSION = vec3(3.2, 1.4, 0.42) * smoothstep(0.1, 0.55, dusk);
	}
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, (1.0 - exp(-dist * haze * 0.55)) * (kind == 3 ? 0.4 : 1.0));
}
