shader_type sky;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
uniform vec3 sun_color : source_color;
uniform vec3 haze : source_color;
uniform vec3 weather;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float s = max(0.0, dot(EYEDIR, sun));
	vec3 horizon = mix(haze * vec3(1.32, 1.2, 1.13), sun_color * sun_color * vec3(1.2, 0.97, 0.94), weather.z);
	vec3 zenith = mix(vec3(0.13, 0.40, 0.75), vec3(0.23, 0.32, 0.53), weather.z);
	vec3 sky_color = mix(horizon, zenith, 1.0 - exp(-h * 5.1));
	vec2 uv = EYEDIR.xz * 0.032 / (h + 0.045) + vec2(-TIME * 0.00085, 0.0);
	vec2 cumulus = texture(noise_map, uv).rg;
	float mist = texture(noise_map, uv * 3.7 + cumulus * 0.06).r;
	float cloud = dot(cumulus, vec2(0.61, 0.26)) + mist * 0.13;
	float density = smoothstep(0.48, 0.68, cloud + weather.y * 0.16);
	vec3 shade = mix(vec3(0.69, 0.77, 0.86), vec3(0.59, 0.41, 0.44), weather.z);
	sky_color = mix(sky_color, mix(horizon * 1.15, shade, smoothstep(0.55, 0.82, cloud)), density);
	sky_color += sun_color * sun_color * (0.39 * pow(s, 9.0) + 1.12 * pow(s, 210.0));
	sky_color += sun_color * 4.0 * smoothstep(0.99992, 0.99998, s);
	sky_color = mix(sky_color, haze * (1.21 - 0.71 * cloud - h * 0.27), weather.y);
	sky_color = mix(sky_color, haze * 1.03, weather.x * 0.83);
	COLOR = mix(haze, sky_color, smoothstep(0.0, 0.039, h));
}
