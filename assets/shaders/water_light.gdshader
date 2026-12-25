shader_type spatial;
// River and ponds in the browser build: two drifting patterns of ripples with a white glint on their crests, from plain
// sums, no light and no picture to look up. The PC build has water.gdshader.
render_mode unshaded, fog_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform vec2 flow = vec2(0.0);
varying vec2 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = at * 0.55 - flow * TIME;
	float a = noise(p + TIME * vec2(0.35, 0.25)), b = noise(p * 1.7 - TIME * vec2(0.4, -0.3) + 7.1);
	float gap = abs(a - b), line = 1.0 - smoothstep(0.02, 0.02 + 1.5 * fwidth(a - b), gap); // where the two patterns meet: a thin bright ripple, its edge as sharp as the screen
	vec3 c = RIVER * (0.97 + 0.06 * a) + line * 0.2 * smoothstep(60.0, 15.0, -VERTEX.z);
	ALBEDO = mix(c, screen(HAZE), smoothstep(HAZE_FROM, HAZE_TO, -VERTEX.z));
}
