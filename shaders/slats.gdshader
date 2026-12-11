shader_type spatial;
// Dikey ahşap çıta kaplama: çıtalar arası koyu oluk, çıta başına renk farkı, lif dokusu.
// Desen yerel koordinattan (u ekseni seçilebilir), mobilde tek doku okumasız.
uniform vec3 wood_a : source_color = vec3(0.55, 0.36, 0.22);
uniform vec3 wood_b : source_color = vec3(0.42, 0.26, 0.15);
uniform float pitch = 0.07;     // çıta aralığı (m)
uniform float groove = 0.012;   // oluk genişliği (m)
uniform bool along_z = false;   // yan yüzlerde çıtalar Z boyunca dizilir

varying vec3 lp;
float h1(float n) { return fract(sin(n * 91.345) * 47453.53); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = h1(i.x + i.y * 57.0), b = h1(i.x + 1.0 + i.y * 57.0);
	float c = h1(i.x + (i.y + 1.0) * 57.0), d = h1(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void vertex() { lp = VERTEX; }
void fragment() {
	float u = along_z ? lp.z : lp.x;
	float k = u / pitch;
	float id = floor(k);
	float f = fract(k) * pitch;
	float w = fwidth(u) * 1.5;
	float in_groove = 1.0 - smoothstep(pitch - groove - w, pitch - groove + w, f);
	vec3 base = mix(wood_a, wood_b, h1(id * 3.7));
	float grain = n2(vec2(id * 13.0 + f * 40.0, lp.y * 3.0)) * 0.6 + n2(vec2(f * 300.0, lp.y * 25.0 + id)) * 0.4;
	vec3 c = base * (0.85 + 0.25 * grain);
	c = mix(c * 0.25, c, in_groove);
	ALBEDO = c;
	ROUGHNESS = mix(0.9, 0.62 - 0.1 * grain, in_groove);
	SPECULAR = 0.35;
}
