shader_type spatial;
// The egrets over the village (scripts/village/drift.gd): a few beats of the wings, then a glide.
render_mode unshaded, cull_disabled, fog_disabled;
uniform bool full = false;
void vertex() { float i = float(INSTANCE_ID); float beat = sin(TIME * 7.0 + i * 1.3) * smoothstep(-0.6, 0.4, sin(TIME * 0.7 + i * 0.4)); VERTEX.y += abs(VERTEX.x) * (0.12 + beat * 0.5); }
void fragment() { ALBEDO = full ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb; }
