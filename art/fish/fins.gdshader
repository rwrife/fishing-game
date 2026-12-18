shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	vec3 bump = texture(relief, UV).rgb;
	float ray = smoothstep(0.06, 0.38, length(bump.rg - 0.5));
	float root = fract((UV.y * 1024.0 - 640.0) / 192.0);
	ALBEDO = base;
	BACKLIGHT = base * 0.52;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = 0.64;
	ROUGHNESS = 0.39;
	SPECULAR = 0.35;
	ALPHA = min(1.0, 0.68 + 0.29 * root + 0.24 * ray);
}
