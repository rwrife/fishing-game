shader_type spatial;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, repeat_enable;
uniform sampler2D earth_normal : hint_normal, repeat_enable;
uniform sampler2D noise_map : repeat_enable;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	float wet = smoothstep(-0.27, 0.34, point.y);
	float shade = texture(noise_map, UV * 0.043).r;
	vec2 uv = UV * 1.51 + shade * 0.076;
	vec3 pebbles = texture(gravel, uv).rgb * vec3(1.33, 1.09, 0.89);
	vec3 dirt = texture(earth, uv * 0.66).rgb * vec3(0.8, 0.87, 0.69);
	vec2 drift = vec2(TIME * 0.045, TIME * 0.013);
	float beam = texture(noise_map, UV * 0.19 + drift).r + texture(noise_map, UV * 0.24 - drift).r;
	float caustic = 1.0 - smoothstep(0.0, 0.15, abs(beam - 1.0));
	ALBEDO = mix(pebbles, dirt, wet) * (0.68 + shade * 0.46 + 0.18 * caustic * (1.0 - wet));
	ALBEDO *= 1.0 - 0.61 * smoothstep(25.0, 64.0, length(point.xz));
	NORMAL_MAP = mix(texture(gravel_normal, uv).rgb, texture(earth_normal, uv * 0.66).rgb, wet);
	ROUGHNESS = 0.9;
}
