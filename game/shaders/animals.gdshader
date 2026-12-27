shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Small animals. The alpha of each corner says what it belongs to: 1 body, 0.8 and 0.6 legs, 0.4 wings, 0.2 head.
// INSTANCE_CUSTOM: where it is in its step, how wide it steps, how far the head is down, how far the wings are out.
#include "tiles.gdshaderinc"
uniform float hip = 0.3;
uniform vec2 neck = vec2(0.3, 0.2);  // height and how far forward the head turns
varying flat float kind;
varying float shade;
void vertex() {
	kind = UV2.x;
	float a = COLOR.a;
	vec4 go = INSTANCE_CUSTOM;
	if (a > 0.5 && a < 0.9) {  // legs, the two pairs take turns
		float swing = sin(go.x + (a > 0.7 ? 0.0 : PI)) * go.y;
		float down = max(hip - VERTEX.y, 0.0);
		VERTEX.z += sin(swing) * down;
		VERTEX.y += (1.0 - cos(swing)) * down;
	} else if (a > 0.3 && a < 0.5) {  // wings
		float lift = sin(go.x) * go.w;
		float wide = abs(VERTEX.x);
		VERTEX.y += lift * wide;
		VERTEX.x *= mix(0.25, 1.0, clamp(go.w * 1.4, 0.0, 1.0));
	} else if (a < 0.3) {  // the head pecks or grazes
		vec2 p = vec2(VERTEX.z, VERTEX.y) - neck.yx;
		float s = sin(go.z);
		float c = cos(go.z);
		p = vec2(p.x * c + p.y * s, p.y * c - p.x * s);
		VERTEX.z = p.x + neck.y;
		VERTEX.y = p.y + neck.x;
	}
	shade = cloud_shade((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
}
void fragment() {
	ALBEDO = lit(pick(UV, floor(kind + 0.5)).rgb, COLOR.rgb) * shade;
	ROUGHNESS = 1.0;
}
