shader_type spatial;
render_mode cull_back;
// Waffen: gebackene Texturen, dazu Lack und Muster aus der Waffenschmiede auf allen Metallteilen.
// Mit vm = 1 bekommt die Waffe in der Ich-Sicht einen eigenen Blickwinkel und steckt nie in Wänden.

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 paint_a : source_color = vec3(1.0);
uniform vec3 paint_b : source_color = vec3(1.0);
uniform float paint_amount = 0.0;
uniform int pattern = 0;
uniform float gloss = 0.0;
uniform float energy_blade = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
instance uniform float vm = 0.0;
instance uniform float heat = 0.0;
uniform float vm_fov = 58.0;
varying vec3 pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float mask(vec3 p) {
	vec2 q = vec2(p.z, p.y);
	if (pattern == 1) { // Tarnflecken
		float n = noise2(q * 24.0 + p.x * 5.0) * 0.6 + noise2(q * 61.0) * 0.4;
		return smoothstep(0.49, 0.51, n);
	}
	if (pattern == 2) { // Tigerstreifen
		float n = q.x * 46.0 + q.y * 24.0 + noise2(q * 26.0) * 4.0;
		return smoothstep(0.1, 0.22, sin(n));
	}
	if (pattern == 3) { // Waben
		vec2 h = q * 62.0;
		vec2 r = vec2(1.0, 1.732);
		vec2 a = mod(h, r) - r * 0.5, b = mod(h - r * 0.5, r) - r * 0.5;
		vec2 g = dot(a, a) < dot(b, b) ? a : b;
		g = abs(g);
		return smoothstep(0.40, 0.44, max(dot(g, normalize(vec2(1.0, 1.732))), g.x));
	}
	if (pattern == 4) { // Digital
		vec2 c = floor(q * 74.0);
		return step(0.54, noise2(c * 0.21) * 0.72 + hash(c) * 0.28);
	}
	if (pattern == 5) { // Leiterbahnen
		vec2 c = q * 42.0;
		vec2 i = floor(c), f = fract(c) - 0.5;
		float l = hash(i) > 0.5 ? min(abs(f.x + f.y), 9.0) : min(abs(f.x), abs(f.y) + step(hash(i + 3.0), 0.5) * 9.0);
		return 1.0 - smoothstep(0.05, 0.09, l);
	}
	if (pattern == 6) return smoothstep(0.1, -0.42, p.z); // Verlauf zur Mündung
	return 0.0;
}

void vertex() {
	pos = VERTEX;
	if (vm > 0.5) {
		float f = sign(PROJECTION_MATRIX[1][1]) / tan(vm_fov * PI / 360.0);
		PROJECTION_MATRIX[0][0] = abs(f) * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		PROJECTION_MATRIX[1][1] = f;
		Z_CLIP_SCALE = 0.22;
	}
}

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 base = texture(albedo_tex, UV).rgb;
	float on = smoothstep(0.35, 0.55, orm.b) * paint_amount;
	float lum = dot(base, vec3(0.3, 0.5, 0.2));
	float k = mask(pos);
	// Lack folgt den Schatten der Vorlage, blanke Kanten bleiben Metall
	float worn = smoothstep(0.26, 0.42, lum);
	vec3 coat = mix(paint_a, paint_b, k) * clamp(lum * 7.0, 0.12, 1.25);
	on *= 1.0 - worn * 0.85;
	ALBEDO = mix(base, coat, on);
	METALLIC = mix(orm.b, 0.25 + gloss * 0.6, on);
	ROUGHNESS = mix(orm.g, 0.5 - gloss * 0.32, on);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	EMISSION = glow * glow_energy * (1.0 + heat * 3.5) + vec3(1.0, 0.32, 0.06) * heat * heat * smoothstep(-0.25, -0.75, pos.z) * 0.6 * float(glow_energy == 0.0);
	if (energy_blade > 0.0) {
		// Klinge: Kanten glühen, ein Puls läuft zur Spitze
		float k2 = smoothstep(-0.02, -0.12, pos.z);
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		float wave = pow(0.5 + 0.5 * sin(pos.z * 22.0 + TIME * 7.0), 6.0);
		EMISSION += glow * k2 * energy_blade * (0.3 + rim * 1.8 + wave * 0.5);
	}
	if (pattern == 5) EMISSION += glow * k * on * 1.4;
}
