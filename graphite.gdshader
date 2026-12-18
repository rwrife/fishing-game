shader_type spatial;
render_mode diffuse_burley;

uniform int finish : hint_enum("Graphite", "Cork", "Braid", "EVA");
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
		ROUGHNESS = 0.26;
		METALLIC = 0.47;
		CLEARCOAT = 0.85;
		CLEARCOAT_ROUGHNESS = 0.19;
	} else if (finish == 1) {
		float ring = floor(mm.z / 9.5);
		float pits = grain(mm * vec3(0.3, 0.3, 1.4));
		float pores = grain(mm * 2.5);
		float cork = 0.8 + 0.17 * grain(vec3(ring)) + 0.17 * pores;
		cork -= 0.34 * smoothstep(0.9, 1.0, pits) + 0.13 * step(0.974, fract(mm.z / 9.5));
		float pads = 1.0 - smoothstep(2.0, 11.0, abs(mod(mm.z - 13.0, 20.0) - 10.0));
		cork *= 1.0 - 0.39 * pads * smoothstep(4.0, 16.0, -mm.x) * (1.0 - smoothstep(86.0, 97.0, mm.z));
		ALBEDO = base * cork;
		ROUGHNESS = 0.83;
	} else if (finish == 2 && abs(mm.x) < 16.4) {
		float turn = atan(mm.y, mm.z);
		float coil = sin(mm.x * 7.1 + turn) * cos(12.0 * turn - mm.x * 0.43);
		float cavity = 0.61 + 0.35 * smoothstep(0.0, 6.0, 16.4 - abs(mm.x));
		ALBEDO = base * (0.8 + 0.1 * coil) * cavity;
		ROUGHNESS = 0.67;
	} else {
		ALBEDO = base * (0.93 + 0.14 * grain(mm * 2.2));
		ROUGHNESS = finish == 2 ? 0.31 : 0.81;
		METALLIC = finish == 2 ? 0.55 : 0.0;
	}
}
