// Pati yastığı: kalın, pürüzlü deri. Yüzeydeki küçük "kaldırım taşı" kabartılar (papilla)
// üç yönden (triplanar) yansıtılan bir normal dokusundan gelir; UV gerekmez.
shader_type spatial;
render_mode cull_back;

uniform sampler2D bump_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear_mipmap, repeat_enable; // aynı doku, alfa = yükseklik
uniform float tex_scale = 32.0;      // 1 metrede kaç doku tekrarı (papilla ~1 mm)
uniform vec3 base_color : source_color = vec3(0.11, 0.095, 0.09);
uniform vec3 pink_color : source_color = vec3(0.62, 0.38, 0.38);
uniform float pink_amount = 0.0;     // pembe benekli yastık (açık renkli ırklar)
uniform float bump_strength = 0.55;
uniform float dirt = 0.25;

varying vec3 opos;
varying vec3 onrm;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = hash13(i), b = hash13(i + vec3(1, 0, 0)), c = hash13(i + vec3(0, 1, 0)), d = hash13(i + vec3(1, 1, 0));
	float e = hash13(i + vec3(0, 0, 1)), g = hash13(i + vec3(1, 0, 1)), h = hash13(i + vec3(0, 1, 1)), k = hash13(i + vec3(1, 1, 1));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = opos * tex_scale;
	// whiteout karışımı: her düzlemin teğet uzayı normalini model uzayına çevir
	vec3 tx = texture(bump_tex, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(bump_tex, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(bump_tex, p.xy).xyz * 2.0 - 1.0;
	tx.xy *= bump_strength; ty.xy *= bump_strength; tz.xy *= bump_strength;
	vec3 nx = vec3(tx.z * sign(n.x), tx.y, tx.x);
	vec3 ny = vec3(ty.x, ty.z * sign(n.y), ty.y);
	vec3 nz = vec3(tz.x, tz.y, tz.z * sign(n.z));
	vec3 nm = normalize(nx * w.x + ny * w.y + nz * w.z + n * 0.2);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nm, 0.0)).xyz);
	float h = texture(height_tex, p.zy).a * w.x + texture(height_tex, p.xz).a * w.y + texture(height_tex, p.xy).a * w.z;
	float spots = smoothstep(0.55, 0.62, vnoise(opos * 260.0)) * pink_amount;
	vec3 c = mix(base_color, pink_color, spots);
	// girintilerde kir ve koyuluk, kabarık uçlar aşınmış ve biraz daha açık
	c *= mix(0.55, 1.15, h);
	c = mix(c, vec3(0.20, 0.17, 0.13), dirt * (1.0 - h) * 0.6);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.70, h);
	SPECULAR = 0.18;
}
