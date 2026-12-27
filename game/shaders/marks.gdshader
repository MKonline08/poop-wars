shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;
// Wet spots from the water guns: they darken what is under them, drip down walls and slowly dry.
uniform sampler2D drift : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying flat vec4 mark;  // when it was made, its own dice, how long it lasts, and 1 on a wall
varying flat float big;
void vertex() {
	mark = INSTANCE_CUSTOM;
	big = length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	float n = max(floor(big * 23.0), 4.0);  // the same pixels as the textures
	vec2 p = (floor(UV * n) + 0.5) / n * 2.0 - 1.0;
	float old = (clock - mark.x) / mark.z;
	float rough = textureLod(drift, p * 0.09 * max(big, 0.5) + mark.y, 0.0).g - 0.5;
	float spot = 1.0 - length(p * vec2(1.0, mix(1.0, 1.5, mark.w)) + vec2(0.0, mark.w * 0.35)) * 1.35 + rough * 0.9;
	if (mark.w > 0.5) {  // drips
		float lane = floor(UV.x * n);
		float dice = fract(sin(lane * 12.9 + mark.y * 78.0) * 43758.5);
		float run = min((clock - mark.x) * 0.9, 1.0) * dice * 1.15 - 0.1;
		if (dice > 0.55 && abs(p.x) < 0.5 && p.y > -0.3 && p.y < run) {
			spot = max(spot, 0.3);
		}
	}
	// it dries from the edge to the middle
	float wet = step(0.02 + smoothstep(0.35, 1.0, old) * 0.75, spot) * (0.55 + 0.45 * step(0.28 + old * 0.4, spot));
	wet *= 1.0 - smoothstep(0.85, 1.0, old);
	ALBEDO = mix(vec3(1.0), vec3(0.47, 0.49, 0.55), wet);
}
