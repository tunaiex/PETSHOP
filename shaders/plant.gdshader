shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color = vec3(0.12, 0.29, 0.10);
uniform vec3 tip_color : source_color = vec3(0.39, 0.65, 0.19);
uniform float sway = 1.0;
uniform bool broadleaf = false;
varying float leaf_phase;

void vertex() {
	leaf_phase = UV2.x * TAU;
	vec3 wp = NODE_POSITION_WORLD;
	float current = TIME * 0.95 + dot(wp.xz, vec2(2.3, 1.5));
	float tip = UV.y * UV.y * sway;
	VERTEX.x += tip * (0.011 * sin(current + UV.y * 1.15) + 0.004 * sin(current * 1.6 + leaf_phase));
	VERTEX.z += tip * 0.006 * sin(current * 0.82 + leaf_phase + UV.y * 2.0);
}

float speckle(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 seeds = dot(cell, vec2(127.1, 311.7)) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 samples = fract(sin(seeds) * 43758.5453);
	return mix(mix(samples.x, samples.y, f.x), mix(samples.z, samples.w, f.x), f.y);
}

void fragment() {
	float lateral = abs(UV.x - 0.5) * 2.0;
	float phase = broadleaf ? UV.y * 13.0 - lateral * (1.1 + 0.7 * lateral) + 0.12 * sin(UV.y * 24.0 + leaf_phase) : UV.x * 8.0 + 0.08 * sin(UV.y * 8.0 + leaf_phase);
	float vein_distance = abs(fract(phase + 0.5) - 0.5);
	float vein = (1.0 - smoothstep(0.025, 0.11 + fwidth(phase), vein_distance)) * (1.0 - smoothstep(0.18, 0.7, fwidth(phase)));
	float spine = 1.0 - smoothstep(0.025, 0.12 + fwidth(lateral), lateral);
	float mottling = sin(UV.y * 19.0 + sin(UV.x * 6.0 + leaf_phase)) * 0.04;
	vec3 tissue = mix(base_color, tip_color, 0.18 + 0.56 * UV.y + mottling);
	ALBEDO = tissue * (0.79 + 0.13 * sin(leaf_phase) + vein * 0.13) + tip_color * spine * 0.19;
	float pigment = speckle(UV * vec2(7.0, 28.0) + leaf_phase);
	float aging = smoothstep(0.65, 0.94, pigment) * (0.05 + lateral * 0.23);
	ALBEDO = mix(ALBEDO * (0.79 + pigment * 0.24), ALBEDO * vec3(1.18, 0.74, 0.46), aging);
	ROUGHNESS = 0.43 + lateral * 0.14;
	SPECULAR = 0.37;
	BACKLIGHT = ALBEDO * (0.30 - 0.12 * spine);
}
