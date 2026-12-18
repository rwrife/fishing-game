shader_type spatial;
render_mode cull_disabled;

uniform float clock;
uniform bool bird;
varying float wing;

void vertex() {
	float span = abs(VERTEX.x);
	float phase = clock + float(INSTANCE_ID) * 2.81;
	wing = smoothstep(0.0038, 0.009, span);
	if (bird) {
		float glide = smoothstep(-0.56, 0.34, cos(phase * 3.1));
		float beat = 0.13 + 0.87 * sin(phase * 43.0 - span * 5.7) * glide;
		float arm = max(0.0, span - 0.031);
		VERTEX.y += arm * sin(beat);
		VERTEX.x += sign(VERTEX.x) * arm * (cos(beat) - 1.0);
	} else {
		VERTEX.y += wing * span * 0.52 * sin(phase * 154.0 + VERTEX.z * 80.0);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	if (bird) {
		float range_m = length(VERTEX);
		ALBEDO = mix(vec3(0.16, 0.18, 0.21), ALBEDO, 0.76 - 0.35 * smoothstep(9.0, 42.0, range_m));
		EMISSION = vec3(0.035, 0.044, 0.052) * smoothstep(8.0, 40.0, range_m);
	}
	ROUGHNESS = bird ? 0.84 : 0.31;
	SPECULAR = bird ? 0.16 : 0.52;
	ALPHA = bird ? 1.0 : 1.0 - 0.64 * wing;
}
