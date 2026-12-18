shader_type spatial;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 p = point.xz + point.y * vec2(0.47, 0.32);
	vec3 mottling = texture(noise_map, p * 0.26).rgb - 0.5;
	float grit = texture(grain, p * 1.74).r;
	float band = point.y + dot(UV, vec2(-0.18, 0.11)) + 0.033 * mottling.r;
	float seam = smoothstep(0.946, 1.0, sin(72.0 * band)) * smoothstep(-0.02, 0.24, mottling.g);
	float wet = 1.0 - smoothstep(0.048, 0.145, point.y + mottling.b * 0.1);
	vec3 rock = COLOR.rgb * (0.51 + grit * 0.92 + mottling.r * 0.46 + seam * 0.65);
	ALBEDO = rock * vec3(1.03, 1.0, 0.89) * (1.0 - 0.32 * wet);
	ROUGHNESS = mix(0.82, 0.32, wet) + mottling.g * 0.25;
	SPECULAR = 0.32;
	NORMAL_MAP = texture(noise_map, UV * 1.13).rgb;
	NORMAL_MAP_DEPTH = 0.26;
}
