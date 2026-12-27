shader_type spatial;
render_mode cull_disabled;
// Desert plants. UV.x: 0 ribbed cactus, 1 pads, 2 stiff leaves, 3 fruit and flowers, 4 sage.
#include "res://shaders/snow_fx.gdshaderinc"
uniform float day = 1.0;
varying flat int kind;
varying vec3 at;
varying vec3 lnorm;
void vertex() {
	kind = int(UV.x + 0.5);
	at = VERTEX;
	lnorm = NORMAL;
}
void fragment() {
	vec3 col = kind == 4 ? COLOR.rgb * COLOR.rgb : sn_lin(max(COLOR.rgb, vec3(0.0)));
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING && kind != 4) {
		n = -n;
	}
	if (kind == 0) {
		// ribs run up it, pale spines along each
		float ang = atan(lnorm.z, lnorm.x);
		float rib = 0.5 + 0.5 * cos(ang * 15.0);
		col *= 0.42 + 0.75 * rib;
		float spine = smoothstep(0.86, 0.98, rib) * step(0.45, fract(at.y * 9.0));
		col = mix(col, vec3(0.62, 0.52, 0.33), spine * 0.55);
		col = mix(col, vec3(0.36, 0.27, 0.16), 0.55 * (1.0 - smoothstep(0.0, 0.7, at.y)));
	} else if (kind == 1) {
		vec2 q = fract(vec2(UV2.x * 13.0, UV2.y * 13.0)) - 0.5;
		col = mix(col, vec3(0.6, 0.5, 0.3), (1.0 - smoothstep(0.08, 0.2, length(q))) * 0.5);
	} else if (kind == 2) {
		col *= 0.7 + 0.5 * smoothstep(0.0, 0.6, length(at));
	}
	col = mix(col, vec3(0.42, 0.29, 0.17), 0.16);
	ALBEDO = col;
	NORMAL = n;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	BACKLIGHT = col * 0.25 * day;
}
