shader_type sky;
// The sky: far clouds on the horizon, big ones that drift over you and slowly change shape, thin ones above, and the sun.
uniform vec3 top : source_color = vec3(0.16, 0.36, 0.62);
uniform vec3 middle : source_color = vec3(0.46, 0.68, 0.80);
uniform vec3 horizon : source_color = vec3(0.93, 0.80, 0.60);
uniform vec3 ground : source_color = vec3(0.50, 0.38, 0.27);
uniform sampler2D clouds : filter_nearest, repeat_enable;
uniform sampler2D drift : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec4 bolt = vec4(0.0);  // where lightning lights up the clouds, and how bright
const vec2 WIND = vec2(0.0042, 0.0023);

float cover(vec2 p) {
	// big banks with puffy edges. The layers move at different speeds, so the shapes keep changing
	return textureLod(drift, p * 0.62 + WIND * clock * 0.55, 0.0).r * 0.74 + textureLod(drift, p * 0.95 + WIND * clock * 1.5, 0.0).g * 0.18
		+ textureLod(drift, p * 2.6 + WIND * clock * 2.3, 0.0).g * 0.08;
}

vec2 dome(vec3 way, float round_) {
	// lays the clouds on a bowl instead of a flat ceiling: they keep their shape right above you and near the ground
	return way.xz / (way.y + round_);
}

void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(horizon, middle, smoothstep(-0.02, 0.22, h));
	c = mix(c, top, smoothstep(0.12, 0.85, h));
	if (AT_CUBEMAP_PASS) {
		COLOR = (h < 0.0 ? ground : c) * tint;
	} else {
		vec3 sun = LIGHT0_DIRECTION;
		float near = max(dot(EYEDIR, sun), 0.0);
		c += vec3(1.0, 0.72, 0.40) * (pow(near, 7.0) * 0.20 + pow(near, 90.0) * 0.55);  // warm air round the sun
		float block = 0.0;  // how much cloud hides the sun
		if (h > 0.0) {
			// thin high clouds, pulled long by the wind
			vec2 q = floor(dome(EYEDIR, 0.5) * 240.0) / 170.0;
			float thin = textureLod(drift, vec2(q.x * 0.045 + q.y * 0.02, q.y * 0.22) + WIND * clock * 0.12, 0.0).r;
			thin = floor(smoothstep(0.58, 0.95, thin) * 4.0 + 0.5) / 4.0;
			c = mix(c, vec3(1.0, 0.97, 0.92), thin * 0.34 * smoothstep(0.08, 0.35, h));
			// the far bank of clouds above the cliffs
			if (h > 0.02 && h < 0.40) {
				vec4 puff = textureLod(clouds, vec2(atan(EYEDIR.x, EYEDIR.z) / TAU * 2.0 + clock * 0.00035, 1.0 - (h - 0.02) / 0.38), 0.0);
				vec3 bank = mix(vec3(0.70, 0.66, 0.66), vec3(1.0, 0.94, 0.82), puff.r);
				c = mix(c, bank, puff.a * 0.75 * smoothstep(0.03, 0.12, h) * smoothstep(0.40, 0.26, h));
			}
			// the big clouds that pass over
			vec2 p = floor(dome(EYEDIR, 0.62) * 190.0) / 500.0;
			float thick = cover(p);
			float edge = 0.615;
			float body = smoothstep(edge, edge + 0.035, thick);
			if (body > 0.0) {
				vec2 to_sun = normalize(sun.xz) * 0.022;
				float bright = clamp(0.66 + (thick - cover(p + to_sun)) * 8.0 - (thick - edge) * 2.6, 0.0, 1.0);
				bright = floor(bright * 5.0 + 0.5) / 5.0;
				vec3 puffy = mix(vec3(0.33, 0.39, 0.53), vec3(0.98, 0.90, 0.78), bright);
				puffy += vec3(1.0, 0.75, 0.45) * pow(near, 12.0) * 0.25 * (1.0 - body * 0.5);
				float see = floor(body * 3.0 + 0.5) / 3.0 * 0.94 * smoothstep(0.05, 0.22, h);
				c = mix(c, puffy, see);
				block = see;
			}
			float disc = smoothstep(0.99885, 0.99905, near);
			c = mix(c, vec3(3.2, 2.7, 1.8), disc * (1.0 - block * 0.9));
		}
		if (bolt.w > 0.0) {
			c += (c * 0.5 + vec3(0.10, 0.12, 0.17)) * bolt.w * (0.3 + 1.6 * pow(max(dot(EYEDIR, bolt.xyz), 0.0), 9.0));
		}
		COLOR = c * tint;
	}
}
