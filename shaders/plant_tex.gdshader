shader_type spatial;
render_mode cull_disabled;

// Blender'da yapılan dokulu akvaryum bitkileri (tools/blender/akvaryum_bitkileri.py).
// Köşe rengi: R = yaprağın fazı, G = yaprak boyunca esneklik (dipte 0, uçta 1).
// Bütün bitki akıntıyla boyunun karesi oranında, her yaprak da kendi fazıyla ayrıca salınır.
// Yaprak ince olduğu için arkadan gelen ışığı geçirir (BACKLIGHT).

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 1.0;
uniform float plant_h = 0.3;      // mesh uzayında bitki boyu
uniform float gloss = 0.0;        // anubias gibi mumlu, parlak yapraklar
uniform vec2 current_dir = vec2(-0.94, 0.34);

void vertex() {
	float ph = COLOR.r * TAU;
	float flex = COLOR.g;
	vec3 wp = NODE_POSITION_WORLD;
	float t = TIME * 0.95 + dot(wp.xz, vec2(2.3, 1.5));
	float h = clamp(VERTEX.y / max(plant_h, 0.001), 0.0, 1.4);
	float whole = h * h * sway;
	float leaf = flex * flex * sway;
	vec3 cur = normalize(vec3(current_dir.x, 0.0, current_dir.y));
	vec3 side = vec3(-cur.z, 0.0, cur.x);
	VERTEX += cur * plant_h * (whole * (0.03 + 0.022 * sin(t + h * 1.2)) + leaf * 0.012 * sin(t * 1.7 + ph));
	VERTEX += side * plant_h * (whole * 0.016 * sin(t * 0.82 + ph + h * 2.0) + leaf * 0.01 * cos(t * 1.3 + ph * 1.7));
}

void fragment() {
	vec4 c = texture(leaf_tex, UV);
	vec3 col = c.rgb * tint;
	ALBEDO = col;
	ROUGHNESS = mix(0.5, 0.24, gloss);
	SPECULAR = mix(0.4, 0.6, gloss);
	BACKLIGHT = col * mix(0.5, 0.25, gloss);
}
