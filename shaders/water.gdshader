shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Akvaryum suyu.
// Hacim (is_surface=false): arkadaki görüntüyü ekran dokusundan alır, suyun içinden geçen
//   ışığın kat ettiği mesafeye (derinlik dokusu ile) göre kırmızıyı önce yutar (Beer–Lambert),
//   mavi-yeşil saçılma ekler, hafifçe kırar. Uzaktaki dekor ve arka cam doğal olarak sise gömülür.
//   Kirlendikçe yeşil-kahve bulanıklık artar. Lamba kapalıysa su kararır.
// Yüzey (is_surface=true): dalgalı, Fresnel'e göre yansıyan ince tabaka.
// Doküman: https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html

uniform vec3 clean_color : source_color = vec3(0.55, 0.85, 0.9);
uniform vec3 dirty_color : source_color = vec3(0.35, 0.42, 0.18);
uniform float dirt = 0.0;
uniform vec2 current_dir = vec2(-0.94, 0.34);
uniform float flow = 0.45;
uniform bool is_surface = false;
uniform vec2 ripple_at = vec2(1e6);      // filtre çıkışının dünya xz'si (kabarcıkların yüzeye vurduğu yer)
uniform float ripple_amp = 0.0;
uniform float light_on = 1.0;
uniform vec3 absorb = vec3(0.7, 0.2, 0.15);       // m^-1: kırmızı en çok yutulur (bakımlı, berrak akvaryum suyu)
uniform float scatter = 0.13;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying vec2 water_xy;

void vertex() {
	water_xy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (is_surface) {
		VERTEX.y += flow * (sin(dot(water_xy, current_dir) * 18.0 - TIME * 1.6) * 0.004 + cos(water_xy.y * 22.0 - TIME * 1.3) * 0.002);
		float rd = distance(water_xy, ripple_at);
		VERTEX.y += ripple_amp * sin(rd * 95.0 - TIME * 9.0) * 0.0025 * exp(-rd * 9.0);
	}
}

float noise2(vec2 p) {
	return sin(p.x * 1.7 + TIME * 0.9) * cos(p.y * 2.3 - TIME * 0.7) + 0.5 * sin(p.x * 3.1 - p.y * 2.7 + TIME * 1.3);
}

void fragment() {
	float d = clamp(dirt / 100.0, 0.0, 1.0);
	float murk = smoothstep(0.15, 0.95, d);
	vec3 tint = mix(clean_color, dirty_color, murk);
	if (is_surface) {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec2 slope = current_dir * cos(dot(water_xy, current_dir) * 18.0 - TIME * 1.6) * 0.06;
		slope.y -= sin(water_xy.y * 22.0 - TIME * 1.3) * 0.03;
		float rd = distance(water_xy, ripple_at);
		vec2 rdir = (water_xy - ripple_at) / max(rd, 1e-4);
		slope += rdir * ripple_amp * cos(rd * 95.0 - TIME * 9.0) * 0.35 * exp(-rd * 9.0);
		vec2 uv2 = SCREEN_UV + slope * 0.05 * flow;
		vec3 bg = textureLod(screen_tex, uv2, 0.0).rgb;
		ALBEDO = mix(bg * mix(vec3(1.0), tint, 0.25), vec3(0.85, 0.92, 1.0), 0.15 + 0.5 * fres);
		ALPHA = 0.35 + 0.45 * fres;
	} else {
		// Arkadaki noktanın uzaklığı
		float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
		vec4 vpos = INV_PROJECTION_MATRIX * ndc;
		vpos.xyz /= vpos.w;
		float thick = clamp(-vpos.z - (-VERTEX.z), 0.0, 3.0);
		// Hafif kırılma: dalgalı ofset, kalınlıkla artar
		vec2 off = vec2(noise2(water_xy * 14.0), noise2(water_xy.yx * 12.0 + 3.0)) * 0.0035 * smoothstep(0.0, 0.3, thick);
		vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
		vec3 a = absorb * (1.0 + murk * 6.0);
		vec3 trans = exp(-a * thick);
		float lit = mix(0.35, 1.0, light_on);
		vec3 inscatter = mix(tint * vec3(0.55, 0.85, 0.9), dirty_color, murk) * (scatter + murk * 0.75) * (1.0 - exp(-thick * (1.2 + murk * 6.0))) * lit;
		vec3 col = bg * trans + inscatter * (0.55 + 0.25 * light_on);
		col *= mix(0.9, 1.08, light_on) * (1.0 + 0.06 * light_on * (1.0 - murk));
		ALBEDO = col;
		ALPHA = 1.0;
	}
}
