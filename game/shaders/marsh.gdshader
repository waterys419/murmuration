shader_type spatial;
render_mode cull_disabled;
uniform float snow;
uniform float night;
varying float slope;
varying vec3 pos;
void vertex() {
	slope = abs(NORMAL.y);
	pos = VERTEX;
}
void fragment() {
	float pockets = 0.12*sin(pos.x*0.35+pos.z*0.72) + 0.08*sin(pos.z*1.8);
	float cover = smoothstep(0.05,0.9,snow) * smoothstep(0.25,0.88,slope + pockets);
	ALBEDO = mix(COLOR.rgb,vec3(0.75,0.8,0.92),cover) * mix(1.,0.42,night);
	ROUGHNESS = 1.;
}
