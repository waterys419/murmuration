shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Haze is our own (FOG), matched to the far ranges, so the forest stays dark and calm.
// Pines: dark needles, lighter tips, a slow sway in the wind, snow on the upper sides of the boughs.

uniform vec3 needle_col : source_color = vec3(0.022, 0.04, 0.03);
uniform vec3 tip_col : source_color = vec3(0.06, 0.085, 0.05);
uniform vec3 bark_col : source_color = vec3(0.035, 0.025, 0.02);
uniform float clock;
uniform float wind = 0.3;
uniform float snow;
uniform float night;
uniform vec3 haze_col : source_color = vec3(0.6, 0.55, 0.6);
uniform float haze = 0.0026;
varying vec3 wpos;

varying float open;
varying float tip;
varying float up;
varying float shade;
varying float bark;

void vertex() {
	open = COLOR.r;
	tip = COLOR.b;
	up = NORMAL.y;
	bark = step(COLOR.r, 0.31) * step(0.29, COLOR.r) * (1.0 - tip);
	shade = INSTANCE_CUSTOM.r;
	float hf = COLOR.g;
	float ph = INSTANCE_CUSTOM.g;
	float sway = sin(clock * (0.7 + wind * 0.8) + ph) * 0.6 + sin(clock * 1.9 + ph * 3.0) * 0.25;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += hf * hf * sway * (0.004 + wind * 0.012);
	VERTEX.z += hf * hf * sway * (0.002 + wind * 0.006) * cos(ph);
}

void fragment() {
	vec3 col = mix(needle_col * (0.35 + open * 0.75), tip_col, tip * 0.5) * shade;
	col = mix(col, bark_col, bark);
	float cover = smoothstep(0.05, 0.9, snow) * smoothstep(0.55, 0.9, up + tip * 0.15 - (1.0 - open) * 0.3);
	ALBEDO = mix(col, vec3(0.72, 0.76, 0.85), cover * 0.85) * mix(1.0, 0.5, night);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.03, 0.025, 0.012) * tip * (1.0 - night);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * 0.55));
}
