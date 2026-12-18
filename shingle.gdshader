shader_type spatial;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : repeat_enable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 p = point.xz;
	vec3 wash = texture(noise_map, p * 0.109).rgb - 0.5;
	float submerged = smoothstep(0.0, 0.19, -point.y);
	float wet = 1.0 - smoothstep(0.033, 0.128, point.y + wash.g * 0.13);
	float path = 1.0 - smoothstep(0.31, 0.94, COLOR.r);
	float drift = wash.r + 0.45 * wash.b - path * 0.12 + wet * 0.29;
	float shingle = max(submerged, smoothstep(-0.16, 0.13, drift));
	vec2 sand_uv = p * 0.93 + wash.rg * 0.031;
	// Match the submerged apron to the creek bed as the point slopes out of sight.
	float shade = texture(noise_map, p * 0.043).r;
	vec2 gravel_uv = p * 1.51 + shade * 0.076;
	vec3 dirt = texture(sand, sand_uv).rgb * vec3(0.98, 0.95, 0.88);
	vec3 stones = vec3(0.86, 0.78, 0.66) * (1.0 - wet * 0.34);
	vec3 bed = vec3(1.33, 1.09, 0.89) * (0.68 + shade * 0.46);
	bed *= mix(vec3(1.0), vec3(0.48, 0.64, 0.56), smoothstep(0.0, 3.0, p.x));
	stones = mix(stones, bed, submerged) * texture(gravel, gravel_uv).rgb;
	float ao = texture(contact, p / 6.4 + 0.5).r;
	ALBEDO = mix(dirt * (1.0 - wet * 0.45), stones, shingle) * ao * (0.97 + wash.g * 0.34);
	NORMAL_MAP = mix(texture(sand_normal, sand_uv).rgb, texture(gravel_normal, gravel_uv).rgb, shingle);
	ROUGHNESS = mix(0.91, 0.41 + wash.b * 0.32, wet * (1.0 - submerged));
	SPECULAR = 0.24;
}
