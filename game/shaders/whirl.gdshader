shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A whirlwind: bands of dust that race round a bending funnel, cut out in big pixels.
uniform sampler2D drift : filter_nearest, repeat_enable;
uniform float clock = 0.0;
varying float shade;
void vertex() {
	float h = UV.y;
	VERTEX.x += sin(clock * 3.1 + h * 3.5) * 0.55 * h;
	VERTEX.z += cos(clock * 2.6 + h * 3.0) * 0.55 * h;
	shade = COLOR.r;
}
void fragment() {
	vec2 p = floor(vec2(UV.x * 48.0, UV.y * 40.0)) / vec2(48.0, 40.0);
	float n = textureLod(drift, vec2(p.x + p.y * 0.9 + clock * (1.5 - shade * 0.4), p.y * 0.55 - clock * 0.22) * vec2(0.25, 0.7), 0.0).g;
	n = n * 0.75 + 0.25 * textureLod(drift, vec2(p.x * 1.0 + clock * 2.0, p.y * 3.0), 0.0).g;
	float edge = 0.40 + smoothstep(0.6, 1.0, p.y) * 0.35;
	if (n < edge) {
		discard;
	}
	float light = 0.62 + 0.38 * floor(smoothstep(edge, 0.85, n) * 4.0 + 0.5) / 4.0;
	ALBEDO = vec3(0.72, 0.50, 0.27) * light * (0.65 + 0.35 * shade) * 1.12;
	ALPHA = 0.86;
}
