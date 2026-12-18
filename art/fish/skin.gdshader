shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
varying float water_y;

void vertex() {
	water_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	vec3 bump = texture(relief, UV).rgb;
	float luma = dot(base, vec3(0.21, 0.72, 0.07));
	ALBEDO = mix(base, vec3(luma), 0.11) * (0.81 - 0.16 * luma);
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = 0.72;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glint = smoothstep(0.028, 0.193, length(bump.rg - 0.5));
	ROUGHNESS = 0.36 - 0.18 * glint;
	METALLIC = 0.07;
	SPECULAR = 0.27 + 0.19 * glint;
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float height = reflected.y + 0.48 * (bump.g - 0.5);
	// A continuous wet film reflects the horizon across the individual scales.
	float sky = smoothstep(0.09, 0.32, height) * (1.0 - smoothstep(0.43, 0.93, height));
	float fresnel = edge * edge;
	vec3 pearl = mix(vec3(0.91, 0.68, 0.42), vec3(0.26, 0.71, 0.93), smoothstep(-0.6, 0.65, reflected.x));
	EMISSION = vec3(0.054, 0.075, 0.103) * (fresnel + sky * (0.23 + 0.46 * glint));
	EMISSION += pearl * glint * (0.015 + 0.093 * fresnel) * luma;

	// The inset in the upper left of each atlas is the cornea and iris.
	if (UV.x < 0.14 && UV.y < 0.207) {
		float ripple = smoothstep(0.26, 0.31, height) * (1.0 - smoothstep(0.31, 0.36, height));
		EMISSION = vec3(0.052, 0.081, 0.11) * (sky + 0.6 * ripple + fresnel);
		ROUGHNESS = 0.12;
		SPECULAR = 0.57;
		CLEARCOAT = 0.91;
		CLEARCOAT_ROUGHNESS = 0.13;
		METALLIC = 0.0;
	}
	float depth = smoothstep(0.0, 0.31, -water_y);
	ALBEDO = mix(ALBEDO, vec3(0.083, 0.135, 0.102), depth * 0.84);
	EMISSION *= 1.0 - depth;
	SPECULAR *= 1.0 - depth;
}
