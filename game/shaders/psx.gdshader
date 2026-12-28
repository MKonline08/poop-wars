shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(960.0, 720.0);
instance uniform float seen = 1.0;  // he fades in dots when the camera is right behind his head
uniform bool him = false;  // this is his skin: the two below count
uniform vec3 skin = vec3(1.0);  // times the brown that was painted
uniform vec3 hair = vec3(1.0);
uniform bool bald = false;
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
	vec2 at = mix(UV, flat_uv.xy / flat_uv.z, 0.35);
	ALBEDO = texture(tex, at).rgb;
	if (him) {
		float top = max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b));
		float grey = 1.0 - (top - min(ALBEDO.r, min(ALBEDO.g, ALBEDO.b))) / max(top, 0.0001);
		if (grey > 0.42 && top < 0.10) {
			bool brow = at.x > 0.375 && at.x < 0.425 && at.y > 0.30 && at.y < 0.47;
			ALBEDO = bald && !brow ? vec3(0.107, 0.041, 0.017) * skin : ALBEDO * hair;
		} else if (ALBEDO.r > ALBEDO.g && grey < 0.42) {
			ALBEDO = min(ALBEDO * skin, vec3(0.92));
		} else if (ALBEDO.g > ALBEDO.r * 1.3) {  // the painted leaves
			ALBEDO = vec3(0.107, 0.041, 0.017) * skin * clamp(ALBEDO.g / 0.1, 0.5, 1.1);
		}
	}
	EMISSION = ALBEDO * 0.22; ROUGHNESS = 1.0;
}
