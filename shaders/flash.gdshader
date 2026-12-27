shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Mündungsfeuer, Funken und Treffer als weiche, zusätzlich leuchtende Flächen.

uniform int kind = 0; // 0 Stern, 1 weiche Scheibe, 2 Ring, 3 Stichflamme
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float power = 1.0;
instance uniform float seed = 0.0;
instance uniform float vm = 0.0;
uniform float vm_fov = 58.0;
uniform bool face_camera = true;

void vertex() {
	if (face_camera) {
		mat4 m = VIEW_MATRIX * MODEL_MATRIX;
		float s = length(MODEL_MATRIX[0].xyz);
		float a = seed * 6.283;
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		MODELVIEW_MATRIX = mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), m[3]);
		VERTEX.xy = r * VERTEX.xy;
	}
	if (vm > 0.5) {
		float f = sign(PROJECTION_MATRIX[1][1]) / tan(vm_fov * PI / 360.0);
		PROJECTION_MATRIX[0][0] = abs(f) * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		PROJECTION_MATRIX[1][1] = f;
		Z_CLIP_SCALE = 0.22;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	if (kind == 0) {
		float t = atan(p.y, p.x);
		float spikes = pow(abs(cos(t * 2.5 + seed * 9.0)), 7.0) * 0.62 + pow(abs(sin(t * 3.5 + seed * 5.0)), 12.0) * 0.45 + 0.26;
		a = pow(max(0.0, 1.0 - r / spikes), 1.3) + exp(-r * r * 26.0) * 1.8;
	} else if (kind == 1) {
		a = pow(max(0.0, 1.0 - r), 2.2);
	} else if (kind == 2) {
		a = smoothstep(0.09, 0.0, abs(r - 0.86)) * (1.0 - smoothstep(0.92, 1.0, r));
	} else {
		float w = abs(p.y) / (0.34 * (1.0 - UV.x) + 0.05);
		a = max(0.0, 1.0 - w) * smoothstep(0.0, 0.06, UV.x) * (1.0 - UV.x) * 1.7;
	}
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(a - 0.55, 0.0, 0.8)) * a * power;
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
