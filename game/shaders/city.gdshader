shader_type spatial;
render_mode cull_disabled;

uniform float dusk;
uniform float wet;
uniform float lightning;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.91, 78.23))) * 43758.5453);
}

void fragment() {
	int finish = int(UV2.x + 0.5);
	vec3 pigment = COLOR.rgb;
	vec3 light = vec3(0.);
	float gloss = 0.;
	if (finish == 1) {
		// Each bay gets shutters, a sill and its own time to light up.
		vec2 pane = abs(fract(UV) - 0.5);
		float seed = hash(floor(UV) + UV2.y);
		float aa = clamp(fwidth(UV.x) * 0.5, 0.008, 0.15);
		float inset = max(pane.x - 0.165, pane.y - 0.26);
		float glass = 1. - smoothstep(-aa, aa, inset);
		if (pane.y < 0.275 && pane.x < 0.3) {
			pigment *= vec3(0.19, 0.25, 0.24);
		}
		if (abs(fract(UV.y)-0.21) < 0.025 && pane.x < 0.225) {
			pigment *= 1.5;
		}
		float on = smoothstep(seed, seed + 0.12, dusk);
		pigment = mix(pigment, vec3(0.024,0.028,0.04), glass);
		float bars = smoothstep(0.005, 0.027, min(pane.x,pane.y));
		light = vec3(2.4, 1.03, 0.29) * on * (0.55 + seed) * glass * mix(0.28,1.,bars);
	} else if (finish == 2) {
		vec2 tile = vec2((pos.x+pos.z)*3.4,pos.y*7.);
		float flutes = cos(tile.x*6.283);
		float pattern = (0.89 + 0.11*flutes) * (0.78 + 0.22*fract(tile.y));
		pigment *= mix(pattern,0.8,smoothstep(0.3,1.5,length(fwidth(tile))));
		gloss = 0.18;
	} else if (finish == 3) {
		vec2 stone = vec2((pos.x+pos.z)*0.72,pos.y*1.5);
		stone.x += 0.5*mod(floor(stone.y),2.);
		pigment *= 0.76 + 0.23 * hash(floor(stone));
	} else if (finish == 4) {
		light = vec3(4.,1.75,0.45)*smoothstep(0.02,0.4,dusk);
	} else if (finish == 5) {
		gloss = 0.5;
		METALLIC = 0.42;
	}
	float soak = wet * (finish == 2 || finish == 5 ? 1.0 : 0.5);
	ALBEDO = pigment * mix(1.,0.63,soak);
	ROUGHNESS = mix(0.92-gloss,0.15,soak);
	SPECULAR = 0.32 + 0.5*soak;
	EMISSION = light + lightning * pigment * vec3(0.55,0.72,1.2);
}
