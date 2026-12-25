shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Mountain tips above the clouds: grey rock, snow on the gentle slopes and the high ridges,
// and a pink glow from the low sun.

uniform vec3 rock_col : source_color = vec3(0.12, 0.115, 0.13);
uniform vec3 snow_col : source_color = vec3(0.92, 0.9, 0.95);
uniform vec3 glow_col : source_color = vec3(1.0, 0.62, 0.55);
uniform float glow = 0.2;
uniform vec3 haze_col : source_color = vec3(1.0, 0.75, 0.6);
uniform float haze = 0.0012;
uniform float far = 0.0;
varying vec3 wpos;
varying vec3 wn;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.91, 78.23))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = hash(floor(wpos.xz * 1.3 + wpos.y));
	float snow = smoothstep(0.62, 0.8, wn.y + (wpos.y - 40.0) * 0.004 + grain * 0.06) * (far > 0.5 ? 1.0 : smoothstep(9.0, 22.0, wpos.y));
	vec3 col = mix(rock_col * (0.8 + 0.35 * grain), snow_col, snow);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = glow_col * glow * snow * 0.12;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	FOG = vec4(haze_col, 1.0 - exp(-dist * haze * (far > 0.5 ? 0.22 : 1.0)));
}
