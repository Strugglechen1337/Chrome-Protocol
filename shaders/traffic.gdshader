shader_type spatial;
// Fliegender Verkehr: Jedes Fahrzeug zieht im Shader seine Bahn, der Prozessor rechnet nichts
render_mode unshaded, shadows_disabled;

uniform float span = 240.0;
varying float fade;

void vertex() {
	float at = mod(INSTANCE_CUSTOM.x * span + TIME * INSTANCE_CUSTOM.y, span) - span * 0.5;
	fade = smoothstep(span * 0.5, span * 0.4, abs(at));
	VERTEX.xy *= fade;
	VERTEX.y += sin(TIME * 0.7 + INSTANCE_CUSTOM.x * 40.0) * 0.35;
	VERTEX.z += at;
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * INSTANCE_CUSTOM.zzz, 0.4);
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a * 6.0 * fade;
}
