shader_type spatial;
render_mode specular_disabled, depth_draw_never;
// The pond: two pixel layers that slide over each other.
#include "tiles.gdshaderinc"
uniform float layer = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float t = floor(TIME * 8.0) / 8.0;
	vec3 a = pick(world.xz / 4.0 + vec2(t * 0.020, t * 0.012), layer).rgb;
	vec3 b = pick(world.zx / 6.5 - vec2(t * 0.013, t * 0.017), layer).rgb;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(lit(max(a, b), vec3(0.5)), vec3(0.50, 0.62, 0.60), f * 0.45);
	ALPHA = mix(0.70, 0.95, f);
	ROUGHNESS = 1.0;
}
