shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// The coloured smoke over a fire that brought somebody back, and the soft light round it. UV2.x: 0 light, 1 and 2 smoke.
uniform sampler2D drift : filter_linear, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.2);
uniform float clock = 0.0;
uniform float grow = 0.0;  // how high it has come
uniform float see = 0.0;
varying flat float layer;
varying vec3 out_;
varying vec3 way;
void vertex() {
	layer = UV2.x;
	float a = UV.x * TAU;
	out_ = vec3(cos(a), 0.0, sin(a));
	float wide = layer < 0.5 ? 5.5 : (0.7 + pow(UV.y, 0.7) * 6.5) * (layer < 1.5 ? 1.0 : 0.6);
	vec3 p = MODEL_MATRIX[3].xyz + out_ * wide + vec3(sin(UV.y * 5.0 + clock * 0.5) * UV.y * 2.5, UV.y * 95.0 * (layer < 0.5 ? 1.0 : grow), cos(UV.y * 4.0 + clock * 0.4) * UV.y * 2.0);
	way = normalize(CAMERA_POSITION_WORLD - p);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float h = UV.y;
	float face = abs(dot(normalize(out_.xz), normalize(way.xz)));
	if (layer < 0.5) {  // the light: strong in the middle, nothing at the edge
		ALBEDO = mix(tint, vec3(1.0, 0.97, 0.88), 0.55);
		ALPHA = pow(face, 3.0) * 0.20 * see * smoothstep(1.0, 0.35, h);
	} else {
		vec2 p = vec2(UV.x * 2.0 + layer * 0.3, h * 5.0 - clock * 0.16);
		float n = textureLod(drift, p * vec2(1.0, 0.6), 0.0).r * 0.6 + textureLod(drift, p * vec2(2.0, 1.4), 0.0).g * 0.4;
		float light = floor(clamp(0.25 + n * 0.9 + (out_.x * -0.79 + out_.z * 0.61) * 0.18, 0.0, 1.0) * 6.0 + 0.5) / 6.0;
		ALBEDO = mix(tint * 0.40, mix(tint, vec3(1.0), 0.18), light);
		float a = smoothstep(0.28, 0.62, n + (face - 0.55) * 0.55) * smoothstep(1.0, 0.55, h);
		ALPHA = floor(a * 6.0 + 0.5) / 6.0 * 0.88 * see;
	}
}
