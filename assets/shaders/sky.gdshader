shader_type sky;
// The web build's painted sky: warm at the horizon, clear blue above.
uniform bool full = false; // the PC build's renderer wants light, the browser's the colour as shown
void sky() {
	float h = EYEDIR.y; vec3 c = mix(mix(vec3(0.99, 0.9, 0.74), vec3(0.62, 0.86, 1.0), smoothstep(0.0, 0.25, h)), vec3(0.32, 0.66, 0.98), smoothstep(0.25, 0.9, h));
	COLOR = full ? pow((c + 0.055) / 1.055, vec3(2.4)) : c;
}
