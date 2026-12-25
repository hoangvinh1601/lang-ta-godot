shader_type spatial;
// One throw of paper (scripts/render/burst.gd): INSTANCE_CUSTOM is the way a piece is thrown, and what makes it unlike the others.
render_mode unshaded, cull_disabled, fog_disabled;
uniform float age = 9.0;
uniform bool full = false; // the PC build's renderer wants light, the browser's the colour as shown
void vertex() {
	vec4 way = INSTANCE_CUSTOM; float t = age, s = way.w * 6.28, k = (1.0 - exp(-1.7 * t)) / 1.7, w = s + t * (5.0 + 5.0 * way.w); vec3 q = VERTEX * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(2.7, 3.2, t));
	q.yz = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * q.yz; q.xz = mat2(vec2(cos(s), sin(s)), vec2(-sin(s), cos(s))) * q.xz; COLOR.rgb *= 0.82 + 0.18 * abs(cos(w));
	VERTEX = q + way.xyz * k + vec3(sin(t * 3.0 + s) * 0.14, -1.45 * t * t * 0.5 - 0.35 * t, 0.0);
}
void fragment() { ALBEDO = full ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb; }
