// Köpek tırnağı. UV.x = tırnak boyunca konum t (0 kök, 1 uç).
// Kesim: t > cut_t olan kısım atılır. Delikten görünen iç (arka) yüzlere, kesim düzleminin
// gerçek kesiti çizilir: dış keratin halkası, içte tebeşirimsi öz, damara yaklaşınca koyu nokta,
// damar kesildiyse kırmızı. Kesit, kameradan gelen ışının kesim düzlemine çarptığı noktadan
// hesaplanır; bu yüzden her açıdan doğru görünür.
// Tırnak yerel ekseni (Godot): ileri +Z, aşağı -Y, eğri yerel YZ düzleminde (pati_tirnak.json).
shader_type spatial;
render_mode cull_disabled;

uniform float keep_min = 0.0;   // bu aralığın dışı atılır (kopan parça için de kullanılır)
uniform float cut_t = 1.0;
uniform float L = 0.0215;
uniform float R = 0.015;
uniform float phi0 = 0.28;
uniform float w0 = 0.0074;
uniform float tq = 0.5;          // damarın bittiği t
uniform float dark = 0.0;        // 0 açık (damar görünür), 1 siyah tırnak
uniform float bleeding = 0.0;    // damar kesildi (0..1, zamanla akar)
uniform float powder = 0.0;      // kanama durdurucu pudra
uniform float is_piece = 0.0;    // kopan parça
uniform float highlight = 0.0;   // seçili tırnak parlaması

varying vec3 lpos;

float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }

float width_at(float t) { return w0 * pow(max(1.0 - t, 0.0), 0.45) + 0.0021; }

void vertex() {
	lpos = VERTEX;
}

vec3 keratin(float t, float v) {
	vec3 light_c = vec3(0.54, 0.50, 0.42);
	vec3 dark_c = vec3(0.055, 0.048, 0.045);
	// boyuna ince çizgiler (tırnak lifleri)
	float streak = hash11(floor(v * 46.0)) * 0.08 + hash11(floor(v * 13.0) + 7.0) * 0.06;
	vec3 c = mix(light_c, dark_c, dark);
	c *= 1.0 - streak;
	// uca doğru biraz daha şeffaf/açık
	c = mix(c, c * 1.08 + 0.02, smoothstep(0.6, 1.0, t) * (1.0 - dark));
	return c;
}

void fragment() {
	float t = UV.x;
	float hi_end = is_piece > 0.5 ? 1.0 : cut_t;
	if (t > hi_end || t < keep_min) discard;

	if (FRONT_FACING) {
		vec3 c = keratin(t, UV.y);
		vec3 n = normalize(NORMAL);
		float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
		// açık tırnakta içteki pembe damar görünür (ortası daha pembe, kenarlar daha az)
		float q = 1.0 - smoothstep(tq - 0.14, tq + 0.015, t);
		float pink = q * pow(ndv, 1.4) * (1.0 - dark) * 0.6;
		c = mix(c, vec3(0.78, 0.50, 0.48), pink);
		// kök tarafı biraz daha koyu ve sarımsı
		c *= mix(0.82, 1.0, smoothstep(0.0, 0.35, t));
		// kesik kenarında hafif beyazlık / kan lekesi
		float edge = smoothstep(hi_end - 0.07, hi_end, t) * step(hi_end, 0.999);
		c = mix(c, c * 1.15 + 0.06, edge * 0.5 * (1.0 - bleeding));
		c = mix(c, vec3(0.45, 0.02, 0.03), edge * bleeding * (1.0 - powder));
		EMISSION = vec3(0.9, 0.75, 0.35) * highlight * pow(1.0 - ndv, 3.0) * 0.6;
		ALBEDO = c;
		ROUGHNESS = mix(0.45, 0.36, dark);
		SPECULAR = 0.4;
		BACKLIGHT = vec3(0.30, 0.16, 0.14) * (1.0 - dark) * 0.35;
	} else {
		if (is_piece > 0.5) {
			ALBEDO = keratin(t, UV.y) * 0.8;
			ROUGHNESS = 0.6;
		} else {
			// kesim düzlemi (tırnak yerel uzayında)
			float phi = phi0 + cut_t * L / R;
			vec3 C = vec3(0.0, R * (cos(phi) - cos(phi0)), R * (sin(phi) - sin(phi0)));
			vec3 T = vec3(0.0, -sin(phi), cos(phi));
			vec3 U = vec3(0.0, cos(phi), sin(phi));
			mat4 inv = inverse(MODEL_MATRIX);
			vec3 cam = (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
			vec3 dir = normalize(lpos - cam);
			float den = dot(dir, T);
			float s = abs(den) > 1e-5 ? dot(C - cam, T) / den : 0.0;
			vec3 d = cam + dir * s - C;
			float w = width_at(cut_t);
			float sx = d.x / (w * 0.5);
			float up = dot(d, U);
			float sy = up / (w * 1.42 * 0.5 * (up < 0.0 ? 0.6 : 1.0));
			float r = length(vec2(sx, sy));
			// renk katmanları
			vec3 shell = mix(vec3(0.80, 0.76, 0.66), vec3(0.07, 0.06, 0.055), dark);
			vec3 pulp = mix(vec3(0.93, 0.90, 0.84), vec3(0.78, 0.76, 0.72), dark); // tebeşirimsi öz
			vec3 c = mix(pulp, shell, smoothstep(0.60, 0.72, r));
			// damara yaklaşma: önce gri halka, sonra koyu nokta
			float near = 1.0 - clamp((cut_t - tq) / 0.16, 0.0, 1.0);
			float ring = near * (1.0 - smoothstep(0.30, 0.40, r)) * smoothstep(0.05, 0.25, near);
			c = mix(c, mix(vec3(0.62, 0.52, 0.50), vec3(0.30, 0.27, 0.27), dark), ring * 0.6);
			float dot_r = 0.32 * smoothstep(0.2, 0.95, near);
			c = mix(c, mix(vec3(0.55, 0.30, 0.30), vec3(0.08, 0.07, 0.07), dark), 1.0 - smoothstep(dot_r * 0.7, dot_r, r));
			// damar kesildi: kırmızı öz
			if (cut_t < tq) {
				float qf = sqrt(max(0.0, 1.0 - pow(cut_t / tq, 2.2)));
				float qr = 0.42 * qf / 0.5 * 0.5 + 0.12;
				float b = 1.0 - smoothstep(qr * 0.8, qr, r);
				c = mix(c, vec3(0.55, 0.02, 0.04), b);
				c = mix(c, vec3(0.50, 0.03, 0.05), bleeding * 0.7 * (1.0 - powder));
			}
			c = mix(c, vec3(0.90, 0.82, 0.55), powder);
			ALBEDO = c;
			ROUGHNESS = mix(0.75, 0.25, bleeding * (1.0 - powder));
			// arka yüz normali kameraya baksın (düz kesit gibi ışık alsın)
			NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(T, 0.0)).xyz);
			if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;
		}
	}
}
