shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// Sheets of sand that blow past when you are in the storm. Two rings round the camera, slow and soft on the eyes.
uniform sampler2D drift : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float much = 0.0;
varying flat float layer;
varying vec2 at;
varying vec3 p3;
void vertex() {
	layer = UV2.x;
	float a = UV.x * TAU;
	at = UV;
	vec3 p = vec3(cos(a), 0.0, sin(a)) * (layer < 0.5 ? 2.6 : 6.5) + vec3(0.0, (UV.y - 0.45) * (layer < 0.5 ? 6.0 : 13.0), 0.0);
	p3 = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + p, 1.0);
}
void fragment() {
	// the wind blows along x the whole way round: past you on two sides, at you and away on the others
	float size = layer < 0.5 ? 9.0 : 21.0;
	vec2 p = vec2(p3.x + p3.z * 0.35 - clock * (layer < 0.5 ? 1.1 : 1.7), p3.y * 1.25 + p3.z * 0.55 + clock * 0.05) / size + layer * 0.37;
	float n = textureLod(drift, p, 0.0).r * 0.72 + textureLod(drift, p * vec2(1.6, 3.4) + 0.3, 0.0).g * 0.28;
	float streak = smoothstep(0.36, 0.86, n);
	ALBEDO = mix(vec3(0.30, 0.175, 0.075), vec3(0.60, 0.40, 0.20), n);
	ALPHA = streak * 0.40 * much * smoothstep(0.0, 0.25, at.y) * smoothstep(1.0, 0.75, at.y);
}
