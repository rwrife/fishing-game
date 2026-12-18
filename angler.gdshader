shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D skin_color : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_surface : repeat_disable, filter_linear_mipmap;

void fragment() {
	vec2 surface = texture(skin_surface, UV).rg;
	ALBEDO = texture(skin_color, UV).rgb * COLOR.r * vec3(0.92, 0.90, 0.93);
	NORMAL_MAP = texture(skin_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
	BACKLIGHT = vec3(0.13, 0.039, 0.024) * COLOR.r;
	ROUGHNESS = clamp(surface.r - 0.11, 0.48, 0.82);
	SPECULAR = 0.19 + 0.13 * surface.g;
}
