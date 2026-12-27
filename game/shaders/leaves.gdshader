shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Plants and flames: pictures with cut-out edges that sway in the wind.
#include "tiles.gdshaderinc"
uniform float flame_layer = -1.0;
uniform vec4 ring = vec4(0.0, 0.0, 9999.0, 1.0);  // the storm: fires outside it go out
varying float burns;
varying flat float kind;
varying vec3 up;
varying float shade;
void vertex() {
	kind = UV2.x;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = 1.0 - COLOR.a;
	VERTEX.x += sin(TIME * 1.3 + world.x * 0.35 + world.z * 0.2) * sway * 0.28;
	VERTEX.z += cos(TIME * 1.1 + world.z * 0.3) * sway * 0.18;
	burns = smoothstep(-0.5, 2.5, ring.z - distance(world.xz, ring.xy));
	up = NORMAL;
	shade = cloud_shade(world.xz);
}
void fragment() {
	vec2 uv = UV;
	bool fire = abs(kind - flame_layer) < 0.5;
	if (fire && mod(floor(TIME * 7.0), 2.0) > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	if (fire && burns < 0.99) {  // it shrinks down into the wood
		uv.y = 1.0 - (1.0 - uv.y) / max(burns, 0.01);
		if (uv.y < 0.02) {
			discard;
		}
	}
	vec4 c = pick(uv, floor(kind + 0.5));
	vec2 wide = fwidth(uv * 64.0);
	if (c.a * (1.0 + 0.3 * max(log2(max(wide.x, wide.y)), 0.0)) < 0.5) {
		discard;
	}
	ALBEDO = lit(c.rgb, COLOR.rgb) * (fire ? 1.0 : shade);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);  // both sides get the same light
	if (fire) {
		EMISSION = ALBEDO * 1.6;
	}
	ROUGHNESS = 1.0;
}
