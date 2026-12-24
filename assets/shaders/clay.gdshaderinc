// What the clay shaders share: the wind and the light.
const vec3 SUN = vec3(0.4867, 0.8111, 0.3244);            // towards the sun
// linear light, divided by pi as three.js does: the web build's sky 2.15, ground and sun 2.0
const vec3 SKY = vec3(0.6844, 0.6191, 0.5205), GROUND = vec3(0.5205, 0.4270, 0.2275), SUNLIGHT = vec3(0.6366, 0.5137, 0.3514);
const vec3 HAZE = vec3(0.8796, 0.8228, 0.6308);
uniform vec4 shade_x; uniform vec4 shade_y; uniform vec4 shade_z; // a place in the world -> its place in the shade picture

// COLOR.a: how far the wind moves it (0 to 0.49), and from a half on the same for what is low and soft (tools/export-world.mjs).
vec3 moved(vec3 v, float a, float t) { return v + (a < 0.5 ? a : a - 0.5) * 2.04 * 0.17 * vec3(sin(t * 1.5 + v.x * 0.31 + v.z * 0.17), 0.0, cos(t * 1.2 + v.z * 0.29)); }

// Your feet and what you bump into (scripts/village/moments.gd): what is low and soft goes flat, a thing you walked into rocks.
uniform vec4 feet[25]; // x, z, height of the ground, how flat
uniform int steps = 0;
uniform vec4 knock = vec4(0.0); // x, z, how wide, how far
vec4 trodden(vec3 v, float a, vec3 here, float t) { // where the point goes; w: how much darker
	float dark = 1.0;
	if (knock.w > 0.0 && distance(here.xz, knock.xy) < knock.z) v.xz += knock.w * 0.07 * min(v.y, 3.0) * vec2(sin(t * 31.0), cos(t * 27.0));
	if (steps > 0 && a >= 0.5 && distance(here.xz, feet[0].xy) < 14.0) for (int i = 0; i < steps; i++) {
		vec4 f = feet[i]; vec2 d = here.xz - f.xy; float k = f.w * smoothstep(0.62, 0.3, length(d)) * step(f.z, v.y);
		v.y = mix(v.y, f.z + 0.03, k * 0.86); v.xz += normalize(d + 1e-4) * k * 0.16; dark *= 1.0 - 0.3 * k;
	}
	return vec4(v, dark);
}

// A depth from 0 to 1 in two eight-bit colours: which of 32 steps, and how far into it. Being a shade off in the first does not matter.
vec3 depth_colour(float d) { return vec3(d, fract(d * 32.0), 0.0); }
float depth_of(vec4 c) { return (floor(c.r * 32.0 - c.g + 0.5) + c.g) / 32.0; }

// The browser's renderer shows a colour as it is given, so the light's sums end with this.
vec3 screen(vec3 c) { return max(1.055 * pow(c, vec3(0.4166667)) - 0.055, vec3(0.0)); }
