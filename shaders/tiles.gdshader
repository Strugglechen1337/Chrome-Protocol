shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Wandfliesen in Weltkoordinaten: Fugen, leicht verschiedene Töne und Schmutz

uniform vec3 color : source_color = vec3(0.6, 0.65, 0.68);
uniform vec3 band : source_color = vec3(0.05, 0.3, 0.35);
uniform vec2 size = vec2(0.3, 0.15);
uniform float band_from = 1.05;
uniform float band_to = 1.35;
uniform float gloss = 0.22;

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 a = abs(wn);
	bool flat_ = a.y > 0.7;
	vec2 uv = flat_ ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	vec2 s = flat_ ? vec2(0.6) : size;
	vec2 g = uv / s;
	if (!flat_) g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 id = floor(g);
	vec2 e = (0.5 - abs(fract(g) - 0.5)) * s;
	float aa = max(fwidth(uv.x), fwidth(uv.y));
	float joint = 1.0 - smoothstep(0.002, 0.004 + aa, min(e.x, e.y));
	joint *= clamp(0.02 / max(aa, 0.0001), 0.0, 1.0);
	float tone = 0.86 + 0.2 * hash(id);
	float dirt = noise(uv * 0.7) * 0.6 + noise(uv * 3.1) * 0.4;
	float low = flat_ ? 0.0 : smoothstep(1.2, 0.0, wp.y) * 0.35;
	vec3 c = color;
	if (!flat_ && wp.y > band_from && wp.y < band_to) c = band;
	c *= tone * mix(1.0, 0.55, clamp(smoothstep(0.45, 0.85, dirt) + low, 0.0, 1.0));
	ALBEDO = mix(c, c * 0.3, joint * 0.9);
	ROUGHNESS = mix(gloss + dirt * 0.25, 0.9, joint);
	METALLIC = 0.0;
	SPECULAR = 0.55;
	AO = 1.0 - joint * 0.4;
}
