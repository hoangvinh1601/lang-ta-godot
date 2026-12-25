shader_type spatial;
// Everything that flies: swallows, egrets, butterflies. The further from the body (x), the wider a point beats.
render_mode unshaded, cull_disabled, fog_disabled;
uniform float pace = 14.0;
uniform float wide = 0.6;
uniform float glide = 0.0; // 1: a few beats, then a glide with the wings a little up
uniform bool full = false; // the PC build's renderer wants light, the browser's the colour as shown
void vertex() { float i = float(INSTANCE_ID); float beat = sin(TIME * pace + i * 1.7) * mix(1.0, smoothstep(-0.6, 0.4, sin(TIME * 0.7 + i * 0.4)), glide); VERTEX.y += abs(VERTEX.x) * (0.12 * glide + beat * wide); }
void fragment() { ALBEDO = full ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb; }
