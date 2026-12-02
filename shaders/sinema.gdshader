shader_type canvas_item;

// Telefonda da çalışan hafif "sinema" son işleme: sıcak renk ayarı, S eğrisi kontrast,
// köşe kararması (vinyet) ve çok hafif film greni. Tek tam ekran geçişi.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette = 0.32;
uniform float grain = 0.025;
uniform float warmth = 0.025;
uniform float contrast = 1.04;
uniform float saturation = 0.96;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	// S eğrisi kontrast (orta tonlar sabit)
	c = clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0);
	c = c * c * (3.0 - 2.0 * c) * 0.25 + c * 0.75;
	// doygunluk ve sıcaklık (gölgeler hafif soğuk, ışıklar sıcak)
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c += vec3(warmth, warmth * 0.35, -warmth * 0.6) * smoothstep(0.25, 0.9, l);
	c += vec3(-0.01, 0.0, 0.015) * (1.0 - smoothstep(0.0, 0.35, l));
	// vinyet
	vec2 d = SCREEN_UV - 0.5;
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = 1.0 - smoothstep(0.35, 1.05, length(d) * 1.25) * vignette;
	c *= v;
	// gren
	c += (hash(SCREEN_UV * 1000.0 + TIME) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
