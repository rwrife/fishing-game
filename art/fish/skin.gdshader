shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	vec3 bump = texture(relief, UV).rgb;
	ALBEDO = base;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = 0.65;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glint = smoothstep(0.1, 0.48, length(bump.rg - 0.5));
	ROUGHNESS = 0.35 - 0.16 * glint;
	METALLIC = 0.14;
	SPECULAR = 0.39;
	EMISSION = vec3(0.045, 0.066, 0.08) * edge * edge;

	// The inset in the upper left of each atlas is the cornea and iris.
	if (UV.x < 0.14 && UV.y < 0.207) {
		vec2 p = (UV * vec2(1536.0, 1024.0) - 104.0) / 100.0;
		float sky = 1.0 - smoothstep(-0.56, -0.22, p.y + p.x * 0.18);
		vec2 light = p + vec2(0.24, 0.27) + 0.13 * VIEW.xy;
		float shine = 1.0 - smoothstep(0.035, 0.13, length(light));
		EMISSION = vec3(0.073, 0.108, 0.14) * sky + shine * vec3(1.2, 1.3, 1.4);
		ROUGHNESS = 0.085;
		SPECULAR = 0.57;
		METALLIC = 0.0;
	}
}
