shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Small animals. The alpha of each corner says what it belongs to: 1 body, 0.8 and 0.6 legs, 0.4 wings, 0.2 head.
// INSTANCE_CUSTOM: x: where it is in its step, 0 to 1, plus 1 for every fifteenth it runs instead of walks.
// y: how far a foot goes to the front and to the back, in metres. z: how far the head is down. w: how far the wings are out.
#include "tiles.gdshaderinc"
uniform float hip = 0.3;
uniform vec2 neck = vec2(0.3, 0.2);  // height and how far forward the head turns
uniform bool four = false;  // four legs or two
varying flat float kind;
varying float shade;
void vertex() {
	kind = UV2.x;
	float a = COLOR.a;
	vec4 go = INSTANCE_CUSTOM;
	float at = fract(go.x);
	float runs = clamp(floor(go.x) / 15.0, 0.0, 1.0);
	float much = clamp(go.y / (hip * 0.35 + 0.001), 0.0, 1.0);  // 0 when it stands
	float bob = hip * mix(0.05, 0.16, runs) * much * sin(at * TAU * 2.0);
	if (a > 0.5 && a < 0.9) {
		// Every leg stands on the ground and goes back as fast as the animal goes ahead, then it is lifted and brought to the front.
		float off = a > 0.7 ? 0.0 : 0.5;
		if (four) {
			float back = VERTEX.z < 0.0 ? 0.0 : 0.25;
			float side = VERTEX.x < 0.0 ? 0.0 : 0.5;
			off = mix(fract(back + side), off, step(0.35, runs));  // walking one after the other, running in pairs
		}
		float stands = mix(0.62, 0.32, runs);
		float u = fract(at + off);
		float s = clamp((u - stands) / (1.0 - stands), 0.0, 1.0);
		float foot = u < stands ? go.y * (1.0 - 2.0 * u / stands) : go.y * (2.0 * s * s * (3.0 - 2.0 * s) - 1.0);
		float lift = sin(s * PI) * hip * mix(0.22, 0.42, runs) * much;
		float t = clamp((hip - VERTEX.y) / hip, 0.0, 1.0);
		float knee = t * (1.0 - t) * 4.0;
		bool front = VERTEX.z > 0.0 && four;
		VERTEX.z += foot * t + knee * lift * (front ? 0.9 : -0.9);
		VERTEX.y += lift * t * t + bob * (1.0 - t);
	} else {
		if (a > 0.3 && a < 0.5) {  // wings
			float lift = sin(at * TAU) * go.w;
			float wide = abs(VERTEX.x);
			VERTEX.y += lift * wide;
			VERTEX.x *= mix(0.25, 1.0, clamp(go.w * 1.4, 0.0, 1.0));
		} else if (a < 0.3) {  // the head pecks or grazes, and nods with every step
			vec2 p = vec2(VERTEX.z, VERTEX.y) - neck.yx;
			float nod = go.z + sin(at * TAU * 2.0 + 0.8) * 0.10 * much;
			float s = sin(nod);
			float c = cos(nod);
			p = vec2(p.x * c + p.y * s, p.y * c - p.x * s);
			VERTEX.z = p.x + neck.y + (four ? 0.0 : sin(at * TAU * 2.0) * hip * 0.16 * much);
			VERTEX.y = p.y + neck.x;
		}
		if (go.y > 0.0) {
			VERTEX.y += bob + VERTEX.z * sin(at * TAU * 2.0 + 1.2) * mix(0.02, 0.16, runs) * much;  // the back goes up and down
			VERTEX.x += sin(at * TAU) * hip * 0.05 * much;
		}
	}
	shade = cloud_shade((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
}
void fragment() {
	ALBEDO = lit(pick(UV, floor(kind + 0.5)).rgb, COLOR.rgb) * shade;
	ROUGHNESS = 1.0;
}
