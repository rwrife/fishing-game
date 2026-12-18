shader_type spatial;
render_mode cull_disabled;

uniform float clock;

void vertex() {
	float beat = clock * (23.0 + 2.3 * sin(float(INSTANCE_ID))) + float(INSTANCE_ID) * 1.75;
	VERTEX.z += 0.12 * sin(beat + 6.0 * VERTEX.x) * (1.0 - smoothstep(-0.51, 0.22, VERTEX.x));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.31;
	METALLIC = 0.23;
}
