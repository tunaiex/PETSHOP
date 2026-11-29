shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// Prosedürel balık: yüzerken gövde dalgalanır, desen UV ile çizilir.
// UV.x: burun(0) -> kuyruk ucu(1)  UV.y: alt(0) -> üst(1)
// UV2.x: 0 gövde, 1 yüzgeç

uniform vec3 body_color : source_color = vec3(0.6);
uniform vec3 belly_color : source_color = vec3(0.9);
uniform vec3 accent_color : source_color = vec3(1.0, 0.4, 0.1);
uniform vec3 fin_color : source_color = vec3(1.0, 0.5, 0.3);
uniform float fin_alpha = 0.8;
uniform int pattern = 0;
uniform float fish_len = 0.1;
uniform float beat = 0.0;
uniform float swim = 1.0;          // salınım şiddeti (hız)
uniform float phase = 0.0;
uniform float health = 1.0;        // 0 ölü -> gri ve hareketsiz
uniform float sick = 0.0;
uniform float rare = 0.0;          // nadir mutasyon: altın/sedef parıltı          // beyaz benekler

varying float v_fin;
varying vec3 v_local;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	v_fin = UV2.x;
	v_local = VERTEX;
	float t = clamp(VERTEX.z / fish_len + 0.5, 0.0, 1.1);
	float wave = sin(beat + phase - t * 5.4);
	float flex = smoothstep(0.09, 1.0, t);
	VERTEX.x += fish_len * health * (0.013 + 0.084 * swim) * wave * flex * flex;
	if (v_fin > 2.5) {
		float stroke = sin(beat * 0.7 + phase + sign(VERTEX.x) * 0.5);
		VERTEX.z += stroke * fish_len * UV2.y * 0.034 * health;
		VERTEX.y += stroke * fish_len * UV2.y * 0.014 * health;
	}
}

void fragment() {
	float t = UV.x;
	float h = UV.y;
	vec3 col;
	float a = 1.0;
	bool eye = v_fin > 1.5 && v_fin < 2.5;
	if (eye) {
		float r = length(UV - 0.5) * 2.0;
		float iris = smoothstep(0.47, 0.58, r) * (1.0 - smoothstep(0.83, 1.0, r));
		col = mix(vec3(0.006, 0.009, 0.010), vec3(0.33, 0.26, 0.12), iris);
	} else if (v_fin > 0.5) {
		col = fin_color;
		// yüzgeç ışınları
		float ray_line = pow(0.5 + 0.5 * cos(h * 88.0 + 2.0 * sin(t * 3.0)), 5.0);
		float rays = 0.77 + 0.15 * ray_line;
		col *= rays;
		if (pattern == 3) col = mix(fin_color, accent_color, smoothstep(0.2, 0.9, t + 0.2 * sin(h * 30.0)));
		a = clamp(fin_alpha * (0.50 + 0.28 * ray_line), 0.12, 0.86);
	} else {
		// sırt koyu, karın açık
		col = mix(belly_color, body_color, smoothstep(0.25, 0.75, h));
		col *= mix(0.8, 1.05, smoothstep(0.9, 0.5, h));
		if (pattern == 1) { // dikey çizgiler (melek)
			float s = smoothstep(0.55, 0.62, abs(sin(t * 15.0 + 0.6)));
			col = mix(col, accent_color, s * step(0.12, t) * step(t, 0.85) * 0.9);
		} else if (pattern == 2) { // neon şeridi
			float band = smoothstep(0.08, 0.02, abs(h - 0.62)) * step(0.15, t) * step(t, 0.8);
			col = mix(col, accent_color * 0.8, band);
			float red = smoothstep(0.45, 0.55, t) * smoothstep(0.6, 0.35, h) * step(t, 0.82);
			col = mix(col, vec3(0.46, 0.013, 0.018), red * 0.9);
		} else if (pattern == 3) { // renkli arka gövde
			float g = smoothstep(0.45, 0.8, t);
			col = mix(col, accent_color, g * 0.8);
			float blot = smoothstep(0.55, 0.85, sin(t * 47.0) * sin(h * 23.0 + t * 9.0));
			col = mix(col, accent_color * 0.35, blot * g * 0.6);
		} else if (pattern == 4) { // japon: beyaz lekeler
			float n = sin(t * 9.0 + h * 4.0) * sin(h * 7.0 - t * 3.0);
			col = mix(col, accent_color, smoothstep(0.35, 0.5, n) * 0.85);
		} else if (pattern == 5) { // zebra yatay çizgiler
			float s = smoothstep(0.6, 0.7, sin(h * 38.0));
			col = mix(col, accent_color, s * step(0.12, t) * step(h, 0.85) * step(0.2, h));
		} else if (pattern == 6) { // diskus dalgalı çizgiler
			float s = smoothstep(0.55, 0.75, sin(h * 30.0 + sin(t * 18.0) * 1.8));
			col = mix(col, accent_color, s * 0.85);
		}
		float gill = 0.208 - 0.075 * pow((h - 0.50) * 2.0, 2.0);
		col *= 1.0 - 0.22 * (1.0 - smoothstep(0.002, 0.009 + fwidth(t), abs(t - gill))) * smoothstep(0.10, 0.32, h) * (1.0 - smoothstep(0.75, 0.9, h));
		col *= mix(1.0, 0.45, smoothstep(0.66, 1.0, h));
		vec2 cells = vec2(t * 65.0, h * 20.0);
		cells.x += 0.5 * mod(floor(cells.y), 2.0);
		float detail = (1.0 - smoothstep(0.25, 1.0, max(fwidth(t) * 65.0, fwidth(h) * 20.0))) * smoothstep(0.18, 0.23, t);
		float lip = smoothstep(0.32, 0.49, length((fract(cells) - 0.5) * vec2(1.0, 0.76)));
		col *= 1.0 + (0.028 - lip * 0.095) * detail;
		if (pattern == 2) {
			float flash = 1.0 - smoothstep(0.018, 0.072, abs(h - (0.59 + 0.055 * sin(t * 5.0))));
			vec3 iridescence = mix(vec3(0.008, 0.18, 0.64), vec3(0.016, 0.63, 0.49), abs(dot(NORMAL, VIEW)));
			col = mix(col, iridescence, flash * smoothstep(0.11, 0.17, t));
		}
	}
	// hastalık benekleri
	if (sick > 0.0) {
		float sp = step(1.0 - sick * 0.12, hash(floor(vec2(t * 60.0, h * 25.0))));
		col = mix(col, vec3(1.0), sp);
	}
	if (rare > 0.0) {
		float lum = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, vec3(1.0, 0.82, 0.35) * (0.6 + lum), 0.65);
	}
	vec3 grey = vec3(dot(col, vec3(0.3, 0.59, 0.11)));
	col = mix(grey * 0.7, col, clamp(health * 1.5, 0.0, 1.0));
	ALBEDO = col * 0.81;
	ALPHA = a;
	ROUGHNESS = eye ? 0.13 : (v_fin > 0.5 ? 0.52 : 0.36);
	CLEARCOAT = eye ? 0.65 : 0.20;
	CLEARCOAT_ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	// yanardönerlik (pul parlaması)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * fres * 0.035 * (1.0 - v_fin) + rare * vec3(1.0, 0.8, 0.4) * (0.15 + 0.15 * sin(TIME * 3.0 + t * 20.0));
}
