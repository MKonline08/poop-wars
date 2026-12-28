shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
// A soft beam of light in the plane. It gets thinner towards its end.
uniform vec3 tint : source_color = vec3(1.0);
uniform float power = 0.4;
void fragment() {
	ALBEDO = tint * (0.5 + power);
	ALPHA = 0.16 * (1.0 - UV.y) * smoothstep(0.0, 0.4, UV.x) * smoothstep(1.0, 0.6, UV.x);
}
