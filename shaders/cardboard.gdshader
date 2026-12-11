shader_type spatial;
// Oluklu mukavva: hafif dikey oluk izleri, lif gürültüsü, renk dalgalanması, ufak lekeler.
// Desen nesnenin yerel koordinatından gelir (elde taşınırken kaymaz).

uniform vec3 base : source_color = vec3(0.66, 0.5, 0.33);
uniform bool inner = false;

varying vec3 lp;
varying vec3 ln;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 p = lp;
	float big = vnoise(p * 6.0) * 0.6 + vnoise(p * 17.0) * 0.4;
	float fib = vnoise(p * vec3(260.0, 60.0, 260.0));
	// Oluklar ~4 mm aralıklı, yüzeyden hafifçe belli olur
	float flute_coord = abs(ln.z) > 0.5 ? p.x : (abs(ln.x) > 0.5 ? p.z : p.x);
	float flute = 0.5 + 0.5 * sin(flute_coord * 1570.0);
	float fw = fwidth(flute_coord * 1570.0);
	flute = mix(flute, 0.5, clamp(fw * 0.35, 0.0, 1.0));
	vec3 c = base * (0.9 + 0.16 * big) * (0.96 + 0.06 * fib);
	c *= 1.0 - 0.035 * flute;
	// Leke ve kir
	float stain = smoothstep(0.72, 0.8, vnoise(p * 9.0 + 3.1));
	c *= 1.0 - stain * 0.12;
	if (inner) {
		c *= 0.86;
	}
	ALBEDO = c;
	ROUGHNESS = 0.88 - 0.05 * fib;
	SPECULAR = 0.3;
	// Oluk izi normal olarak da hafif
	NORMAL_MAP = normalize(vec3(0.5 + 0.06 * cos(flute_coord * 1570.0) * (1.0 - clamp(fw * 0.35, 0.0, 1.0)), 0.5, 1.0));
	NORMAL_MAP_DEPTH = 0.4;
}
