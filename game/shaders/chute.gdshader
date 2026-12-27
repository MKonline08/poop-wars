shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The poop parachute. The see-through pixels of its picture take the colour of the team. seen makes it go away in small dots.
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
instance uniform vec4 paint : source_color = vec4(0.9, 0.7, 0.3, 1.0);
instance uniform float seen = 1.0;
void fragment() {
	if (seen < 0.99 && !IN_SHADOW_PASS) {
		ivec2 px = ivec2(FRAGCOORD.xy / 2.0) & ivec2(3);
		int turn = px.x ^ px.y;
		float level = float(((px.y >> 1) & 1) | (((turn >> 1) & 1) << 1) | ((px.y & 1) << 2) | ((turn & 1) << 3));
		if ((level + 0.5) / 16.0 > seen) {
			discard;
		}
	}
	vec4 c = texture(tex, UV);
	ALBEDO = mix(c.rgb * paint.rgb * 1.5, c.rgb, step(0.7, c.a));
	EMISSION = ALBEDO * 0.24;
	ROUGHNESS = 1.0;
}
