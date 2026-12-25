shader_type sky;
#include "res://assets/shaders/palette.gdshaderinc"
// The web build's painted sky: pale at the horizon, clear blue above.
uniform bool full = false; // the PC build's renderer wants light, the browser's the colour as shown
void sky() {
	float h = EYEDIR.y; vec3 c = mix(mix(SKY_LOW, SKY_MID, smoothstep(0.0, 0.25, h)), SKY_TOP, smoothstep(0.25, 0.9, h));
	COLOR = full ? pow((c + 0.055) / 1.055, vec3(2.4)) : c;
}
