shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec3 base_col : source_color = vec3(0.05, 0.05, 0.03);
uniform vec3 tip_col : source_color = vec3(0.35, 0.27, 0.15);
uniform float clock = 0.0;
uniform float wind = 0.3;
uniform float snow;
uniform vec3 gust_dir = vec3(1.0, 0.0, 0.3);

varying float hgt;

void vertex() {
	hgt = COLOR.r;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 op = MODEL_MATRIX[3].xyz;
	float ph = op.x * 0.07 + op.z * 0.05;
	float sway = sin(clock * (1.1 + wind) + ph) * 0.5 + sin(clock * 2.3 + ph * 2.7) * 0.25 + 0.6;
	float bend = hgt * hgt * (0.12 + wind * 0.9) * sway;
	vec3 local_dir = (inverse(MODEL_MATRIX) * vec4(normalize(gust_dir), 0.0)).xyz;
	VERTEX += local_dir * bend;
	VERTEX.y -= bend * bend * 0.15;
}

void fragment() {
	ALBEDO = mix(base_col, tip_col, smoothstep(0.1, 1.0, hgt));
	ALBEDO = mix(ALBEDO, vec3(0.88,0.91,1.), snow * smoothstep(0.94-snow*0.38,1.,hgt));
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.35, 0.25, 0.12) * hgt;
}
