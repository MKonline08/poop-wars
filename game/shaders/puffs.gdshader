shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// Puffs, stink, rings, drops: small pictures that always look at the camera.
// INSTANCE_CUSTOM: which picture, how far it is turned, how much of it is left (thin parts go first), 1 for streaks along their own y.
uniform sampler2D pictures : source_color, filter_nearest, repeat_disable;
varying flat float left;
varying flat vec2 cell;
varying flat vec4 paint;
varying flat float close;
void vertex() {
	vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 p = VERTEX.xy;
	if (INSTANCE_CUSTOM.a > 0.5) {
		vec3 along = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xyz;
		vec3 across = normalize(cross(along, mid) + vec3(0.00001)) * size;
		VERTEX = mid + across * p.x + along * p.y;
	} else {
		float s = sin(INSTANCE_CUSTOM.g);
		float c = cos(INSTANCE_CUSTOM.g);
		// a little to the front, so the ground does not cut it in half
		VERTEX = mid + vec3(p.x * c - p.y * s, p.x * s + p.y * c, 0.0) * size - normalize(mid) * min(size * 0.4, 0.5);
	}
	close = smoothstep(0.5, 1.7, -mid.z);  // never a wall of dust right in his face
	left = INSTANCE_CUSTOM.b;
	cell = vec2(mod(INSTANCE_CUSTOM.r, 4.0), floor(INSTANCE_CUSTOM.r / 4.0));
	paint = COLOR;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 t = textureLod(pictures, (cell + clamp(UV, 0.01, 0.99)) / vec2(4.0, 2.0), 0.0);
	if (t.a < 1.02 - left) {
		discard;
	}
	ALBEDO = t.rgb * pow(paint.rgb, vec3(2.2)) * 1.15;
	ALPHA = paint.a * close;
}
