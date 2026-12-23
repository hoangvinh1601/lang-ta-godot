shader_type spatial;
// Draws how far each thing is from the sun, for the shade picture (scripts/village/shade.gd).
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://assets/shaders/clay.gdshaderinc"
uniform float slim = 0.0; // a light plant casts for the full one too: a hair slimmer, so it never spots it
varying float far;
void vertex() {
	VERTEX = moved(VERTEX - NORMAL * slim, COLOR.a, 0.0);
	far = dot(shade_z, vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0));
}
void fragment() { ALBEDO = depth_colour(clamp(far, 0.0, 0.999)); }
