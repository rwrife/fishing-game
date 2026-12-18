shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
varying float water_y;

void vertex() {
	water_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec4 base = texture(atlas, UV);
	float edge = 1.0 - abs(dot(VIEW, NORMAL));
	ALBEDO = base.rgb * 0.81;
	BACKLIGHT = base.rgb * (0.59 - 0.44 * base.a);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.56;
	ROUGHNESS = 0.5 - 0.127 * base.a;
	SPECULAR = 0.19 + 0.057 * base.a;
	ALPHA = mix(base.a, 1.0, 0.44 * edge) * (1.0 - smoothstep(0.0, 0.17, -water_y));
}
