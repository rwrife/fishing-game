shader_type spatial;
render_mode cull_disabled;

uniform float clock;
varying float depth;

void vertex() {
	float beat = clock * (23.0 + 2.3 * sin(float(INSTANCE_ID))) + float(INSTANCE_ID) * 1.75;
	VERTEX.z += 0.12 * sin(beat + 6.0 * VERTEX.x) * (1.0 - smoothstep(-0.51, 0.22, VERTEX.x));
	depth = -MODEL_MATRIX[3].y;
}

void fragment() {
	float haze = smoothstep(0.055, 0.37, depth);
	float silver = pow(1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0), 1.8);
	ALBEDO = mix(COLOR.rgb * vec3(0.6, 0.7, 0.62), vec3(0.16, 0.23, 0.19), 0.83 * haze);
	EMISSION = vec3(0.024, 0.043, 0.048) * (0.52 + haze + silver);
	ROUGHNESS = 0.46 + 0.26 * haze;
	METALLIC = 0.13;
	SPECULAR = 0.21;
}
