shader_type canvas_item;
// Zielfernrohr: schwarze Röhre mit leuchtendem Rand, im Glas ein feines Wabenraster und wandernde Abtastzeile.

uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 shift = vec2(0.0);
uniform vec3 tint : source_color = vec3(0.18, 0.61, 1.0);
uniform vec3 accent : source_color = vec3(1.0, 0.48, 0.12);
uniform float open = 1.0;
uniform float pulse = 0.0;

float hexgrid(vec2 h) {
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(h, r) - r * 0.5, b = mod(h - r * 0.5, r) - r * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return smoothstep(0.455, 0.495, max(dot(g, normalize(vec2(1.0, 1.732))), g.x));
}

void fragment() {
	vec2 p = (UV - 0.5) * size / (size.y * 0.5);
	vec2 q = p - shift;
	float r = length(q);
	float R = 0.93 * mix(1.7, 1.0, open);
	float ang = atan(q.y, q.x);
	float edge = smoothstep(R - 0.004, R + 0.004, r);
	// Glas: zum Rand hin dunkler und farbig
	float rim = smoothstep(R * 0.55, R, r);
	vec3 c = tint * (0.05 + rim * 0.32);
	float a = 0.05 + rim * rim * 0.62;
	float grid = hexgrid(q * 17.0) * smoothstep(R * 0.62, R * 0.98, r);
	c += tint * grid * 0.5;
	a += grid * 0.12;
	float line = fract(q.y * 0.5 - TIME * 0.17);
	float sweep = pow(line, 40.0) * 0.16;
	c += tint * sweep * 3.0;
	a += sweep;
	a += 0.022 * step(0.5, fract(FRAGCOORD.y * 0.25));
	// Röhre: Ringe, leuchtende Segmente
	vec3 tube = vec3(0.004, 0.006, 0.011);
	float seg = step(0.5, fract(ang / TAU * 48.0)) * smoothstep(0.012, 0.0, abs(r - R - 0.035));
	float quad = step(abs(fract(ang / TAU * 4.0 + 0.5) - 0.5), 0.09) * smoothstep(0.009, 0.0, abs(r - R - 0.016));
	tube += tint * smoothstep(0.012, 0.0, abs(r - R - 0.003)) * 0.9;
	tube += tint * seg * 0.35 + accent * quad * (0.9 + pulse * 2.0);
	tube += vec3(0.035, 0.042, 0.055) * smoothstep(0.05, 0.0, abs(r - R - 0.085)) * (0.6 + 0.4 * sin(ang * 3.0 + 1.0));
	float hexo = hexgrid(p * 9.0) * smoothstep(R + 0.12, R + 0.3, r);
	tube += tint * hexo * 0.05;
	COLOR = vec4(mix(c + tint * pulse * 0.35, tube, edge), mix(clamp(a + pulse * 0.12, 0.0, 1.0), 1.0, edge));
}
