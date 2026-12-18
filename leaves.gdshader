shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D shoots : source_color, filter_linear_mipmap;
uniform float wind;
varying float shade;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(p.x * 0.87 + TIME * 1.75) * cos(p.z + TIME * 0.7);
	shade = 0.8 + 0.18 * sin(dot(p, vec3(1.98, 0.69, 0.95))) + 0.23 * smoothstep(0.16, 3.0, p.y);
	VERTEX.x += (gust + 0.16 * sin(p.y * 5.0 + TIME * 4.3)) * (0.035 + 0.11 * wind);
}

void fragment() {
	vec4 leaf = texture(shoots, UV);
	if (leaf.a < 0.39) { discard; }
	ALBEDO = leaf.rgb * COLOR.rgb * vec3(1.21, 1.13, 0.89) * shade;
	ROUGHNESS = 0.83;
	SPECULAR = 0.17;
	BACKLIGHT = ALBEDO * vec3(0.86, 0.82, 0.33);
}
