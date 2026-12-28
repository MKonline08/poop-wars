shader_type canvas_item;
// Low health: the edge of the screen gets wet. Drops and a soft blue rim that slide down very slowly, nothing blinks.
uniform sampler2D drift : filter_linear, repeat_enable;
uniform float much = 0.0;
uniform float heat = 0.0;  // he stands in a fire
uniform float clock = 0.0;
uniform float shape = 1.6;  // width / height
float water(vec2 p) {
	return texture(drift, p * vec2(0.9, 0.55) + vec2(0.0, -clock * 0.004)).g * 0.65 + texture(drift, p * vec2(2.3, 1.2) + vec2(0.3, -clock * 0.009)).g * 0.35;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float edge = pow(pow(abs(q.x), 3.5) + pow(abs(q.y), 3.5), 1.0 / 3.5);
	vec2 p = vec2(UV.x * shape, UV.y);
	p = floor(p * 230.0) / 230.0;  // big pixels, like the world
	float n = water(p);
	float rim = smoothstep(1.02 - much * 0.28, 1.14, edge + (n - 0.5) * 0.34);
	float drop = smoothstep(0.66, 0.70, n) * smoothstep(0.94 - much * 0.26, 1.04, edge);
	float shine = clamp((n - water(p - vec2(0.004, 0.008))) * 9.0, -0.4, 0.7) * drop;
	vec3 c = mix(vec3(0.10, 0.30, 0.44), vec3(0.42, 0.72, 0.88), clamp(drop * 0.55 + shine, 0.0, 1.0));
	COLOR = vec4(c, clamp(rim * 0.46 + drop * 0.34, 0.0, 0.62) * smoothstep(0.0, 0.25, much));
	float flame = smoothstep(0.62, 1.12, edge + (texture(drift, p * vec2(1.4, 0.7) + vec2(0.0, clock * 0.5)).g - 0.5) * 0.5) * heat;
	COLOR = mix(COLOR, vec4(mix(vec3(0.85, 0.22, 0.04), vec3(1.0, 0.66, 0.22), flame), 0.75), flame);
}
