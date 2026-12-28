shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// The number in the sky, made of lit dust: warm at the bottom, worn at the edges, drifting very slowly. A new number blows in while the old one blows away.
uniform sampler2D now : filter_linear, repeat_disable;
uniform sampler2D before : filter_linear, repeat_disable;
uniform sampler2D drift : filter_linear, repeat_enable;
uniform float turn = 1.0;  // 0 is the old number, 1 the new one
uniform float glow = 0.0;
uniform float clock = 0.0;
uniform float see = 1.0;  // fades away while something on the screen is in front of it
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float letters(sampler2D page, vec2 uv, float gone, float dust) {
	float a = texture(page, uv + vec2(gone * 0.10, -gone * 0.04) * (dust - 0.2)).r;
	return a * smoothstep(gone * 1.25 - 0.22, gone * 1.25, dust + 0.001);
}
void fragment() {
	vec2 uv = (floor(UV * vec2(450.0, 300.0)) + 0.5) / vec2(450.0, 300.0);
	float dust = clamp((texture(drift, uv * vec2(1.1, 0.75) + vec2(clock * 0.006, 0.0)).g * 0.65 + texture(drift, uv * 2.7 - vec2(clock * 0.011, 0.0)).g * 0.35 - 0.2) * 1.6, 0.0, 1.0);
	float a = max(letters(now, uv, 1.0 - turn, dust), letters(before, uv, turn, dust));
	// a soft light round it
	float near = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 way = vec2(cos(float(i) * 0.785), sin(float(i) * 0.785));
		near += textureLod(now, uv + way * vec2(0.020, 0.030), 0.0).r + textureLod(now, uv + way * vec2(0.045, 0.066), 0.0).r * 0.6;
	}
	near *= turn / 12.8;
	float lit = smoothstep(0.15, 0.85, uv.y);
	vec3 c = mix(vec3(0.62, 0.52, 0.36), vec3(0.70, 0.30, 0.09), lit) * mix(0.70, 1.15, dust);
	c = mix(c, vec3(0.62, 0.50, 0.34), step(0.70, uv.y));  // the words stay light, or nobody can read them
	float solid = a * mix(0.80, 0.97, dust);
	ALBEDO = mix(vec3(0.75, 0.36, 0.12), c, smoothstep(0.0, 0.5, a)) * (1.0 + 0.7 * glow);
	ALPHA = clamp(solid + near * (0.42 + 0.35 * glow) * (1.0 - solid), 0.0, 1.0) * see;
}
