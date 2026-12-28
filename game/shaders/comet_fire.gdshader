shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float clock;
uniform float power;
uniform float glow;
varying float bright;
void vertex() {
	float u = UV.x;
	float phase = UV.y*48.0;
	float t = clock*7.0+phase;
	vec2 dir = normalize(VERTEX.xy);
	VERTEX.xy += u * (dir * (0.45+0.35*power+sin(t-7.0*u)*0.28) + vec2(-dir.y,dir.x)*sin(1.4*t-9.0*u)*0.26);
	VERTEX.z += u * (3.1+power*5.8) * (0.86+0.18*cos(t)+0.12*sin(phase));
	bright = (0.82+0.52*power) * mix(1.0,power,step(0.55,UV.y)) * (0.86+0.14*sin(t));
	bright *= smoothstep(2.0,6.0,distance(CAMERA_POSITION_WORLD,(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz));
}
void fragment() {
	vec3 fire = mix(vec3(1.45,2.05,2.6),vec3(0.055,0.55,1.85),smoothstep(0.12,0.82,UV.x));
	ALBEDO = fire * bright * (1.0-smoothstep(0.04,1.0,UV.x)) * glow;
}
