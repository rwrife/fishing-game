shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D skin_color : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_surface : repeat_disable, filter_linear_mipmap;
uniform sampler2D twill : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

void vertex() {
	// Bias just the caster, not the hand-to-tackle contact in the camera pass.
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.004;
	}
}

float freckles(vec2 patch) {
	vec3 p = fract(floor(patch).xyx * vec3(0.1031, 0.1079, 0.1137));
	p += dot(p, p.yzx + 33.33);
	vec3 cell = fract((p.xxy + p.yzz) * p.zyx);
	float radius = 0.05 + cell.x * 0.11;
	float r = distance(fract(patch), cell.xy * 0.66 + 0.17);
	return smoothstep(0.82, 1.0, cell.z) * (1.0 - smoothstep(radius * 0.4, radius, r));
}

void fragment() {
	// The rolled cuff shares the armature and draw call with the arm.
	if (COLOR.b < 0.5) {
		float weave = texture(twill, UV * vec2(0.62, 1.55)).r;
		float seam = min(abs(UV.y - 0.194), abs(UV.y - 0.215));
		float stitch = (1.0 - smoothstep(0.00015, 0.00045, seam)) * smoothstep(0.27, 0.42, fract(UV.x * 97.0));
		ALBEDO = vec3(0.22, 0.259, 0.218) * COLOR.r * (0.46 + weave + 0.18 * stitch);
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		ROUGHNESS = 0.9;
		SPECULAR = 0.22;
	} else {
		vec2 surface = texture(skin_surface, UV).rg;
		vec3 skin = texture(skin_color, UV).rgb;
		vec3 soft = texture(skin_color, UV, 2.1).rgb;
		float palm = smoothstep(0.06, 0.26, 1.0 - COLOR.a);
		skin = mix(skin, soft, 0.42 + 0.32 * palm);
		float pigment = freckles(UV * 113.0) * COLOR.b;
		float pores = texture(twill, UV * 6.0).r;
		skin *= vec3(1.0) - vec3(0.22, 0.29, 0.35) * pigment;
		skin *= 0.935 + 0.11 * pores;
		float tips = clamp(2.0 * (1.0 - COLOR.a), 0.0, 1.0);
		float occlusion = mix(0.46, 1.0, COLOR.r);
		skin = mix(skin, max(skin, vec3(0.56, 0.37, 0.28)), 0.42 * tips);
		// Blood flow at flexed knuckles and compression around the grip.
		vec3 flush = mix(vec3(1.0), vec3(1.02, 0.79, 0.71), COLOR.g);
		vec3 tan = mix(vec3(1.0), vec3(0.82, 0.74, 0.68), smoothstep(0.71, 1.0, COLOR.b));
		ALBEDO = skin * occlusion * flush * tan * vec3(0.79, 0.84, 0.9);
		NORMAL_MAP = texture(skin_normal, UV).rgb;
		NORMAL_MAP_DEPTH = 0.35 + 0.08 * tips - 0.13 * palm;
		BACKLIGHT = vec3(0.085, 0.038, 0.023) * occlusion;
		ROUGHNESS = clamp(surface.r - 0.14, 0.44, 0.78);
		SPECULAR = (0.19 + 0.15 * surface.g) * occlusion;
	}
}
