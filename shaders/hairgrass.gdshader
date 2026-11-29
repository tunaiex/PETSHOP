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
	float wave = sin(TIME * 1.6 - INSTANCE_CUSTOM.x * 8.0 + UV.y * 0.6);
	float flutter = sin(TIME * 2.65 + tone * 7.0 + INSTANCE_CUSTOM.y * 4.0);
	// Instance bases have scale only. Both ripples and blades use tank-local axes.
	VERTEX.xz += tip * flow * (current_dir * (0.013 + wave * 0.011) +
		vec2(-current_dir.y, current_dir.x) * flutter * 0.0035);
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
