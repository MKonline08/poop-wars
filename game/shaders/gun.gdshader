shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The guns: one texture for all of them, repainted here for each rarity. The texture is a sheet of 2 x 8 skins, so the place on it says what a part is made of.
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(960.0, 720.0);
// Keep this short and without ifs: the graphics driver of ARM laptops gave up on a longer version with vertex_lighting.
uniform float fresh = 0.0;  // 0 is the worn one as it is in the texture, 1 has new paint
uniform float clean = 0.0;  // 1 is new paint without scratches
uniform vec4 pattern = vec4(0.0);  // how much of each: blotches, stripes, checks, diamonds
uniform vec3 body : source_color = vec3(0.5);
uniform vec3 body2 : source_color = vec3(0.5);
uniform vec3 stock : source_color = vec3(0.5);
uniform vec3 tank : source_color = vec3(0.5);
uniform vec3 wrap : source_color = vec3(0.5);
uniform vec3 trim : source_color = vec3(0.5);
uniform vec3 star = vec3(0.0);  // sticker: along the gun, up, size
uniform float bright[16];  // how bright each skin is on average, so new paint keeps the scratches and the shading
instance uniform float seen = 1.0;  // he and his gun fade in dots when the camera is right behind his head
instance uniform vec4 water = vec4(0.0, 1.0, 0.0, 1.0);  // which way is up for the water inside, and how full it is
uniform vec3 tank_mid = vec3(0.0);  // where the tank is
uniform vec3 tank_half = vec3(4.0);
varying vec3 flat_uv;
varying vec3 at;
varying vec3 out_way;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	clip.xy = floor(clip.xy / clip.w * grid * 0.5 + 0.5) / (grid * 0.5) * clip.w;
	POSITION = clip;
	flat_uv = vec3(UV * clip.w, clip.w);
	at = VERTEX;
	out_way = NORMAL;
}
float speck(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
float blot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x), mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
}
float is(float skin, float which) {
	return 1.0 - step(0.5, abs(skin - which));
}
void fragment() {
	ivec2 px = ivec2(FRAGCOORD.xy / 2.0) & ivec2(3);
	int turn = px.x ^ px.y;
	float level = float(((px.y >> 1) & 1) | (((turn >> 1) & 1) << 1) | ((px.y & 1) << 2) | ((turn & 1) << 3));
	if (!IN_SHADOW_PASS && (level + 0.5) / 16.0 > seen) { discard; }
	vec2 uv = mix(UV, flat_uv.xy / flat_uv.z, 0.35);
	vec3 c = texture(tex, uv).rgb;
	float skin = floor(clamp((1.0 - UV.y) * 8.0, 0.0, 7.99)) * 2.0 + step(0.5, UV.x);
	float light = clamp(dot(c, vec3(0.21, 0.72, 0.07)) / bright[int(skin + 0.5)], 0.25, 2.4);
	float side = step(0.6, abs(out_way.x));
	// big pixels on the gun itself, so the patterns look painted on
	vec2 q = floor(mix(at.zx, at.zy, side) * 110.0) / 110.0;
	float metal = is(skin, 0.0) + is(skin, 5.0) + is(skin, 6.0) + is(skin, 7.0) + is(skin, 10.0) + is(skin, 13.0);
	float wood = is(skin, 1.0) + is(skin, 2.0);
	float wet = is(skin, 4.0);
	float tape = is(skin, 9.0) + is(skin, 15.0) + is(skin, 11.0) * clean;
	float plastic = is(skin, 3.0) + is(skin, 8.0);

	// the water stays level while the gun turns, with a bright line on top, bubbles, and air above it
	vec3 in_tank = at - tank_mid;
	float half_high = dot(abs(water.xyz), tank_half);
	float deep = (water.w * 2.2 - 1.1) * half_high + 0.004 * sin(in_tank.z * 70.0 + TIME * 5.0) - dot(in_tank, water.xyz);
	float dry = wet * step(deep, 0.0);
	float line_ = wet * step(0.0, deep) * step(deep, 0.009);
	float bubble = wet * step(0.012, deep) * step(0.93, speck(floor(vec2(in_tank.z, dot(in_tank, water.xyz) - TIME * 0.05) * 85.0)));
	light = mix(light, 0.5 + 0.5 * light, wet);

	// worn: rust, and old water in the tank
	float spot = blot(q * 23.0);
	float rust = metal * step(0.66, spot);
	vec3 worn = mix(c, vec3(0.20, 0.075, 0.025) * light, 0.72 * rust);
	worn = mix(worn, tank * light, 0.45 * wet);

	// new paint
	vec2 line = step(fract(q * 26.0), vec2(0.24));
	vec2 d = abs(fract(q * 17.0 + vec2(0.0, 0.25)) - 0.5);
	vec4 shapes = vec4(step(0.52, spot), step(fract(q.x * 9.0 + q.y * 9.0), 0.30),
		max(line.x, line.y) * 0.55 + line.x * line.y * 0.45, 1.0 - step(0.07, abs(d.x + d.y - 0.36)));
	vec3 paint = mix(body, body2, clamp(dot(shapes, pattern), 0.0, 1.0)) * mix(1.0, light, 0.8);
	float chip = step(1.55, light) * (1.0 - clean);  // it came off where the metal is scratched
	vec3 painted = mix(c, mix(paint, c, chip), metal);
	painted = mix(painted, stock * light, wood);
	painted = mix(painted, tank * light, wet * 0.82);
	painted = mix(painted, wrap * light, tape);
	painted = mix(painted, trim * light, plastic);
	painted *= 0.84 * mix(1.0, 0.86 + 0.34 * smoothstep(0.2, 1.0, normalize(out_way).y * 0.5 + 0.5), pattern.w);  // gold shines softly on top
	c = mix(worn, painted, fresh);

	c = mix(c, vec3(0.30, 0.33, 0.33) * light, dry * 0.80);
	c = mix(c, vec3(0.80, 0.95, 1.0), line_ * 0.85 + bubble * 0.45);

	// a sticker with a white star
	vec2 s = (floor((at.zy - star.xy) * 150.0) + 0.5) / 150.0 / max(star.z, 0.001);
	float sticker = step(max(abs(s.x) * 0.72, abs(s.y)), 1.0) * step(0.002, star.z) * side * (1.0 - wet);
	float tip = abs(mod(atan(s.x, s.y + 0.0001) + 0.6283, 1.2566) - 0.6283) / 0.6283;
	vec3 flag = mix(vec3(0.09, 0.33, 0.72) * (0.8 + 0.2 * light), vec3(0.86, 0.88, 0.86), step(length(s), mix(0.92, 0.36, tip)));
	c = mix(c, flag, sticker);
	ALBEDO = c;
	EMISSION = c * (0.22 + (wet - dry) * fresh * (0.06 + 0.14 * clean));
	ROUGHNESS = 1.0;
}
