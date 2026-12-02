// Tek tek tüy telleri (üst kat / kılavuz tüyler). Her tel ince bir şerit; şerit her zaman
// kameraya döner, böylece çok az üçgenle gerçek tel görüntüsü verir.
// Köşe verisi: VERTEX = telin orta çizgisi, NORMAL = tel yönü, UV.x = yan (-1/+1), UV.y = kökten uca t,
// COLOR.r = telin rastgele kimliği (renk seçimi), COLOR.g = kalınlık çarpanı.
// Işık: saç/tüy için Kajiya-Kay modeli. Parlama tel boyunca bir şerit halinde görünür;
// ikinci, renkli ve kaymış parlama telin içinden geçip dönen ışıktır (altın tüyün sıcak parıltısı).
shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform float width = 0.000075;
uniform vec3 root_color : source_color = vec3(0.36, 0.19, 0.06);
uniform vec3 tip_color : source_color = vec3(0.96, 0.77, 0.47);
uniform sampler2D strand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_mix = 0.0;
uniform float tex_var = 0.0;
uniform float spec1 = 0.22;
uniform float spec2 = 0.35;

varying float sid;
varying float st;
varying vec3 sdir_v;

void vertex() {
	vec3 dir = normalize(NORMAL);
	vec3 to_cam = CAMERA_POSITION_WORLD - VERTEX;
	vec3 side = normalize(cross(dir, to_cam));
	float w = width * COLOR.g * (1.0 - UV.y * 0.85);
	VERTEX += side * UV.x * w;
	NORMAL = normalize(to_cam - dir * dot(to_cam, dir));
	sid = COLOR.r;
	st = UV.y;
	sdir_v = (VIEW_MATRIX * vec4(dir, 0.0)).xyz;
}

void fragment() {
	vec3 c = mix(root_color, tip_color, smoothstep(0.0, 0.85, st));
	// tel tel doğal renk farkı: çoğu bal rengi, bazıları açık krem, bazıları kızılımsı
	float h = fract(sid * 13.7);
	c *= 0.82 + 0.3 * h;
	c = mix(c, vec3(0.98, 0.88, 0.66), step(0.86, fract(sid * 7.13)) * 0.6 * st);
	c = mix(c, c * vec3(1.08, 0.82, 0.62), step(0.9, fract(sid * 3.71)) * 0.5);
	vec2 suv = vec2(fract(sid * 17.31), fract(sid * 5.73) * 0.85 + st * 0.15);
	vec3 tcol = texture(strand_tex, suv).rgb;
	c *= mix(1.0, dot(tcol, vec3(0.3333)) / 0.54, tex_var);
	c = mix(c, tcol * (0.85 + 0.25 * st), tex_mix);
	// kök tarafı diğer tüylerin gölgesinde kalır
	ALBEDO = c * mix(0.6, 1.0, smoothstep(0.0, 0.5, st));
	ROUGHNESS = 0.6;
}

void light() {
	vec3 T = normalize(sdir_v);
	vec3 H = normalize(LIGHT + VIEW);
	float tl = dot(T, LIGHT);
	// sarma ışık: tel her yönden biraz ışık alır
	float diff = clamp(mix(0.25, 1.0, sqrt(max(0.0, 1.0 - tl * tl))) * (dot(NORMAL, LIGHT) * 0.5 + 0.5), 0.0, 1.0);
	DIFFUSE_LIGHT += diff * ATTENUATION * LIGHT_COLOR / PI;
	float th1 = dot(T, H) + 0.06;
	float th2 = dot(T, H) - 0.10;
	float s1 = pow(max(0.0, sqrt(max(0.0, 1.0 - th1 * th1))), 90.0);
	float s2 = pow(max(0.0, sqrt(max(0.0, 1.0 - th2 * th2))), 22.0);
	vec3 spec = vec3(spec1) * s1 + ALBEDO * spec2 * s2;
	SPECULAR_LIGHT += spec * ATTENUATION * LIGHT_COLOR / PI * clamp(dot(NORMAL, LIGHT) + 0.4, 0.0, 1.0);
}
