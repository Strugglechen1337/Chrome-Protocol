shader_type spatial;
// Phantom-Kern: Die Figur ist bis auf einen flirrenden Rand durchsichtig
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float band = 0.6 + 0.4 * sin(UV.y * 60.0 - TIME * 7.0);
	ALBEDO = vec3(0.45, 0.3, 0.9) * rim * band * 0.32;
}
