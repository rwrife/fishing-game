shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

void vertex() {
	vec3 p = VERTEX;
	float gust = sin(p.x * 2.3 + TIME * 1.8) * cos(p.z * 3.1 + TIME * 0.7);
	float mat = smoothstep(0.27, 0.88, sin(p.x * 5.62 + p.z * 2.9) * cos(p.z * 8.39));
	float tip = max(0.0, p.y - 0.078) * mat * 0.48;
	VERTEX.y -= tip;
	VERTEX.xz += vec2(0.88, 0.33) * tip;
	VERTEX.x += (gust * 0.018 + 0.003 * sin(TIME * 4.3 + p.y * 12.0)) * UV.y * UV.y;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = COLOR.rgb * mix(0.68, 0.92, UV.y);
	BACKLIGHT = ALBEDO * vec3(0.42, 0.45, 0.19);
	ROUGHNESS = 0.92;
	SPECULAR = 0.06;
}
