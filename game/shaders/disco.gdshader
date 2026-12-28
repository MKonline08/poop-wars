shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Everything in the plane that glows by itself. kind 0 is the dance floor, 1 a strip of LEDs, 2 the screen behind the music.
// t is the time of the song in seconds, power goes up when the beat drops. Nothing flickers: colours glide from beat to beat.
uniform int kind = 0;
uniform float t = 0.0;
uniform float power = 0.4;
const float BEAT = 2.33333;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 hue(float h, float s, float v) {
	vec3 k = abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0;
	return v * mix(vec3(1.0), clamp(k, 0.0, 1.0), s);
}
float shape(vec2 c, float n, float mode) {  // how bright a tile is on beat n, 0 to 1
	if (mode < 1.0) return 1.0 - smoothstep(0.0, 1.6, abs(length(c) - mod(n, 6.0) * 1.7));  // rings that run outwards
	if (mode < 2.0) return mod(c.x + c.y + n, 3.0) < 1.0 ? 1.0 : 0.12;  // stripes that walk
	if (mode < 3.0) return mod(floor(c.x) + floor(c.y) + n, 2.0) < 1.0 ? 1.0 : 0.10;  // a chess board that swaps
	return hash(c + n * 7.13) > 0.5 ? 1.0 : 0.08;
}
void fragment() {
	float b = max(t - 0.135, 0.0) * BEAT;
	float n = floor(b);
	float k = smoothstep(0.0, 0.45, fract(b));
	float hit = 1.0 - fract(b);
	vec3 c = vec3(0.0);
	if (kind == 0) {
		vec2 cell = floor(UV) - vec2(3.0, 12.0) + 0.5;
		vec2 in_ = abs(fract(UV) - 0.5) * 2.0;
		float mode = mod(floor(n / 16.0), 4.0);
		float m = mix(shape(cell, n - 1.0, mode), shape(cell, n, mode), k);
		float h = hash(cell) * 0.16 + t * 0.05 + length(cell) * 0.045;
		c = hue(h, 0.85, 1.0) * mix(0.10, 1.0, m) * (0.45 + 0.75 * power);
		c *= 0.72 + 0.28 * (1.0 - max(in_.x, in_.y));  // each tile is brighter in the middle
		c = mix(c, vec3(0.012), step(0.90, max(in_.x, in_.y)));
	} else if (kind == 1) {
		float dot_ = smoothstep(0.62, 0.30, abs(fract(UV.x * 9.0) - 0.5)) * smoothstep(1.0, 0.5, abs(UV.y - 0.5) * 2.0);
		float run = pow(0.5 + 0.5 * sin(UV.x * 2.2 - b * 1.5708), 3.0);
		c = hue(UV.x * 0.07 - t * 0.09, 0.9, 1.0) * (0.25 + 0.55 * dot_) * (0.55 + (0.5 + power) * run + 0.35 * power * hit) * 1.7;
	} else if (kind == 2) {
		vec2 p = vec2(floor(UV.x * 48.0), floor((1.0 - UV.y) * 24.0));
		float col = floor(p.x / 3.0);
		float high = (0.25 + 0.75 * hash(vec2(col, n))) * (0.35 + 0.65 * hit) + 0.10 * sin(t * 3.0 + col);
		high *= (0.45 + 0.55 * power) * 16.0;
		float lit = step(p.y, high) * step(0.5, mod(p.x, 3.0)) * step(0.5, mod(p.y, 2.0) + 0.6);
		c = mix(hue(0.72 + t * 0.02 + p.y * 0.012, 0.8, 0.13), hue(0.92 - p.y * 0.035 + t * 0.03, 0.9, 1.3), lit);
	}
	ALBEDO = c;
}
