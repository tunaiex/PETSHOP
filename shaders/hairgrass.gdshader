shader_type spatial;
render_mode cull_disabled;
uniform vec2 current_dir = vec2(-0.94, 0.34);
uniform float flow = 0.45;
varying float tone;

void vertex() {
	float spin = INSTANCE_CUSTOM.z * TAU;
	mat2 turn = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	float tip = UV.y * UV.y;
	tone = UV2.x;
	// Halı boyunca yavaşça ilerleyen, sağa sola giden çok hafif dalga (deniz çayırı gibi)
	vec2 side = vec2(-current_dir.y, current_dir.x);
	float wave = sin(TIME * 1.05 - INSTANCE_CUSTOM.x * 9.0);
	float flutter = sin(TIME * 2.2 + tone * 7.0 + INSTANCE_CUSTOM.y * 6.0);
	VERTEX.xz += tip * flow * (side * (wave * 0.011 + flutter * 0.0025) + current_dir * 0.004);
}

void fragment() {
	vec3 root = vec3(0.045, 0.12, 0.019);
	vec3 blade = mix(vec3(0.095, 0.32, 0.034), vec3(0.29, 0.50, 0.085), tone);
	ALBEDO = mix(root, blade, smoothstep(0.03, 0.84, UV.y)) * (0.88 + UV.x * 0.12);
	EMISSION = blade * (0.028 + 0.045 * UV.y);
	BACKLIGHT = ALBEDO * 0.32;
	ROUGHNESS = 0.53;
	SPECULAR = 0.28;
}
