shader_type spatial;
render_mode cull_back, specular_disabled, unshaded, shadows_disabled;
// Low clouds between the plane and the land: white above, warm grey below, in a few flat steps. seen makes them go away in small dots.
uniform float seen = 1.0;
varying vec3 up;
void vertex() {
	up = NORMAL;
}
void fragment() {
	if (seen < 0.99) {
		ivec2 px = ivec2(FRAGCOORD.xy / 2.0) & ivec2(3);
		int turn = px.x ^ px.y;
		float level = float(((px.y >> 1) & 1) | (((turn >> 1) & 1) << 1) | ((px.y & 1) << 2) | ((turn & 1) << 3));
		if ((level + 0.5) / 16.0 > seen) {
			discard;
		}
	}
	float bright = dot(normalize(up), normalize(vec3(-0.55, 0.75, 0.35))) * 0.5 + 0.5;
	bright = floor(bright * 6.0 + 0.5) / 6.0;
	ALBEDO = mix(vec3(0.52, 0.50, 0.55), vec3(0.98, 0.92, 0.80), bright) * vec3(0.55, 0.52, 0.45);  // dusty, like the sky
}
