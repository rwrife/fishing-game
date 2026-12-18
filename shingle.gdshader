shader_type spatial;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : repeat_enable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float sunlight;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 p = point.xz;
	vec3 wash = texture(noise_map, p * 0.109).rgb - 0.5;
	float submerged = smoothstep(0.0, 0.19, -point.y);
	float wet = 1.0 - smoothstep(0.036, 0.175, point.y + wash.g * 0.13);
	float path = 1.0 - smoothstep(0.31, 0.94, COLOR.r);
	float drift = wash.r + 0.45 * wash.b - path * 0.12 + wet * 0.29;
	float shingle = max(submerged, smoothstep(-0.26, 0.22, drift));
	vec2 sand_uv = p * 0.93 + wash.rg * 0.031;
	// Match the submerged apron to the creek bed as the point slopes out of sight.
	vec2 shade = texture(noise_map, p * 0.053).rg;
	vec2 gravel_uv = p * 0.71 + shade * 0.063;
	vec3 dirt = texture(sand, sand_uv).rgb * vec3(0.98, 0.95, 0.88);
	vec3 stones = vec3(0.86, 0.78, 0.66) * (1.0 - wet * 0.34);
	float silt = smoothstep(0.47, 0.79, texture(noise_map, p * 0.41 + wash.rg * 0.09).g + 0.18 * wet);
	shingle *= 1.0 - silt * 0.84 * (1.0 - smoothstep(0.04, 0.31, -point.y));
	vec2 current = vec2(-0.126, 0.027) * clock;
	vec2 bend = texture(waves, p * 0.09 + current).rg;
	float caustic = texture(waves, p * 0.121 + current * 0.67 + bend * 0.032).b;
	vec3 bed = vec3(1.08, 1.03, 0.91) * (0.58 + shade.x * 0.65);
	bed *= 0.68 + caustic * 0.72 * sunlight * (1.0 - smoothstep(0.0, 1.25, -point.y));
	stones = mix(stones, bed, submerged) * texture(gravel, gravel_uv).rgb;
	float ao = texture(contact, p / 6.4 + 0.5).r;
	ALBEDO = mix(dirt * (1.0 - wet * 0.45), stones, shingle) * ao * (0.97 + wash.g * 0.34);
	NORMAL_MAP = mix(texture(sand_normal, sand_uv).rgb, texture(gravel_normal, gravel_uv).rgb, shingle);
	ROUGHNESS = mix(0.91, 0.41 + wash.b * 0.32, wet * (1.0 - submerged));
	SPECULAR = 0.24;
}
