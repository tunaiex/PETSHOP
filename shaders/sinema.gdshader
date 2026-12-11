shader_type canvas_item;

// "Sinema" son işleme (telefonda da hafif, tek tam ekran geçişi):
//  1) Uyarlanır keskinleştirme: düşük çözünürlükte (ölçekli 3B) bile dokular net (CAS benzeri, 4 komşu)
//  2) Halasyon: parlak ışıkların çevresine sıcak, yumuşak taşma (film hissi; akvaryum lambası, pencereler)
//  3) Renk: filmik S eğrisi, gölgelerde hafif camgöbeği, ışıklarda sıcak ton, yumuşak doygunluk
//  4) Kenarlarda çok hafif renk sapması (lens), vinyet, gölgelerde daha belirgin ince gren
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.3;
uniform float grain = 0.022;
uniform float warmth = 0.03;
uniform float contrast = 1.05;
uniform float saturation = 1.02;
uniform float sharpen = 0.38;
uniform float halation = 0.14;
uniform float aberration = 0.0012;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 d = uv - 0.5;
	vec3 c;
	// Lens: kenara doğru kırmızı dışa, mavi içe kayar (merkezde sıfır)
	if (aberration > 0.0) {
		vec2 off = d * dot(d, d) * aberration * 40.0;
		c.r = texture(screen_tex, uv + off).r;
		c.g = texture(screen_tex, uv).g;
		c.b = texture(screen_tex, uv - off).b;
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	// Uyarlanır keskinleştirme: komşuların ortalamasından fark, yerel kontrast yüksekse azalır (hale yok)
	if (sharpen > 0.0) {
		vec3 n = texture(screen_tex, uv + vec2(0.0, -px.y)).rgb;
		vec3 s = texture(screen_tex, uv + vec2(0.0, px.y)).rgb;
		vec3 e = texture(screen_tex, uv + vec2(px.x, 0.0)).rgb;
		vec3 w = texture(screen_tex, uv + vec2(-px.x, 0.0)).rgb;
		vec3 mn = min(c, min(min(n, s), min(e, w)));
		vec3 mx = max(c, max(max(n, s), max(e, w)));
		vec3 amp = clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0);
		vec3 k = sqrt(amp) * sharpen * 0.2;
		c = clamp((c * (1.0 + 4.0 * k) - (n + s + e + w) * k), 0.0, 1.0);
	}
	// Halasyon: geniş yarıçapta 4 bulanık (mip) örnek, sadece parlak kısımlar, sıcak renkte
	if (halation > 0.0) {
		vec2 r = px * 9.0;
		vec3 g = textureLod(screen_tex, uv + vec2(r.x, r.y), 3.0).rgb
			+ textureLod(screen_tex, uv + vec2(-r.x, r.y), 3.0).rgb
			+ textureLod(screen_tex, uv + vec2(r.x, -r.y), 3.0).rgb
			+ textureLod(screen_tex, uv + vec2(-r.x, -r.y), 3.0).rgb;
		g *= 0.25;
		float b = smoothstep(0.62, 0.98, luma(g));
		c += g * b * halation * vec3(1.0, 0.78, 0.6);
	}
	// Filmik S eğrisi (orta tonlar sabit, ışıklar yumuşak yuvarlanır)
	c = clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.22);
	// Doygunluk (koyu tonlarda biraz düşük: kirli renk olmasın)
	float l = luma(c);
	c = mix(vec3(l), c, saturation * mix(0.9, 1.0, smoothstep(0.05, 0.4, l)));
	// Bölünmüş tonlama: ışıklar sıcak, gölgeler hafif camgöbeği
	c += vec3(warmth, warmth * 0.4, -warmth * 0.55) * smoothstep(0.3, 0.95, l);
	c += vec3(-0.012, 0.004, 0.014) * (1.0 - smoothstep(0.0, 0.32, l));
	// Siyahlar hafif kalkık (film)
	c = c * 0.985 + 0.012;
	// Vinyet (en-boy oranına göre yuvarlak)
	vec2 vd = d;
	vd.x *= px.y / px.x;
	float v = 1.0 - smoothstep(0.35, 1.05, length(vd) * 1.25) * vignette;
	c *= v;
	// Gren: gölgelerde daha belirgin, ışıklarda neredeyse yok
	float gn = hash(uv * 1000.0 + fract(TIME * 7.13)) - 0.5;
	c += gn * grain * mix(1.2, 0.3, l);
	COLOR = vec4(c, 1.0);
}
