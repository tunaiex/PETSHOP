shader_type sky;
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;
uniform float daylight = 1.0;
uniform float cloud_light = 1.0;
uniform float dusk = 0.0;

void sky() {
	vec3 sky = texture(panorama, SKY_COORDS).rgb;
	float luminance = dot(sky, vec3(0.2126, 0.7152, 0.0722));
	sky = mix(vec3(luminance), sky, cloud_light) * (0.3 + 0.55 * cloud_light);
	float horizon = pow(1.0 - max(EYEDIR.y, 0.0), 3.0);
	vec3 sunset = mix(vec3(0.48, 0.49, 0.62), vec3(1.45, 0.68, 0.35), horizon);
	vec3 night = vec3(0.009, 0.017, 0.038) * (0.6 + min(luminance, 2.0));
	COLOR = mix(night, sky * mix(vec3(1.0), sunset, dusk), daylight);
}
