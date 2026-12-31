shader_type spatial;
// Flammen der Brandladung: aufrechte Flächen, die sich zur Kamera drehen, die Form kommt aus Rauschen
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float heat = 1.0;
varying float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	seed = INSTANCE_CUSTOM.x * 50.0;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = INV_VIEW_MATRIX[3].xyz - at;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	float size = INSTANCE_CUSTOM.y;
	vec3 w = at + side * VERTEX.x * size + vec3(0.0, (VERTEX.y + 0.5) * size * 1.9 * mix(0.35, 1.0, heat), 0.0);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 1.7 + seed;
	float n = noise(vec2(p.x * 2.2 + seed, p.y * 2.6 - t * 2.0)) * 0.65 + noise(vec2(p.x * 5.0 - seed, p.y * 5.5 - t * 3.4)) * 0.35;
	p.x += (n - 0.5) * p.y * 1.1;
	float shape = 1.0 - abs(p.x) / (0.62 * (1.0 - p.y * 0.8));
	float f = clamp(shape * 1.4 - p.y * 1.15 + n * 1.0 - 0.35, 0.0, 1.0) * smoothstep(0.0, 0.07, p.y);
	vec3 col = mix(vec3(0.9, 0.12, 0.01), vec3(1.0, 0.5, 0.08), smoothstep(0.1, 0.5, f));
	col = mix(col, vec3(1.0, 0.88, 0.5), smoothstep(0.55, 1.0, f));
	ALBEDO = col * f * 1.05 * heat;
}
