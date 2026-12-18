shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

void vertex() {
	vec3 p = VERTEX;
	float gust = sin(p.x * 2.3 + TIME * 1.8) * cos(p.z * 3.1 + TIME * 0.7);
	VERTEX.x += (gust * 0.018 + 0.003 * sin(TIME * 4.3 + p.y * 12.0)) * UV.y * UV.y;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = COLOR.rgb * (1.0 + 0.15 * smoothstep(0.4, 0.5, 0.5 - abs(UV.x - 0.5)));
	BACKLIGHT = ALBEDO * vec3(0.68, 0.67, 0.25);
	ROUGHNESS = 0.83;
	SPECULAR = 0.15;
}
