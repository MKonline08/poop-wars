shader_type spatial;
render_mode specular_disabled;
// The ground. "soil" is a small picture of the whole arena: red dirt, green mud, blue grass, alpha painted light.
#include "tiles.gdshaderinc"
uniform sampler2D soil : filter_linear, repeat_disable;
uniform float span = 300.0;
uniform vec4 layers;  // sand, dirt, mud, grass
uniform float plain_layer = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = world.xz / 2.8;
	vec2 spot = floor(uv * 64.0) / 64.0;  // edges between soils follow the pixels
	vec4 s = textureLod(soil, spot * 2.8 / span + 0.5, 0.0);
	float rough = textureLod(tiles, vec3(spot * 0.5 + 0.004, plain_layer), 0.0).r + textureLod(tiles, vec3(spot * 0.13 + 0.004, plain_layer), 0.0).r - 1.0;
	vec3 part = s.rgb + rough * 0.9;
	vec2 w = fwidth(uv * 64.0);
	float soft = clamp(max(w.x, w.y) * 0.0073, 0.012, 0.25);
	// far away the small ripples would repeat, so bigger ones take over
	float far = clamp(length(VERTEX) / 70.0, 0.0, 0.7);
	vec3 c = mix(pick(uv, layers.x).rgb, pick(uv.yx * 0.23, layers.x).rgb, far);
	c = mix(c, pick(uv, layers.w).rgb, smoothstep(0.5 - soft, 0.5 + soft, part.b));
	c = mix(c, pick(uv, layers.y).rgb, smoothstep(0.5 - soft, 0.5 + soft, part.r));
	c = mix(c, pick(uv, layers.z).rgb, smoothstep(0.5 - soft, 0.5 + soft, part.g));
	ALBEDO = lit(c, vec3(s.a * 0.625)) * cloud_shade(world.xz);
	ROUGHNESS = 1.0;
}
