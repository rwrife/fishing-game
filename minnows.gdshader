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
	float haze = smoothstep(0.06, 0.46, depth);
	ALBEDO = mix(COLOR.rgb * vec3(0.73, 0.83, 0.74), vec3(0.12, 0.19, 0.15), 0.63 * haze);
	ROUGHNESS = 0.46 + 0.23 * haze;
	METALLIC = 0.13;
	SPECULAR = 0.21;
}
