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
	vec2 texture_detail = texture(noise_map, uv * vec2(2.4, 1.83)).rg;
	if (texture_detail.x < 0.27 + 0.13 * COLOR.b) { discard; }
	vec3 fresh = mix(vec3(0.33, 0.42, 0.19), vec3(0.32, 0.41, 0.11), COLOR.b);
	ALBEDO = mix(vec3(0.087, 0.135, 0.047), fresh, COLOR.r * (0.36 + texture_detail.y));
	ROUGHNESS = 0.82 - 0.33 * COLOR.b;
	BACKLIGHT = ALBEDO * 0.36;
}
