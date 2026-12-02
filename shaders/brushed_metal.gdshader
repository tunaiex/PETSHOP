shader_type spatial;

// Akvaryum çerçevesi, kapak ve alt bant: fırçalanmış, koyu eloksal alüminyum.
// Fırça izleri parçanın boyunca uzanan ince çizgiler (dünya koordinatında, dokusuz);
// izler pürüzlülüğü de değiştirir: yansıma çizgi çizgi kırılır. Ortam yansıması dükkândaki
// ReflectionProbe'dan gelir.

uniform vec3 base_color : source_color = vec3(0.16, 0.16, 0.175);
uniform float metal = 0.8;
uniform float rough = 0.3;
uniform float brush = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 an = abs(wnrm);
	// izler yatay: üst/alt yüzde x boyunca, yan yüzlerde yatay doğrultuda
	vec2 uv = an.y > 0.6 ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
	float lines = vnoise(vec2(uv.x * 7.0, uv.y * 1400.0)) * 0.6 + vnoise(vec2(uv.x * 25.0, uv.y * 3800.0)) * 0.4;
	float smudge = vnoise(uv * 9.0);
	// uzak/ekranda çok küçükken çizgiler titremesin
	float fade = 1.0 - smoothstep(0.15, 0.7, fwidth(uv.y * 1400.0));
	float b = mix(0.5, lines, fade * brush);
	ALBEDO = base_color * (0.88 + 0.24 * b) * (0.94 + 0.12 * smudge);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (b - 0.5) * 0.18 + (smudge - 0.5) * 0.08, 0.12, 0.6);
	SPECULAR = 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ROUGHNESS *= 1.0 - fres * 0.5;
}
