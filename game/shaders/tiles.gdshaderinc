// Shared by everything on the map: 64 pixel tiles, crisp up close and calm far away.
uniform sampler2DArray tiles : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D drift : filter_linear, repeat_enable;
uniform float clock = 0.0;

float cloud_shade(vec2 at) {
	// soft shadows of clouds that slide over the land, in small steps so they fit the pixels
	vec2 p = floor(at * 2.0) / 2.0;
	float thick = textureLod(drift, p / 170.0 - vec2(0.0042, 0.0023) * clock * 1.6, 0.0).r;
	return 1.0 - 0.40 * floor(smoothstep(0.56, 0.72, thick) * 6.0 + 0.5) / 6.0;
}

vec4 pick(vec2 uv, float layer) {
	vec2 px = uv * 64.0;
	vec2 wide = max(fwidth(px), vec2(0.0001));
	vec2 seam = floor(px + 0.5);
	vec2 at = (seam + clamp((px - seam) / wide, -0.5, 0.5)) / 64.0;
	return textureGrad(tiles, vec3(at, layer), dFdx(uv) * 0.6, dFdy(uv) * 0.6);  // 0.6 keeps far textures sharper
}

vec3 relief(vec2 uv, float layer, vec3 normal, vec3 view, mat4 to_view, float strong) {
	// the light and dark of a texture as bumps, so a low sun and the lamps pick out bricks, planks and ripples. Only close by
	float near = 1.0 - smoothstep(12.0, 34.0, length(view));
	if (near <= 0.0) {
		return normal;
	}
	float here = dot(textureLod(tiles, vec3(uv, layer), 0.0).rgb, vec3(0.333));
	float hx = dot(textureLod(tiles, vec3(uv + vec2(0.0156, 0.0), layer), 0.0).rgb, vec3(0.333)) - here;
	float hy = dot(textureLod(tiles, vec3(uv + vec2(0.0, 0.0156), layer), 0.0).rgb, vec3(0.333)) - here;
	vec3 px = dFdx(view);
	vec3 py = dFdy(view);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 r1 = cross(py, normal);
	vec3 r2 = cross(normal, px);
	vec3 t = r1 * ux.x + r2 * uy.x;
	vec3 b = r1 * ux.y + r2 * uy.y;
	float big = max(dot(t, t), dot(b, b));
	if (big < 1e-14) {
		return normal;
	}
	float s = inversesqrt(big);
	return normalize(normal - (t * hx + b * hy) * s * strong * near);
}

vec3 lit(vec3 texel, vec3 paint) {
	// like the PS1: half grey leaves a texture as it is, brighter lights it up, darker shades it
	return pow(clamp(texel * paint * 2.0, 0.0, 1.0), vec3(2.2));
}
