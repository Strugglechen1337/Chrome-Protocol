shader_type spatial;
// Gegner hervorheben: leuchtender Rand um die Figur, hinter Wänden weiterhin verdeckt.
// In der Nähe nur eine feine Kante, damit Panzerung und Farben zu sehen sind; in der Ferne leuchtet mehr Fläche.
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(1.0, 0.16, 0.08, 1.0);

void fragment() {
	float far = smoothstep(4.0, 26.0, -VERTEX.z);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), mix(4.2, 1.5, far));
	ALBEDO = tint.rgb * (mix(0.015, 0.3, far) + rim * mix(1.7, 2.7, far)) * (0.9 + 0.1 * sin(TIME * 4.0));
}
