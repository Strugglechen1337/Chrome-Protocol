shader_type spatial;
// Dampf aus Gullys und Schächten: Schwaden steigen, wachsen und verwehen
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.7, 0.9, 1.0);
varying float life;
varying float turn;

void vertex() {
	life = fract(INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.y);
	turn = INSTANCE_CUSTOM.x * 30.0 + life * 1.4;
	float size = mix(0.7, 3.0, sqrt(life));
	vec3 at = MODEL_MATRIX[3].xyz + vec3(INSTANCE_CUSTOM.z * life * 1.8 + sin(TIME * 0.5 + turn) * 0.2, life * 4.6, INSTANCE_CUSTOM.w * life * 1.8);
	vec3 centre = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(centre + vec3(VERTEX.xy * size, 0.0), 1.0);
	// Direkt vor dem Auge ausblenden
	life = mix(1.0, life, smoothstep(1.0, 4.0, -centre.z));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float lump = 0.75 + 0.25 * sin(p.x * 5.0 + turn) * sin(p.y * 6.0 - turn * 1.3);
	float soft = smoothstep(1.0, 0.1, length(p)) * lump;
	ALBEDO = tint.rgb;
	ALPHA = soft * smoothstep(0.0, 0.12, life) * (1.0 - life) * 0.2;
}
