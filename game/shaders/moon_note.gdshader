shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A small glowing musical note that floats up from whatever is singing, sways a little and is gone.
// The instance carries: x (how big, when it began, how long it lasts), y (how it drifts),
// z (which note is drawn, a number of its own, 0). CUSTOM: its colour and how strong it is.
uniform float clock = 0.0;
uniform float sway = 1.0;
uniform float glow_scale = 1.0;
varying flat vec4 tint;
varying flat float kind;
varying flat float ease;

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	float t = (clock - a.y) / max(a.z, 0.01);
	kind = c.x;
	vec3 at = MODEL_MATRIX[3].xyz + b * a.z * (t - 0.35 * t * t);
	at += INV_VIEW_MATRIX[0].xyz * sin(t * 7.0 + c.y * 6.28) * 0.45 * sway * t;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	ease = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.55, 1.0, t)) * smoothstep(2.5, 7.0, dist);
	float size = t > 0.0 && t < 1.0 ? a.x * clamp(dist / 20.0, 1.0, 3.2) * (0.6 + 0.4 * smoothstep(0.0, 0.2, t)) : 0.0;
	tint = INSTANCE_CUSTOM;
	float tilt = sin(t * 5.0 + c.y * 9.0) * 0.14 * sway;
	vec3 x = INV_VIEW_MATRIX[0].xyz * cos(tilt) + INV_VIEW_MATRIX[1].xyz * sin(tilt);
	vec3 y = INV_VIEW_MATRIX[1].xyz * cos(tilt) - INV_VIEW_MATRIX[0].xyz * sin(tilt);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * size, 0.0), vec4(y * size, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * size, 0.0), vec4(at, 1.0));
}
float head(vec2 p, vec2 at) {  // a tilted oval
	p -= at;
	p = mat2(vec2(0.92, -0.39), vec2(0.39, 0.92)) * p;
	return (length(p / vec2(0.215, 0.150)) - 1.0) * 0.150;
}
float bar(vec2 p, vec2 a, vec2 b, float w) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - w;
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float d;
	if (kind < 0.5) {  // one with a flag
		d = min(head(p, vec2(-0.14, -0.44)), bar(p, vec2(0.05, -0.40), vec2(0.05, 0.52), 0.035));
		vec2 f = p - vec2(0.05, 0.52);
		float bend = -0.62 * smoothstep(0.0, 0.34, f.x) - f.x * 0.55;
		d = min(d, max(abs(f.y - bend + 0.06) * 0.62 - 0.085 * (1.0 - f.x / 0.36), max(-f.x, f.x - 0.34)));
	} else if (kind < 1.5) {  // two, joined by a beam
		d = min(head(p, vec2(-0.44, -0.46)), head(p, vec2(0.24, -0.36)));
		d = min(d, min(bar(p, vec2(-0.25, -0.42), vec2(-0.25, 0.42), 0.032), bar(p, vec2(0.43, -0.32), vec2(0.43, 0.52), 0.032)));
		d = min(d, bar(p, vec2(-0.25, 0.40), vec2(0.43, 0.50), 0.075));
	} else {  // a plain one
		d = min(head(p, vec2(-0.12, -0.42)), bar(p, vec2(0.07, -0.38), vec2(0.07, 0.50), 0.035));
	}
	float w = fwidth(d);
	float ink = 1.0 - smoothstep(-w, w, d);
	float glow = exp(-max(d, 0.0) * 9.0) * 0.32 * smoothstep(1.0, 0.72, max(abs(p.x), abs(p.y)));
	vec3 col = mix(tint.rgb, vec3(1.0), 0.28) * ink * 0.95 + tint.rgb * glow;
	ALBEDO = col * ease * tint.a * mix(0.55, 1.0, glow_scale);
}
