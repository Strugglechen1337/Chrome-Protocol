shader_type spatial;
// Suchscheinwerfer über der Stadt, schwenkt im Shader
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform float phase = 0.0;

void vertex() {
	float a = 0.42 * sin(TIME * 0.21 + phase);
	float b = 0.36 * cos(TIME * 0.17 + phase * 1.7);
	mat3 rx = mat3(vec3(1, 0, 0), vec3(0, cos(a), sin(a)), vec3(0, -sin(a), cos(a)));
	mat3 rz = mat3(vec3(cos(b), sin(b), 0), vec3(-sin(b), cos(b), 0), vec3(0, 0, 1));
	VERTEX = rx * rz * VERTEX;
	NORMAL = rx * rz * NORMAL;
}

void fragment() {
	float core = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint.rgb * core * pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.6) * 0.2;
}
