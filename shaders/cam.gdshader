shader_type spatial;
// Vitrin camı: hafif yeşil-mavi cam. Yana doğru baktıkça yansıma artar (Fresnel).
// Yansıma: yukarı bakan açılarda gökyüzü, aşağıda sokak tonu (mobilde de çalışan sahte yansıma) + ince lekeler.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.62, 0.78, 0.8);
uniform vec3 sky : source_color = vec3(0.78, 0.88, 0.98);
uniform vec3 street : source_color = vec3(0.22, 0.24, 0.26);
uniform float base_alpha = 0.14;
uniform float edge_alpha = 0.75;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 refl = mix(street, sky, smoothstep(-0.15, 0.35, r.y));
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float smudge = vnoise(wp.xy * 3.0 + wp.z * 2.0) * vnoise(wp.zy * 7.0);
	float k = clamp(fres * 1.6 + 0.12, 0.0, 1.0);
	ALBEDO = mix(tint * 0.35, refl, k);
	ALPHA = clamp(mix(base_alpha, edge_alpha, fres * 2.0) + smudge * 0.05, 0.0, 0.9);
	METALLIC = 0.0;
	ROUGHNESS = 0.03 + smudge * 0.1;
	SPECULAR = 1.0;
}
