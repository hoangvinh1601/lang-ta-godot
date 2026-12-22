shader_type spatial;
// Pond and river water for the low-poly village: two drifting ripple patterns tilt the surface, the edge of each
// ripple catches the sun as a white glint, and the colour deepens from shallow teal to blue looking down into it.
// Plain maths only (no textures), so it runs the same in the browser build and on PCs.
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 shallow : source_color = vec3(0.42, 0.78, 0.86);
uniform vec3 deep : source_color = vec3(0.20, 0.52, 0.80);
uniform float scale = 0.55;
uniform float speed = 0.6;
uniform vec2 flow = vec2(0.0, 0.0); // the river runs; the pond only ripples

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float ripples(vec2 p) { return noise(p) * 0.6 + noise(p * 2.3 + 7.1) * 0.4; }

varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz * scale + flow * TIME;
	vec2 a = p + vec2(TIME * speed, TIME * speed * 0.7), b = p * 1.3 - vec2(TIME * speed * 0.8, -TIME * speed * 0.5);
	float h = ripples(a) + ripples(b);
	float e = 0.05;
	float hx = ripples(a + vec2(e, 0)) + ripples(b + vec2(e, 0)), hz = ripples(a + vec2(0, e)) + ripples(b + vec2(0, e));
	vec3 n = normalize(vec3((h - hx) / e * 0.08, 1.0, (h - hz) / e * 0.08));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float glint = smoothstep(1.55, 1.75, h); // the crest of each ripple: a white highlight
	ALBEDO = mix(deep, shallow, 0.45 + 0.35 * h - 0.3) + vec3(glint * 0.55) + vec3(0.9, 0.95, 1.0) * fres * 0.2;
	ROUGHNESS = 0.6; SPECULAR = 0.0; // no sky mirror: on PCs it greyed the water; the glints carry the sparkle METALLIC = 0.0;
}
