shader_type canvas_item;
// The PS1 picture: big pixels, 32 steps of each colour and a fine dither, with slightly darker corners.
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 low = vec2(480.0, 270.0);
uniform float shades = 31.0;
uniform float grain = 0.0;
const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};
void fragment() {
	vec2 cell = floor(SCREEN_UV * low);
	vec3 c = texture(screen, (cell + 0.5) / low).rgb;
	float d = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.42, 0.85, d) * 0.38;
	ivec2 k = ivec2(mod(cell, 4.0));
	c += (BAYER[k.y * 4 + k.x] / 16.0 - 0.47) * 0.8 / shades;
	c += (fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grain;
	COLOR = vec4(floor(clamp(c, 0.0, 1.0) * shades + 0.5) / shades, 1.0);
}
