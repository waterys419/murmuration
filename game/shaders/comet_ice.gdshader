shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float power;
uniform float glow = 1.0;
varying vec3 local_at;
varying vec3 local_eye;
void vertex() {
	local_at = VERTEX;
	local_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
// Dark veins with a hairline of white at the fracture. A second layer
// below the surface shifts as the viewer passes the ice.
float vein(vec3 p) {
	vec3 a = abs(fract(p + sin(p.yzx * 5.0) * 0.049) - 0.5);
	return min(min(a.x,a.y),a.z);
}
void fragment() {
	vec3 eye = normalize(local_eye-local_at);
	vec3 p = local_at * 1.15;
	float d = vein(p);
	float inner = vein(p - eye * 0.31 + 0.4);
	float edge = pow(1.0-clamp(abs(dot(NORMAL, VIEW)),0.0,1.0), 2.4);
	float glint = pow(max(0.0, dot(reflect(-VIEW,NORMAL),normalize(vec3(-0.6,0.9,0.5)))), 16.0);
	vec3 ice = mix(vec3(0.018,0.12,0.51),vec3(0.04,0.74,1.36),smoothstep(0.03,0.28,inner));
	ice *= 0.56 + 0.44*smoothstep(0.01,0.04,d);
	ice += vec3(0.49,0.98,1.0)*(1.5*edge + (1.0-smoothstep(0.002,0.014,d)) + 1.9*glint);
	ALBEDO = ice * (0.75 + glow*(0.34 + power*0.68));
}
