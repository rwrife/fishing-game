shader_type sky;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
uniform vec3 weather;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 horizon = mix(vec3(0.88, 0.94, 0.99), vec3(1.16, 0.60, 0.27), weather.z);
	vec3 zenith = mix(vec3(0.20, 0.49, 0.82), vec3(0.19, 0.26, 0.5), weather.z);
	vec3 sky_color = mix(horizon, zenith, pow(h, 0.45));
	vec2 uv = EYEDIR.xz * 0.055 / (h + 0.04) + vec2(TIME * 0.001, 0.0);
	float cloud = texture(noise_map, uv).r * 0.65 + texture(noise_map, uv * 2.3).r * 0.24 + texture(noise_map, uv * 1.3).g * 0.11;
	sky_color = mix(sky_color, horizon * 1.2, smoothstep(0.51, 0.68, cloud));
	float s = max(0.0, dot(EYEDIR, sun));
	sky_color += vec3(1.0, 0.81, 0.49) * (0.64 * pow(s, 46.0) + 0.69 * smoothstep(0.99982, 0.99987, s));
	sky_color = mix(sky_color, vec3(0.43, 0.52, 0.6) * (0.74 + 0.63 * cloud), weather.y);
	COLOR = mix(sky_color, vec3(0.8, 0.86, 0.89), weather.x * 0.77);
}
