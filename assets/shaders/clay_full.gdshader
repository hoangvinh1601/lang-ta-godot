shader_type spatial;
// The same clay for the PC build: lit by the engine, with its real sun shadows, soft corners and bounced light.
render_mode diffuse_lambert, specular_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform float rim = 1.0;
uniform vec4 tint = vec4(0.0);                 // one colour for all of it, in place of the points' own; as written, like theirs
uniform bool alive = false;                   // people and animals: no wind
varying vec3 paint;
void vertex() { if (!alive) VERTEX = moved(VERTEX, COLOR.a, TIME); paint = pow(tint.a > 0.0 ? tint.rgb : COLOR.rgb, vec3(2.2)); }
void fragment() {
	ALBEDO = paint; ROUGHNESS = 0.9;
	float turn = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	EMISSION = paint * rim * (0.03 + 0.18 * turn * turn * turn);
}
