shader_type spatial;
uniform vec3 backing : source_color = vec3(0.12, 0.35, 0.38);
uniform float phase = 0.0;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float height = 1.0 - UV.y;
	float spread = 0.45 + 0.55 * sin(UV.x * PI);
	float ripple = sin(local.x * 37.0 + TIME * 0.9 + phase + 1.7 * sin(local.y * 16.0 + TIME * 0.4));
	float light = (0.12 + 1.45 * height * height) * spread;
	ALBEDO = backing * (0.46 + light);
	ROUGHNESS = 0.76;
	EMISSION = backing * light * (0.75 + 0.10 * ripple);
}
