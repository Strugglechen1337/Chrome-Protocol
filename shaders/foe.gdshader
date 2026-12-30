shader_type spatial;
// Gegner hervorheben: leuchtender Rand um die Figur, hinter Wänden weiterhin verdeckt
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(1.0, 0.16, 0.08, 1.0);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tint.rgb * (0.16 + rim * 2.6) * (0.88 + 0.12 * sin(TIME * 4.0));
}
