shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Solid things on the map. COLOR is painted light, UV2 says which tiles: x = first + 64 * second, y = how much of the second.
#include "tiles.gdshaderinc"
uniform float plain_layer = 0.0;
varying flat float kinds;
varying vec3 world;
void vertex() {
	kinds = UV2.x;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = mod(floor(kinds + 0.5), 64.0);
	float b = floor((kinds + 0.5) / 64.0);
	vec3 c = pick(UV, a).rgb;
	if (UV2.y > 0.004) {
		// ragged pixel edges where two kinds of ground meet
		float rough = textureLod(tiles, vec3(floor(UV * 64.0) / 64.0 * 2.0 + 0.004, plain_layer), 0.0).r + textureLod(tiles, vec3(floor(UV * 32.0) / 32.0 * 0.5 + 0.004, plain_layer), 0.0).r - 1.0;
		c = mix(c, pick(UV, b).rgb, smoothstep(0.42, 0.58, UV2.y + rough * 1.5));
	}
	NORMAL = relief(UV, a, NORMAL, VERTEX, VIEW_MATRIX, 2.6);
	ALBEDO = lit(c, COLOR.rgb) * cloud_shade(world.xz);
	ROUGHNESS = 1.0;
}
