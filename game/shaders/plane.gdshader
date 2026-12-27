shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The transport plane: painted metal from outside and inside. dark is for the hold, glow for its lamps.
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform float dark = 1.0;
uniform vec3 glow : source_color = vec3(0.0);
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {  // the holes of a net
		discard;
	}
	ALBEDO = c.rgb * dark;
	EMISSION = ALBEDO * 0.16 + glow * c.rgb;
	ROUGHNESS = 1.0;
}
