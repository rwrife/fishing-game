shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float clock;
varying vec3 point;

void vertex() {
	point = VERTEX;
	float sway = sin(1.21 * clock + VERTEX.x * 1.8 + VERTEX.z);
	VERTEX.x += sway * (0.034 * COLOR.g * COLOR.g + 0.015 * COLOR.b);
	VERTEX.y += COLOR.b * (0.008 * sin(2.31 * clock + VERTEX.z * 4.0 + VERTEX.x) - 0.018 * (1.0 - COLOR.r));
}

void fragment() {
	vec2 uv = vec2(point.x, point.z + point.y);
	vec2 clump = texture(noise_map, uv * 0.56).rg;
	vec2 scale = mix(vec2(3.7, 0.54), vec2(1.83, 1.72), COLOR.b);
	vec2 shoots = texture(noise_map, uv * scale + clump * 0.072, -0.65).rg;
	float cover = shoots.r + (clump.r - 0.5) * 0.52 + 0.14 * COLOR.r;
	if (cover < 0.24 + 0.315 * COLOR.b + 0.11 * COLOR.g) { discard; }
	vec3 tips = mix(vec3(0.43, 0.45, 0.32), vec3(0.31, 0.36, 0.16), COLOR.b);
	float leaf = smoothstep(0.32, 1.01, cover * 0.58 + shoots.g * 0.61 + COLOR.r * 0.26);
	ALBEDO = mix(vec3(0.074, 0.116, 0.049), tips, leaf);
	ALBEDO *= 0.64 + clump.g * 0.48 + COLOR.g * 0.23;
	ALBEDO *= mix(vec3(0.61, 0.82, 0.69), vec3(1.29, 1.03, 0.75), clump.r * COLOR.b + 0.35 * (1.0 - COLOR.b));
	ROUGHNESS = mix(0.91, 0.64, COLOR.b);
	SPECULAR = mix(0.06, 0.21, COLOR.b);
	BACKLIGHT = ALBEDO * (0.39 - 0.3 * COLOR.b);
}
