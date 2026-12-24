shader_type spatial;
// The village's one surface in the browser build: painted clay, one soft sun, the sky's light, a light rim on the edges.
// It does its own light, the same sums as the web build, so a weak graphics card has little to do: the shadows of things
// that stand still come from a picture drawn once every few steps (scripts/village/shade.gd), not again every frame.
render_mode unshaded, fog_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform float rim = 1.0;
uniform vec4 tint = vec4(0.0);                 // one colour for all of it, in place of the points' own; as written, like theirs
uniform bool alive = false;                   // people and animals: no wind
uniform float shadows = 1.0;
uniform sampler2D shade : filter_nearest, repeat_disable;
varying vec3 paint;
varying vec3 world;
varying vec3 facing;
varying vec3 q; // where it lies in the shade picture, and how far from the sun

void vertex() {
	paint = pow(tint.a > 0.0 ? tint.rgb : COLOR.rgb, vec3(2.2));
	if (!alive) { vec4 w = trodden(moved(VERTEX, COLOR.a, TIME), COLOR.a, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, TIME); VERTEX = w.xyz; paint *= w.w; }
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec4 p = vec4(world + normalize(facing) * 0.05, 1.0); q = vec3(dot(shade_x, p), dot(shade_y, p), dot(shade_z, p));
}

float lit(vec2 at, float z) { return (depth_of(texelFetch(shade, ivec2(at), 0)) + 0.0006 > z) ? 1.0 : 0.0; }

void fragment() {
	vec3 n = normalize(facing);
	float sun = max(dot(n, SUN), 0.0);
	if (shadows > 0.0 && sun > 0.0) {
		vec2 edge = abs(q.xy - 0.5);
		if (max(edge.x, edge.y) < 0.49) {
			vec2 size = vec2(textureSize(shade, 0)), at = q.xy * size, f = fract(at);
			vec2 o = floor(at); vec3 across = vec3(1.0 - f.x, 1.0, f.x), down = vec3(1.0 - f.y, 1.0, f.y); float s = 0.0; // nine points round it, softened by where it lies between them
			for (int i = 0; i < 3; i++) s += down[i] * dot(across, vec3(lit(o + vec2(-1.0, float(i) - 1.0), q.z), lit(o + vec2(0.0, float(i) - 1.0), q.z), lit(o + vec2(1.0, float(i) - 1.0), q.z)));
			sun *= mix(1.0, s / 4.0, shadows * smoothstep(0.49, 0.44, max(edge.x, edge.y)));
		}
	}
	vec3 light = mix(GROUND, SKY, n.y * 0.5 + 0.5) + SUNLIGHT * sun;
	float turn = 1.0 - max(dot(n, normalize(CAMERA_POSITION_WORLD - world)), 0.0);
	vec3 c = paint * (light + rim * (0.05 + 0.2 * turn * turn * turn));
	ALBEDO = screen(mix(c, HAZE, clamp((-VERTEX.z - 55.0) / 95.0, 0.0, 1.0)));
}
