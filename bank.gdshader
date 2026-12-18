shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D diffuse : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool vegetation;
uniform bool bleached;
varying vec3 point;
varying float variation;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	variation = 0.5 + 0.5 * sin(dot(MODEL_MATRIX[3].xz, vec2(3.81, 1.92)));
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && point.y < 0.0) { discard; }
	vec3 base = texture(diffuse, UV).rgb;
	float damp = 1.0 - smoothstep(0.018, 0.17 + base.g * 0.12, point.y);
	vec3 tint = mix(vec3(0.76, 0.85, 0.91), vec3(1.04, 1.0, 0.86), variation);
	ALBEDO = base * tint * (1.0 - damp * 0.45);
	if (bleached) { ALBEDO = ALBEDO * vec3(1.44, 1.56, 1.78) + vec3(0.094, 0.082, 0.064); }
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = mix(0.87, 0.34, damp);
	SPECULAR = 0.26;
	if (vegetation) {
		ALBEDO *= vec3(0.98, 0.95, 0.78) * (0.58 + 0.55 * smoothstep(0.1, 1.4, point.y));
		BACKLIGHT = ALBEDO * vec3(0.45, 0.41, 0.19);
	}
}
