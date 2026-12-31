shader_type spatial;
// Riesiges Werbehologramm: Randlicht, wandernde Zeilen und gelegentliche Bildfehler
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.0, 0.9, 1.0, 1.0);
uniform float power = 1.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float slip = step(0.965, fract(sin(floor(TIME * 9.0) * 12.9898) * 43758.5453));
	VERTEX.x += slip * sin(floor(world.y * 1.5) * 7.0) * 0.05;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
	float line = 0.62 + 0.38 * sin(world.y * 14.0 - TIME * 3.0);
	float sweep = smoothstep(0.93, 1.0, sin(world.y * 0.32 - TIME * 1.1));
	ALBEDO = tint.rgb * (0.14 + rim * 0.95 + sweep * 0.5) * line * power;
}
