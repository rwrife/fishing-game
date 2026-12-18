shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float clock;
varying vec3 point;

void vertex() {
	point = VERTEX;
	float sway = sin(1.53 * clock + VERTEX.x * 1.8 + VERTEX.z);
	VERTEX.x += 0.052 * sway * (COLOR.g * COLOR.g + COLOR.b);
	VERTEX.y += 0.006 * COLOR.b * sin(2.31 * clock + VERTEX.z * 4.0 + VERTEX.x);
}

void fragment() {
	vec2 uv = vec2(point.x, point.z + point.y);
	vec2 texture_detail = texture(noise_map, uv * vec2(2.4, 1.83), -0.7).rg;
	float clump = texture(noise_map, uv * 0.45, -1.0).g;
	if (texture_detail.x + 0.33 * clump < 0.36 + 0.23 * COLOR.b) { discard; }
	vec3 fresh = mix(vec3(0.39, 0.42, 0.24), vec3(0.31, 0.38, 0.095), COLOR.b);
	float density = COLOR.r * (0.29 + texture_detail.y) + (clump - 0.5) * 0.88;
	ALBEDO = mix(vec3(0.088, 0.14, 0.067), fresh, clamp(density, 0.0, 1.0));
	ALBEDO *= mix(1.0, 0.62 + 0.54 * texture_detail.x, COLOR.b);
	ROUGHNESS = 0.82 - 0.33 * COLOR.b;
	BACKLIGHT = ALBEDO * 0.36;
}
