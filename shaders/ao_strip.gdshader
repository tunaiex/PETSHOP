shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

// Sahte ortam gölgesi (ambient occlusion) şeridi: köşe birleşimlerinde yumuşak kararma.
// UV.y = 0 köşede (en koyu), 1 uçta (etkisiz). Çarpma karışımı: telefonda da ucuz.
uniform float strength = 0.45;
uniform float power = 1.8;

void fragment() {
	float t = pow(clamp(UV.y, 0.0, 1.0), 1.0 / power);
	float edge = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
	float k = mix(1.0 - strength, 1.0, t);
	k = mix(1.0, k, edge);
	ALBEDO = vec3(k);
}
