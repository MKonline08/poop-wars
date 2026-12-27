shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(320.0, 240.0);
varying vec3 flat_uv;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xy = floor(clip.xy / clip.w * grid * 0.5 + 0.5) / (grid * 0.5) * clip.w;
	POSITION = clip;
	flat_uv = vec3(UV * clip.w, clip.w);
}
void fragment() {
	ALBEDO = texture(tex, mix(UV, flat_uv.xy / flat_uv.z, 0.35)).rgb;
	ROUGHNESS = 1.0;
}
