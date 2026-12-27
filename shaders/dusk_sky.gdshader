shader_type sky;
// Abendhimmel über der Stadt: Verlauf, tief stehende Sonne, angestrahlte Wolken, erste Sterne

uniform vec3 horizon : source_color = vec3(1.0, 0.42, 0.2);
uniform vec3 middle : source_color = vec3(0.5, 0.12, 0.35);
uniform vec3 zenith : source_color = vec3(0.04, 0.05, 0.16);
uniform vec3 sun_dir = vec3(0.6, 0.09, -0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.6, 0.3);
uniform float clouds = 0.6;
uniform float power = 1.0;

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

void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(horizon, middle, smoothstep(0.0, 0.28, h));
	c = mix(c, zenith, smoothstep(0.18, 0.75, h));
	c = mix(c, horizon * 0.25, smoothstep(0.0, -0.25, h));
	float s = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	c += sun_color * (pow(s, 6.0) * 0.35 + pow(s, 60.0) * 0.6);
	c += sun_color * smoothstep(0.99925, 0.9995, s) * 5.0 * step(0.0, h);
	if (h > 0.01) {
		vec2 p = EYEDIR.xz / (h + 0.12) * vec2(0.9, 1.7);
		float n = noise(p) * 0.5 + noise(p * 2.1 + 3.7) * 0.27 + noise(p * 4.3 + 9.1) * 0.15 + noise(p * 8.7) * 0.08;
		float m = smoothstep(0.46, 0.8, n) * clouds * smoothstep(0.01, 0.14, h);
		vec3 lit = mix(zenith * 1.6, mix(sun_color, horizon, 0.4) * 1.15, pow(s, 1.6) * 0.8 + 0.2 * (1.0 - h));
		c = mix(c, lit, m);
		vec2 q = EYEDIR.xz / (h + 0.4) * 130.0;
		float star = step(0.985, hash(floor(q))) * smoothstep(0.16, 0.05, length(fract(q) - 0.5));
		c += vec3(0.8, 0.9, 1.0) * star * hash(floor(q) + 5.0) * smoothstep(0.25, 0.7, h) * (1.0 - m) * 1.3;
	}
	COLOR = c * power;
}
