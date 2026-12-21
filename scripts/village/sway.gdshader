// Grass, flowers and rice that move in the wind: the top of each blade swings, the base stays put.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.12;
uniform float height = 1.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = clamp(VERTEX.y / height, 0.0, 1.0);
	k *= k;
	VERTEX.x += sin(TIME * 1.6 + w.x * 0.35 + w.z * 0.21) * sway * k;
	VERTEX.z += cos(TIME * 1.2 + w.z * 0.31) * sway * 0.6 * k;
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.45) discard;
	ALBEDO = c.rgb * tint.rgb;
	ROUGHNESS = 0.95;
}
