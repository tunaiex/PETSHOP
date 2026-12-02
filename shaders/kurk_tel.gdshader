// Tek tek tüy telleri (üst kat / kılavuz tüyler). Her tel ince bir şerit; şerit her zaman
// kameraya döner, böylece çok az üçgenle gerçek tel görüntüsü verir.
// Köşe verisi: VERTEX = telin orta çizgisi, NORMAL = tel yönü, UV.x = yan (-1/+1), UV.y = kökten uca t,
// COLOR.r = telin rastgele kimliği (renk seçimi), COLOR.g = kalınlık çarpanı.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;

uniform float width = 0.00011;
uniform vec3 root_color : source_color = vec3(0.50, 0.32, 0.16);
uniform vec3 tip_color : source_color = vec3(0.86, 0.66, 0.40);
uniform sampler2D strand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_mix = 0.0;
uniform float tex_var = 0.6;

varying float sid;
varying float st;
varying vec3 sdir;

void vertex() {
	vec3 dir = normalize(NORMAL);
	vec3 to_cam = CAMERA_POSITION_WORLD - VERTEX;
	vec3 side = normalize(cross(dir, to_cam));
	float w = width * COLOR.g * (1.0 - UV.y * 0.8);
	VERTEX += side * UV.x * w;
	// ışık için: tele dik, kameraya bakan normal
	NORMAL = normalize(to_cam - dir * dot(to_cam, dir));
	sid = COLOR.r;
	st = UV.y;
	sdir = dir;
}

void fragment() {
	vec3 c = mix(root_color, tip_color, clamp(st * 1.2, 0.0, 1.0));
	vec2 suv = vec2(fract(sid * 17.31), fract(sid * 5.73) * 0.85 + st * 0.15);
	vec3 tcol = texture(strand_tex, suv).rgb;
	c *= mix(0.85 + 0.3 * fract(sid * 13.7), dot(tcol, vec3(0.3333)) / 0.54, tex_var);
	c = mix(c, tcol * (0.85 + 0.25 * st), tex_mix);
	// köke yakın kısım diğer tüylerin gölgesinde kalır
	ALBEDO = c * mix(0.5, 1.05, smoothstep(0.0, 0.5, st));
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.3;
}
