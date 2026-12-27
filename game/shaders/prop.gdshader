shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// A turning propeller: a soft see-through disc with a darker edge. It never flickers.
void fragment() {
	float r = distance(UV, vec2(0.5)) * 2.0;
	ALBEDO = mix(vec3(0.20, 0.21, 0.19), vec3(0.75, 0.62, 0.25), smoothstep(0.90, 0.94, r));
	ALPHA = 0.20 * smoothstep(0.1, 0.3, r) * (r > 0.98 ? 0.0 : 1.0);
}
