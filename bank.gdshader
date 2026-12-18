shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D diffuse : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D growth : filter_linear_mipmap, repeat_enable;
uniform bool vegetation;
uniform bool bleached;
varying vec3 point;
varying float variation;
varying float upward;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	variation = 0.5 + 0.5 * sin(dot(MODEL_MATRIX[3].xz, vec2(3.81, 1.92)));
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && point.y < 0.0) { discard; }
	vec3 base = texture(diffuse, UV).rgb;
	vec2 patch_uv = point.xz + point.y * vec2(0.41, -0.81);
	vec3 fleck = texture(growth, patch_uv * 0.33).rgb;
	float damp = 1.0 - smoothstep(0.01, 0.21, point.y + (fleck.g - 0.5) * 0.13);
	vec3 tint = mix(vec3(0.76, 0.85, 0.91), vec3(1.04, 1.0, 0.86), variation);
	ALBEDO = base * tint * (1.0 - damp * 0.45);
	if (bleached) { ALBEDO = ALBEDO * vec3(1.33, 1.41, 1.53) + vec3(0.078, 0.064, 0.048); }
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = mix(0.87, 0.34, damp);
	SPECULAR = 0.26;
	if (vegetation) {
		ALBEDO *= vec3(0.98, 0.95, 0.78) * (0.58 + 0.55 * smoothstep(0.1, 1.4, point.y));
		BACKLIGHT = ALBEDO * vec3(0.45, 0.41, 0.19);
	} else {
		// Moss follows damp crevices and the upper faces of fallen timber, not the submerged band.
		float cover = dot(fleck, vec3(0.66, 0.31, 0.18)) + 0.23 * upward + (0.5 - base.g) * 0.15;
		float moss = smoothstep(0.77, 0.99, cover) * smoothstep(0.0, 0.105, point.y);
		moss *= 1.0 - smoothstep(0.59, 1.6, point.y);
		vec3 pile = mix(vec3(0.095, 0.139, 0.051), vec3(0.33, 0.366, 0.136), fleck.g);
		ALBEDO = mix(ALBEDO, pile * (0.51 + base.g + 0.31 * fleck.b), moss * 0.91);
		ROUGHNESS = mix(ROUGHNESS, 0.95, moss);
	}
}
