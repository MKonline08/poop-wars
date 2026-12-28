shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
// Clothes, hats and hair: two colours and a pattern, drawn in the same chunky pixels as the skin.
uniform vec3 a : source_color = vec3(0.8);
uniform vec3 b : source_color = vec3(0.2);
uniform int pattern = 0;  // 0 plain, 1 stripes, 2 checks, 3 camo, 4 flowers, 5 stripes on the side, 6 sole, 7 denim, 8 strands
uniform bool painted = false;  // the colours are in the model, white is the chosen one
uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform bool has_art = false;
uniform vec2 grid = vec2(960.0, 720.0);
instance uniform float seen = 1.0;
varying vec3 rest;
varying float deep;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xy = floor(clip.xy / clip.w * grid * 0.5 + 0.5) / (grid * 0.5) * clip.w;
	POSITION = clip;
	rest = vec3(UV, UV2.x);
	deep = UV2.y;
}
float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p); vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(i), dice(i + vec2(1, 0)), f.x), mix(dice(i + vec2(0, 1)), dice(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	if (seen < 0.99 && !IN_SHADOW_PASS) {
		ivec2 px = ivec2(FRAGCOORD.xy / 2.0) & ivec2(3);
		int turn = px.x ^ px.y;
		float level = float(((px.y >> 1) & 1) | (((turn >> 1) & 1) << 1) | ((px.y & 1) << 2) | ((turn & 1) << 3));
		if ((level + 0.5) / 16.0 > seen) { discard; }
	}
	vec2 px = floor(rest.xy * 150.0);
	vec3 c = a;
	if (painted) {
		c = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), a, COLOR.a);
	} else if (pattern == 1) {
		c = mod(px.y, 12.0) < 5.0 ? b : a;
	} else if (pattern == 2) {
		float n = step(mod(px.x, 14.0), 6.0) + step(mod(px.y, 14.0), 6.0);
		c = mix(a, b, n * 0.5);
	} else if (pattern == 3) {
		float n = soft(px * 0.11);
		float m = soft(px * 0.13 + 40.0);
		c = n > 0.58 ? b : m > 0.6 ? mix(a, b, 0.5) * 0.7 : a;
	} else if (pattern == 4) {
		vec2 cell = floor(px / 11.0);
		vec2 q = mod(px, 11.0) - 5.0 - floor(vec2(dice(cell), dice(cell + 9.0)) * 3.0 - 1.0);
		float d = abs(q.x) + abs(q.y);
		c = d < 1.5 ? vec3(0.9, 0.65, 0.1) : (d < 4.5 && min(abs(q.x), abs(q.y)) < 1.5) ? b : a;
	} else if (pattern == 5) {
		c = abs(deep + 0.035) < 0.02 && abs(rest.x) > 0.105 ? b : a;
	} else if (pattern == 6) {
		c = rest.y < 0.028 ? b : (mod(px.y, 4.0) < 2.0 && rest.y > 0.05 && rest.y < 0.1 && deep > -0.02 && deep < 0.06 && abs(abs(rest.x) - 0.095) < 0.022 ? b : a);
	} else if (pattern == 7) {
		c = a * (0.82 + 0.3 * soft(px * 0.09)) * (mod(px.x + px.y, 3.0) < 1.0 ? 0.82 : 1.0);
	} else if (pattern == 8) {
		c = a * (0.6 + 0.65 * dice(vec2(px.x, floor(px.y / 7.0))));
	}
	if (has_art && rest.z > 0.0 && abs(rest.x) < 0.085 && rest.y > 1.52 && rest.y < 1.69) {
		vec4 t = texture(art, vec2(rest.x / 0.17 + 0.5, 1.0 - (rest.y - 1.52) / 0.17));
		c = mix(c, t.rgb, step(0.5, t.a));
	}
	c *= 0.86 + 0.22 * dice(px) ;
	ALBEDO = c;
	EMISSION = ALBEDO * 0.22; ROUGHNESS = 1.0;
}
