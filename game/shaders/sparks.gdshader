shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// One firework. Every spark is one card; where it is follows from the time, so nothing has to be moved.
// INSTANCE_CUSTOM: its direction and how long it lasts. COLOR.r: which copy in the tail, COLOR.g: how far it flies.
uniform float age = 0.0;
uniform float wide = 24.0;
uniform float lasts = 4.2;
uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.2);
varying float left;
varying float heart;
varying float tail;
vec3 spot(vec3 way, float t) {
	return way * wide * (1.0 - exp(-1.9 * t)) - vec3(0.0, 1.15 * t * t, 0.0);
}
void vertex() {
	tail = COLOR.r;
	vec3 way = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0) * COLOR.g;
	float t = max(age - tail * 0.42, 0.0);
	vec3 here = MODEL_MATRIX[3].xyz + spot(way, t);
	vec3 then = MODEL_MATRIX[3].xyz + spot(way, t + 0.09);
	left = clamp(1.0 - age / (lasts * (0.72 + 0.28 * INSTANCE_CUSTOM.a)), 0.0, 1.0);
	vec3 a = (VIEW_MATRIX * vec4(here, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(then, 1.0)).xyz;
	vec2 along = b.xy - a.xy;
	along = length(along) > 0.001 ? normalize(along) : vec2(0.0, 1.0);
	float size = wide * 0.026 * (1.0 - tail * 0.72) * smoothstep(0.0, 0.22, left) * step(0.001, age);
	size = max(size, -a.z * 0.0016 * step(0.02, left));  // far away it never gets smaller than a big pixel
	vec2 p = VERTEX.xy * size;
	p = along * p.y * 1.7 + vec2(-along.y, along.x) * p.x;
	POSITION = PROJECTION_MATRIX * vec4(a + vec3(p, 0.0), 1.0);
	heart = INSTANCE_CUSTOM.a;
}
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float d = q.x + q.y;
	if (d > 1.0) {
		discard;
	}
	vec3 c = mix(tint, vec3(1.0, 0.97, 0.86), (1.0 - tail) * smoothstep(0.75, 0.1, d) * 0.85);
	ALBEDO = c * (1.0 + 0.9 * (1.0 - tail) * left);
	ALPHA = smoothstep(0.0, 0.35, left) * (1.0 - tail * 0.65);
}
