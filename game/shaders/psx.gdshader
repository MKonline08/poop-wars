shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(960.0, 720.0);
instance uniform float seen = 1.0;  // he fades in dots when the camera is right behind his head
varying vec3 flat_uv;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xy = floor(clip.xy / clip.w * grid * 0.5 + 0.5) / (grid * 0.5) * clip.w;
	POSITION = clip;
	flat_uv = vec3(UV * clip.w, clip.w);
}
void fragment() {
	if (seen < 0.99 && !IN_SHADOW_PASS) {
		ivec2 px = ivec2(FRAGCOORD.xy / 2.0) & ivec2(3);
		int turn = px.x ^ px.y;
		float level = float(((px.y >> 1) & 1) | (((turn >> 1) & 1) << 1) | ((px.y & 1) << 2) | ((turn & 1) << 3));
		if ((level + 0.5) / 16.0 > seen) { discard; }
	}
	ALBEDO = texture(tex, mix(UV, flat_uv.xy / flat_uv.z, 0.35)).rgb;
	EMISSION = ALBEDO * 0.22; ROUGHNESS = 1.0;
}
