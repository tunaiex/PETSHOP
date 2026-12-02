// Kabuk (shell) tüy: aynı ağ, normal yönünde katman katman şişirilerek N kez çizilir.
// Her katmanda yalnız "tel" hücrelerinin ortası kalır, gerisi atılır -> ince tüy telleri.
// Köşe rengi R = tüy uzunluğu çarpanı (Blender'da boyandı: taban kısa, bacak uzun).
shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform float layer = 0.0;            // 0 = deri, 1 = tüy ucu
uniform float fur_len = 0.009;        // metre
uniform float density = 1400.0;       // 1 metredeki tel hücresi sayısı
uniform float thickness = 0.6;       // tel kalınlığı (hücreye oranla)
uniform vec3 comb = vec3(0.0, -1.0, 0.55); // tarama yönü (model uzayı: aşağı ve parmaklara)
uniform float comb_strength = 1.1;
uniform vec3 skin_color : source_color = vec3(0.42, 0.30, 0.27);
uniform vec3 root_color : source_color = vec3(0.50, 0.32, 0.16);
uniform vec3 tip_color : source_color = vec3(0.86, 0.66, 0.40);
uniform vec3 patch_color : source_color = vec3(0.95, 0.93, 0.88); // beyaz çorap/leke
uniform float patch_amount = 0.0;    // 0 = leke yok
uniform float wet = 0.0;             // ıslaklık (yıkama için ileride)
// Gerçek tüy fotoğrafı: her tel rengini fotoğraftaki rastgele bir noktadan alır.
// tex_mix = 1 -> renk doğrudan fotoğraftan; 0 -> köpeğin kendi rengi, fotoğraf yalnız açık/koyu farkı verir
uniform sampler2D strand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_mix = 0.0;
uniform float tex_var = 0.6;

varying vec3 base_pos;
varying float fmask;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453123);
}

float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = hash13(i), b = hash13(i + vec3(1, 0, 0)), c = hash13(i + vec3(0, 1, 0)), d = hash13(i + vec3(1, 1, 0));
	float e = hash13(i + vec3(0, 0, 1)), g = hash13(i + vec3(1, 0, 1)), h = hash13(i + vec3(0, 1, 1)), k = hash13(i + vec3(1, 1, 1));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

void vertex() {
	base_pos = VERTEX;
	fmask = COLOR.r;
	float len = fur_len * fmask;
	float h = layer * len;
	vec3 n = normalize(NORMAL);
	vec3 c = comb - n * dot(comb, n);
	// tüm tüy aynı yöne yatmasın: büyük ölçekli dalga
	float sw = vnoise(VERTEX * 90.0) - 0.5;
	c += vec3(sw * 0.6, 0.0, -sw * 0.4);
	VERTEX += n * h + c * len * comb_strength * layer * layer * (1.0 - wet * 0.5);
}

void fragment() {
	// tel hücresi: 3B hücrede en yakın rastgele nokta (yalnız 8 komşu)
	if (layer > 0.0 && fmask < 0.05) discard;
	// hücreler tarama yönünde uzatılır: tel tel yatık tüy görüntüsü
	vec3 cd = normalize(comb);
	vec3 p = base_pos * density;
	float along = dot(p, cd);
	p = p - cd * along + cd * along * 0.14;
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	vec3 o = step(0.5, fp) - 1.0;
	float best = 9.0;
	float id = 0.0;
	for (int x = 0; x < 2; x++)
	for (int y = 0; y < 2; y++)
	for (int z = 0; z < 2; z++) {
		vec3 cell = ip + o + vec3(float(x), float(y), float(z));
		vec3 r = hash33(cell);
		vec3 d = cell + r - p;
		float dd = dot(d, d);
		if (dd < best) { best = dd; id = r.x; }
	}
	float dist = sqrt(best);
	float strand_len = 0.55 + 0.45 * fract(id * 7.31);   // her tel farklı boyda
	float l = layer / strand_len;
	if (layer > 0.0) {
		if (l > 1.0) discard;
		float rad = thickness * 0.5 * (1.0 - l * 0.85);  // uca doğru incelir
		if (dist > rad) discard;
	}
	// renk: kökte koyu ve gölgeli, uçta açık; tel tel küçük ton farkı
	float big = vnoise(base_pos * 140.0);
	vec3 fur = mix(root_color, tip_color, clamp(l * 1.1, 0.0, 1.0));
	vec2 suv = vec2(fract(id * 17.31), fract(id * 5.73) * 0.85 + l * 0.15);
	vec3 tcol = texture(strand_tex, suv).rgb;
	float lumvar = dot(tcol, vec3(0.3333)) / 0.54;
	fur *= mix(0.86 + 0.28 * fract(id * 13.7), lumvar, tex_var);
	fur = mix(fur, tcol * (0.8 + 0.3 * l), tex_mix);
	float pm = smoothstep(0.45, 0.55, big + patch_amount - 0.5) * step(0.001, patch_amount);
	fur = mix(fur, patch_color * (0.85 + 0.15 * l), pm);
	vec3 col = layer <= 0.0 ? mix(skin_color * 0.7, root_color, 0.6) : fur;
	float ao = mix(0.45, 1.05, pow(clamp(layer, 0.0, 1.0), 0.5));
	ALBEDO = col * ao * (1.0 - wet * 0.35);
	ROUGHNESS = mix(layer <= 0.0 ? 0.95 : 0.7, 0.35, wet);
	SPECULAR = (layer <= 0.0 ? 0.1 : 0.3) + wet * 0.3;
	// teller ışığı arkadan geçirir (kenarda parlama)
	BACKLIGHT = fur * 0.25 * layer;
}
