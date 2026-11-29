shader_type spatial;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D finish : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz / 0.6;
	vec2 edges = 0.5 - abs(fract(p) - 0.5);
	float distance_to_edge = min(edges.x, edges.y);
	float joint = 1.0 - smoothstep(0.001, 0.003 + fwidth(distance_to_edge), distance_to_edge);
	vec2 uv = world.xz * 0.47;
	float grain = texture(finish, uv).r;
	vec3 mineral = texture(stone, uv).rgb;
	float neutral = dot(mineral, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(mix(vec3(neutral), mineral, 0.42) * vec3(0.55, 0.56, 0.55), vec3(0.14, 0.13, 0.12), joint * 0.38);
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = 0.23;
	ROUGHNESS = mix(0.20 + 0.24 * grain, 0.78, joint);
	SPECULAR = 0.48;
}
