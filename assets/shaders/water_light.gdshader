shader_type spatial;
// River and ponds in the browser build: two drifting patterns of ripples with a white glint on their crests, from plain
// sums, no light and no picture to look up. The PC build has water.gdshader.
render_mode unshaded, fog_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform vec2 flow = vec2(0.0);
uniform vec3 shallow = vec3(0.36, 0.78, 0.93);
uniform vec3 deep = vec3(0.17, 0.64, 0.86);
varying vec2 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = at * 0.9 - flow * TIME;
	float a = noise(p + TIME * vec2(0.35, 0.25)), b = noise(p * 1.7 - TIME * vec2(0.4, -0.3) + 7.1);
	float line = 1.0 - smoothstep(0.0, 0.05, abs(a - b)); // where the two patterns meet: a thin bright ripple
	vec3 c = mix(deep, shallow, 0.2 + 0.5 * a) + line * 0.13 * smoothstep(60.0, 15.0, -VERTEX.z);
	ALBEDO = mix(c, screen(HAZE), clamp((-VERTEX.z - 55.0) / 95.0, 0.0, 1.0));
}
