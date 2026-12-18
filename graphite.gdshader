shader_type spatial;
render_mode diffuse_burley;

uniform int finish : hint_enum("Graphite", "Cork", "Braid", "EVA", "Enamel", "Machined");
varying vec3 mm;

void vertex() {
	mm = VERTEX * 1000.0;
}

float grain(vec3 cell) {
	vec3 p = fract(floor(cell) * vec3(0.1031, 0.1079, 0.1137));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	if (finish == 0) {
		ALBEDO = base;
		ROUGHNESS = 0.34;
		METALLIC = 0.47;
		CLEARCOAT = 0.63;
		CLEARCOAT_ROUGHNESS = 0.28;
	} else if (finish == 1) {
		float ring = floor((mm.z + 0.62 * sin(mm.z * 0.29)) / 9.5);
		float pits = grain(mm * vec3(0.3, 0.3, 1.4));
		float pores = grain(mm * 2.5);
		float cork = 0.8 + 0.17 * grain(vec3(ring)) + 0.17 * pores;
		cork -= 0.31 * smoothstep(0.9, 1.0, pits) + 0.09 * step(0.974, fract((mm.z + 0.62 * sin(mm.z * 0.29)) / 9.5));
		cork *= 0.87 + 0.09 * grain(floor(mm * vec3(0.23, 0.29, 0.54))) + 0.05 * sin(mm.x * 0.32 + mm.z * 0.4);
		float pads = 1.0 - smoothstep(2.0, 11.0, abs(mod(mm.z - 13.0, 20.0) - 10.0));
		cork *= 1.0 - 0.39 * pads * smoothstep(4.0, 16.0, -mm.x) * (1.0 - smoothstep(86.0, 97.0, mm.z));
		ALBEDO = base * cork;
		ROUGHNESS = 0.83;
	} else if (finish == 2 && abs(mm.x) < 16.4) {
		float turn = atan(mm.y, mm.z);
		float coil = sin(mm.x * 7.1 + turn) * cos(12.0 * turn - mm.x * 0.43);
		float cavity = 0.61 + 0.35 * smoothstep(0.0, 6.0, 16.4 - abs(mm.x));
		float winding = smoothstep(0.67, 1.0, cos(turn * 2.0 + mm.x * 0.31));
		ALBEDO = base * (0.73 + 0.13 * coil + 0.19 * winding) * cavity;
		ROUGHNESS = 0.64 - 0.16 * winding;
	} else if (finish >= 4) {
		float brushed = grain(mm * vec3(0.25, 1.43, 1.21));
		float speckle = grain(mm * 1.5);
		float edge = 1.0 - abs(dot(NORMAL, VIEW));
		float wear = smoothstep(0.63, 0.95, edge) * smoothstep(0.67, 0.99, brushed);
		ALBEDO = mix(base * (0.93 + 0.07 * speckle), vec3(0.51, 0.49, 0.43), wear * 0.36);
		METALLIC = finish == 4 ? 0.36 : 0.77;
		ROUGHNESS = 0.24 + 0.13 * brushed + 0.12 * wear;
		CLEARCOAT = finish == 4 ? 0.4 : 0.0;
		CLEARCOAT_ROUGHNESS = 0.31;
	} else {
		ALBEDO = base * (0.93 + 0.14 * grain(mm * 2.2));
		ROUGHNESS = finish == 2 ? 0.31 : 0.81;
		METALLIC = finish == 2 ? 0.55 : 0.0;
	}
}
