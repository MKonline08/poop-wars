shader_type spatial;
render_mode specular_disabled;
// The ground. "soil" is a small picture of the whole arena: red dirt, green mud, blue grass, alpha painted light.
#include "tiles.gdshaderinc"
uniform sampler2D soil : filter_linear, repeat_disable;
uniform sampler2D road : filter_linear, repeat_disable;  // red asphalt, green pavement
uniform vec2 hard;
uniform float span = 300.0;
uniform vec3 soil_tint = vec3(1.0);
uniform vec3 earth_tint = vec3(1.0);
uniform vec3 leaf_tint = vec3(1.0);
uniform vec4 layers;  // sand, dirt, mud, grass
uniform float plain_layer = 0.0;
varying vec3 world;

float speck(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 dunes(vec2 at, float far, float wide, out vec2 tip) {
	// Sand without a picture that repeats: wind ripples that bend, run together and fade into smooth sand, grains, and big soft patches of light and dark.
	// at sits on the pixels. tip is how the ripples lean, for the light.
	float slow = textureLod(drift, at / 151.0, 0.0).r;
	float bend = textureLod(drift, at / 83.0 + 0.3, 0.0).r;
	float bend2 = textureLod(drift, at / 21.0 + 0.7, 0.0).g;
	float where = textureLod(drift, at / 67.0 + 0.5, 0.0).g;
	vec2 way = normalize(vec2(0.42, 1.0));
	float line = dot(at, way);
	float s = fract(line / 0.62 + (bend - 0.5) * 6.0 + (bend2 - 0.5) * 0.55);
	float up = s < 0.70 ? s / 0.70 : (1.0 - s) / 0.30;  // gentle on the side of the wind, steep behind
	float much = smoothstep(0.36, 0.56, where) * (1.0 - smoothstep(16.0, 46.0, far));
	float s2 = fract(line / 5.2 + (bend - 0.5) * 3.4 + (slow - 0.5) * 3.0);  // the big waves you see from further away
	float up2 = s2 < 0.72 ? s2 / 0.72 : (1.0 - s2) / 0.28;
	float fine = 1.0 - smoothstep(0.7, 1.8, wide);
	float t = 0.50 + (up - 0.5) * 0.26 * much + (up2 - 0.5) * 0.15 * (1.0 - smoothstep(90.0, 260.0, far)) + (slow - 0.5) * 0.65 + (where - 0.5) * 0.20;
	t += (speck(at * 22.857) - 0.5) * 0.17 * fine;
	t -= step(0.9965, speck(at * 22.857 + 7.0)) * 0.30 * fine;  // a dark grain here and there
	t = mix(t, floor(t * 14.0 + 0.5) / 14.0, fine);
	tip = way * ((s < 0.70 ? 0.30 : -0.75) * much + (s2 < 0.72 ? 0.05 : -0.13)) * (1.0 - smoothstep(20.0, 60.0, far));
	t = clamp(t, 0.0, 1.0) * 4.0;
	vec3 c = mix(vec3(0.60, 0.455, 0.285), vec3(0.725, 0.575, 0.365), clamp(t, 0.0, 1.0));
	c = mix(c, vec3(0.815, 0.675, 0.460), clamp(t - 1.0, 0.0, 1.0));
	c = mix(c, vec3(0.870, 0.750, 0.545), clamp(t - 2.0, 0.0, 1.0));
	return mix(c, vec3(0.925, 0.835, 0.655), clamp(t - 3.0, 0.0, 1.0));
}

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
	vec2 tip;
	vec3 c = dunes(max(w.x, w.y) < 1.0 ? spot * 2.8 : world.xz, length(VERTEX), max(w.x, w.y), tip) * soil_tint;
	c = mix(c, pick(uv, layers.w).rgb * leaf_tint, smoothstep(0.5 - soft, 0.5 + soft, part.b));
	c = mix(c, pick(uv, layers.y).rgb * earth_tint, smoothstep(0.5 - soft, 0.5 + soft, part.r));
	c = mix(c, pick(uv, layers.z).rgb * earth_tint, smoothstep(0.5 - soft, 0.5 + soft, part.g));
	vec2 h = textureLod(road, spot * 2.8 / span + 0.5, 0.0).rg + rough * 0.16;
	c = mix(c, pick(uv, hard.y).rgb, smoothstep(0.5 - soft, 0.5 + soft, h.g));
	c = mix(c, pick(uv, hard.x).rgb, smoothstep(0.5 - soft, 0.5 + soft, h.r));
	bool bare = max(max(part.r, part.g), max(part.b, max(h.r, h.g))) < 0.5;
	NORMAL = bare ? normalize(NORMAL - mat3(VIEW_MATRIX) * vec3(tip.x, 0.0, tip.y)) : relief(uv, h.r > 0.5 ? hard.x : h.g > 0.5 ? hard.y : part.g > 0.5 ? layers.z : part.r > 0.5 ? layers.y : part.b > 0.5 ? layers.w : layers.x, NORMAL, VERTEX, VIEW_MATRIX, 2.2);
	ALBEDO = lit(c, vec3(s.a * 0.625)) * cloud_shade(world.xz);
	ROUGHNESS = 1.0;
}
