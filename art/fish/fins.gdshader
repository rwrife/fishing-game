shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 base = texture(atlas, UV);
	float edge = 1.0 - abs(dot(VIEW, NORMAL));
	ALBEDO = base.rgb * 0.76;
	BACKLIGHT = base.rgb * (0.46 - 0.27 * base.a);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.56;
	ROUGHNESS = 0.46;
	SPECULAR = 0.23;
	ALPHA = mix(base.a, 1.0, 0.44 * edge);
}
