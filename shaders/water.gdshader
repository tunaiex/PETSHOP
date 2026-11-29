shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Su hacmi: kirlendikçe bulanıklaşır ve yeşile/kahveye döner.
uniform vec3 clean_color : source_color = vec3(0.55, 0.85, 0.9);
uniform vec3 dirty_color : source_color = vec3(0.35, 0.42, 0.18);
uniform float dirt = 0.0;
uniform vec2 current_dir = vec2(-0.94, 0.34);
uniform float flow = 0.45;
varying vec2 water_xy;
uniform bool is_surface = false;

void vertex() {
	water_xy = VERTEX.xz;
	if (is_surface) {
		VERTEX.y += flow * (sin(dot(water_xy, current_dir) * 18.0 - TIME * 1.6) * 0.004 + cos(water_xy.y * 22.0 - TIME * 1.3) * 0.002);
	}
}

void fragment() {
	float d = clamp(dirt / 100.0, 0.0, 1.0);
	vec3 col = mix(clean_color, dirty_color, smoothstep(0.2, 0.9, d));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col;
	if (is_surface) {
		ALPHA = 0.08 + 0.48 * fres;
		ROUGHNESS = 0.02;
		SPECULAR = 1.0;
		vec2 slope = current_dir * cos(dot(water_xy, current_dir) * 18.0 - TIME * 1.6) * 0.06;
		slope.y -= sin(water_xy.y * 22.0 - TIME * 1.3) * 0.03;
		NORMAL_MAP = vec3(0.5 + flow * slope, 1.0);
	} else {
		ALPHA = 0.05 + d * 0.55 + fres * 0.06;
		ROUGHNESS = 0.1;
		SPECULAR = 0.3;
	}
	EMISSION = col * 0.008;
}
