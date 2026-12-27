shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
// The clay vase of a player who is out. Like psx.gdshader, but the see-through pixels of the picture take the colour of his power.
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform vec3 paint : source_color = vec3(0.8, 0.5, 0.3);
uniform vec2 grid = vec2(960.0, 720.0);
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xy = floor(clip.xy / clip.w * grid * 0.5 + 0.5) / (grid * 0.5) * clip.w;
	POSITION = clip;
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = mix(c.rgb * paint * 2.1, c.rgb, step(0.7, c.a)) * COLOR.rgb;
	EMISSION = ALBEDO * 0.20;
	ROUGHNESS = 1.0;
}
