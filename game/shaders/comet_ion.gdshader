shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 sun;
uniform float glow;
varying float fade;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz - sun*UV.x*51.0;
	vec3 to_eye = CAMERA_POSITION_WORLD-p;
	vec3 side = cross(sun,to_eye);
	p += side / max(length(side),0.001) * (UV.y-0.5) * (0.56+UV.x);
	fade = smoothstep(3.0,10.0,length(to_eye)) * (1.0-UV.x);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.0);
}
void fragment() {
	ALBEDO = vec3(0.28,0.68,1.0)*exp(-abs(UV.y-0.5)*10.0)*fade*glow;
}
