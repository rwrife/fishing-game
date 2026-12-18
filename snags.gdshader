shader_type spatial;
render_mode cull_disabled;

uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && point.y < 0.0) { discard; }
	vec2 uv = UV * vec2(1.43, 0.78);
	vec3 grain = texture(bark, uv).rgb;
	vec3 fleck = texture(noise_map, uv * 3.4).rgb;
	float wet = 1.0 - smoothstep(0.06, 0.28, point.y + 0.09 * fleck.r);
	float growth = COLOR.g + 0.51 * texture(noise_map, uv * 0.69).r + 0.33 * fleck.g;
	float moss = smoothstep(0.79, 1.08, growth - 0.14 * max(0.0, point.y - 0.6));
	vec3 wood = mix(grain * vec3(1.51, 1.46, 1.34), vec3(0.71, 0.55, 0.36), COLOR.r);
	vec3 lichen = mix(vec3(0.12, 0.18, 0.055), vec3(0.55, 0.58, 0.19), fleck.r);
	ALBEDO = mix(wood, lichen, moss) * COLOR.b * (1.0 - 0.52 * wet);
	ROUGHNESS = mix(0.83, 0.24, wet);
	NORMAL_MAP = texture(bark_normal, uv).rgb;
}
