shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	vec3 bump = texture(relief, UV).rgb;
	float luma = dot(base, vec3(0.21, 0.72, 0.07));
	ALBEDO = mix(base, vec3(luma), 0.14) * (0.82 - 0.16 * luma);
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = 0.72;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glint = smoothstep(0.022, 0.14, length(bump.rg - 0.5));
	ROUGHNESS = 0.4 - 0.18 * glint;
	METALLIC = 0.055;
	SPECULAR = 0.27 + 0.11 * glint;
	EMISSION = vec3(0.021, 0.039, 0.053) * edge * edge;

	// The inset in the upper left of each atlas is the cornea and iris.
	if (UV.x < 0.14 && UV.y < 0.207) {
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float sky = smoothstep(0.12, 0.31, reflected.y) * (1.0 - smoothstep(0.53, 0.91, reflected.y));
		float sun = smoothstep(0.975, 0.999, dot(reflected, vec3(0.38, 0.78, 0.497)));
		EMISSION = vec3(0.043, 0.069, 0.092) * sky + sun * vec3(0.88, 0.92, 1.0);
		ROUGHNESS = 0.105;
		SPECULAR = 0.42;
		METALLIC = 0.0;
	}
}
