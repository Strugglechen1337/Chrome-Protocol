shader_type spatial;
// Power-Up als Hologramm: immer zur Kamera gedreht, wabert, flimmert und glüht
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D icon : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = (UV - 0.5) * (1.0 + 0.035 * sin(TIME * 3.2)) + 0.5;
	uv.x += sin(uv.y * 13.0 + TIME * 4.0) * 0.014;
	uv.y += sin(uv.x * 11.0 + TIME * 3.1) * 0.010;
	vec4 t = texture(icon, uv);
	float halo = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		halo += texture(icon, uv + vec2(cos(a), sin(a)) * 0.045).a;
	}
	halo /= 8.0;
	float scan = 0.86 + 0.14 * sin(UV.y * 90.0 - TIME * 9.0);
	float round_glow = smoothstep(0.5, 0.05, length(UV - 0.5)) * 0.22;
	// Die hellen Stellen des Bildes bleiben fast weiß, der Rest trägt die Farbe
	ALBEDO = mix(tint.rgb * 1.35, vec3(1.25), smoothstep(0.75, 1.0, t.r) * t.a) * scan;
	ALPHA = clamp(max(t.a * 0.96, halo * 0.55) + round_glow, 0.0, 1.0);
}
