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
	vec3 zenith = mix(vec3(0.105, 0.367, 0.703), vec3(0.24, 0.31, 0.50), weather.z);
	vec3 sky_color = mix(horizon, zenith, 1.0 - exp(-h * 6.2));
	vec2 drift = vec2(-TIME * 0.00071, TIME * 0.00012);
	vec2 uv = EYEDIR.xz * 0.035 / (h + 0.056) + drift;
	vec2 vapor = texture(noise_map, uv).rg;
	vec2 detail = texture(noise_map, uv * 3.37 + vapor * 0.077 + drift, -0.5).rg;
	float cloud = dot(vapor, vec2(0.64, 0.19)) + dot(detail, vec2(0.14, 0.03));
	float density = smoothstep(0.503, 0.707, cloud + weather.y * 0.18);
	float shadow = texture(noise_map, uv + sun.xz * 0.019).r;
	float rim = smoothstep(-0.12, 0.17, vapor.r - shadow + detail.r * 0.22 - 0.11);
	vec3 underside = mix(vec3(0.69, 0.76, 0.86), vec3(0.61, 0.45, 0.46), weather.z);
	vec3 highlight = sun_color * (1.01 + 0.24 * rim + 0.19 * pow(s, 6.0));
	vec3 banks = mix(underside, highlight, clamp(rim + 0.22 - (cloud - 0.51) * 1.8, 0.0, 1.0));
	sky_color = mix(sky_color, banks, density * smoothstep(0.035, 0.12, h));
	float glow = 0.31 * pow(s, 9.0) + 0.94 * pow(s, 240.0);
	sky_color += sun_color * sun_color * glow * (1.0 - density * 0.48);
	sky_color += sun_color * 4.0 * smoothstep(0.99994, 0.999984, s);
	float shower = 1.21 - 0.49 * cloud - h * 0.27 - 0.14 * shadow;
	sky_color = mix(sky_color, haze * mix(1.0, shower, smoothstep(0.0, 0.19, h)), weather.y);
	sky_color = mix(sky_color, haze * 1.03, weather.x * 0.83);
	COLOR = mix(haze, sky_color, smoothstep(0.0, 0.039, h));
}
