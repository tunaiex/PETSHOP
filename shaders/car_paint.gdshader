shader_type spatial;
// Araba boyası: modelin tek dokusundaki adaçayı yeşili gövde rengini istenen renge çevirir.
// Cam, lastik, far gibi gri/siyah/renkli parçalar olduğu gibi kalır.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(0.9);
uniform float metallic_paint = 0.35;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 hsv = rgb2hsv(c);
	float green = smoothstep(0.14, 0.2, hsv.x) * (1.0 - smoothstep(0.38, 0.45, hsv.x));
	float body = green * smoothstep(0.06, 0.14, hsv.y) * smoothstep(0.18, 0.3, hsv.z);
	float lum = dot(c, vec3(0.3, 0.59, 0.11)) / 0.56;      // adaçayı yeşilinin parlaklığına göre
	vec3 painted = paint * clamp(lum, 0.25, 1.4);
	ALBEDO = mix(c, painted, body);
	METALLIC = metallic_paint * body;
	ROUGHNESS = mix(0.6, 0.22, body);
	SPECULAR = 0.5 + 0.3 * body;
}
