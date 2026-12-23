shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float density;
uniform vec3 tint : source_color;
varying vec3 pos;
float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3,p3.yzx + 33.33);
	return fract((p3.x + p3.y)*p3.z);
}
float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec2 i = floor(p);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y += sin(pos.x*0.079+clock*0.16) * cos(pos.z*0.085-clock*0.09) * 0.85;
}
void fragment() {
	vec2 p = (pos.xz - vec2(1.8,0.55)*clock)*vec2(0.015,0.028);
	float bank = noise(p) + 0.4*noise(p*2.6+clock*0.035) + 0.12*noise(p*8.);
	float dist = length(pos-CAMERA_POSITION_WORLD);
	ALBEDO = tint;
	ALPHA = density * smoothstep(0.55,1.25,bank) * smoothstep(8.,55.,dist) * (1.-smoothstep(240.,400.,dist));
}
