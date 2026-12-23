shader_type spatial;
// The village's one surface in the browser build: painted clay, one soft sun, the sky's light, a light rim on the edges.
// It does its own light, the same sums as the web build, so a weak graphics card has little to do: the shadows of things
// that stand still come from a picture drawn once every few steps (scripts/village/shade.gd), not again every frame.
// COLOR.a: how far the wind moves it.
render_mode unshaded, fog_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform float rim = 1.0;
uniform vec4 tint : source_color = vec4(0.0); // one colour for all of it, in place of the points' own
uniform bool alive = false;                   // people and animals: no wind
uniform float shadows = 1.0;
uniform sampler2D shade : filter_nearest, repeat_disable;
varying vec3 paint;
varying vec3 world;
varying vec3 facing;

void vertex() {
	if (!alive) VERTEX = moved(VERTEX, COLOR.a, TIME);
	paint = tint.a > 0.0 ? tint.rgb : pow(COLOR.rgb, vec3(2.2));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float lit(vec2 at, float z) { return (depth_of(texelFetch(shade, ivec2(at), 0)) + 0.0006 > z) ? 1.0 : 0.0; }

void fragment() {
	vec3 n = normalize(facing);
	float sun = max(dot(n, SUN), 0.0);
	if (shadows > 0.0 && sun > 0.0) {
		vec4 p = vec4(world + n * 0.05, 1.0);
		vec3 q = vec3(dot(shade_x, p), dot(shade_y, p), dot(shade_z, p));
		vec2 edge = abs(q.xy - 0.5);
		if (max(edge.x, edge.y) < 0.49) {
			vec2 size = vec2(textureSize(shade, 0)), at = q.xy * size - 0.5, f = fract(at);
			float s = 0.0; // sixteen points round it, softened by where it lies between them
			for (int i = -1; i <= 2; i++) for (int k = -1; k <= 2; k++) {
				float w = ((i == -1) ? 1.0 - f.x : ((i == 2) ? f.x : 1.0)) * ((k == -1) ? 1.0 - f.y : ((k == 2) ? f.y : 1.0));
				s += w * lit(floor(at) + vec2(float(i), float(k)), q.z);
			}
			sun *= mix(1.0, s / 9.0, shadows * smoothstep(0.49, 0.44, max(edge.x, edge.y)));
		}
	}
	vec3 light = mix(GROUND, SKY, n.y * 0.5 + 0.5) + SUNLIGHT * sun;
	float turn = 1.0 - max(dot(n, normalize(CAMERA_POSITION_WORLD - world)), 0.0);
	vec3 c = paint * (light + rim * (0.05 + 0.2 * turn * turn * turn));
	ALBEDO = screen(mix(c, HAZE, clamp((-VERTEX.z - 55.0) / 95.0, 0.0, 1.0)));
}
