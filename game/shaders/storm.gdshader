shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// The wall of the sandstorm: three open rings of rolling dust in one mesh. UV2.x is the ring, UV.y runs from the ground up.
uniform sampler2D drift : filter_linear, repeat_enable;
uniform vec3 ring = vec3(0.0, 0.0, 130.0);  // middle and radius
uniform float clock = 0.0;
uniform float rise = 0.0;  // how far it has come up
uniform float veil = 0.0;  // the camera is in the storm itself
uniform vec3 fog : source_color = vec3(0.66, 0.50, 0.33);
varying vec3 world;
varying flat float layer;
varying vec3 out_;
void vertex() {
	layer = UV2.x;
	float a = UV.x * TAU;
	out_ = vec3(cos(a), 0.0, sin(a));
	float tall = layer < 0.5 ? 13.0 : layer < 1.5 ? 36.0 : 56.0;
	float far = ring.z + (layer < 0.5 ? 0.0 : layer < 1.5 ? 3.5 : 13.0) + UV.y * (layer < 0.5 ? 1.0 : 9.0);  // it leans away a little
	world = vec3(ring.x, 0.0, ring.y) + out_ * far + vec3(0.0, UV.y * tall * mix(0.35, 1.0, rise) - 7.0 * (1.0 - UV.y) - 3.0 * (1.0 - rise), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
float roll(vec2 k, float size, float pace) {
	// the same dust from two sides, so it has no seam and does not stretch when the ring gets smaller
	vec2 w = pow(abs(out_.zx), vec2(3.0));
	w /= w.x + w.y;
	float s = clock * pace;
	float up = world.y * k.y;
	float a = dot(textureLod(drift, vec2(world.x * k.x - s * sign(out_.z), up) / size, 0.0).rg, vec2(0.68, 0.32));
	float b = dot(textureLod(drift, vec2(world.z * k.x + s * sign(out_.x), up) / size + 0.37, 0.0).rg, vec2(0.68, 0.32));
	return a * w.x + b * w.y;
}
void fragment() {
	float h = UV.y;
	float pace = layer < 0.5 ? 5.0 : layer < 1.5 ? 3.2 : 2.0;
	float big = roll(vec2(1.0, 1.7), 95.0, pace) ;
	float fine = roll(vec2(1.0, 1.9), 34.0, pace * 1.7);
	float n = big * 0.62 + fine * 0.38;
	// billows: every step up is a little lighter, like the painted clouds
	float light = clamp(0.20 + h * 0.62 + (n - 0.5) * 1.15, 0.0, 1.0);
	light = floor(light * 7.0 + 0.5) / 7.0;
	vec3 c = mix(vec3(0.075, 0.038, 0.016), vec3(0.56, 0.335, 0.145), light * light * 0.45 + light * 0.55);
	c *= 1.0 + 0.16 * dot(out_, normalize(vec3(-0.79, 0.0, 0.61)));  // the sun
	float top = (layer < 0.5 ? 0.52 : 0.66) + (big - 0.5) * 0.80 + (fine - 0.5) * 0.3;  // a ragged upper edge
	float a = smoothstep(top + 0.10, top - 0.10, h - 0.12);
	if (layer < 0.5) {
		a *= 0.75 * smoothstep(0.30, 0.62, n + (0.5 - h) * 0.5);
	} else {
		a *= 0.97;
	}
	float near = distance(CAMERA_POSITION_WORLD, world);
	a *= smoothstep(0.4, 3.5, near) * smoothstep(0.0, 0.25, rise);
	c = mix(c, vec3(0.62, 0.47, 0.30), smoothstep(90.0, 420.0, near) * 0.35);
	c = mix(c, fog, veil);
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * (1.0 - veil * 0.4);
}
