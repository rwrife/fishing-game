shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D shoots : source_color, filter_linear_mipmap;
uniform float wind;
uniform bool backdrop = false;
uniform vec3 haze : source_color;
varying vec3 shade;
varying float mist;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mist = max(smoothstep(40.0, 221.0, -p.x), 0.52 * smoothstep(88.0, 247.0, length(p.xz)));
	if (backdrop) {
		float light = 0.84 + 0.16 * sin(p.x * 0.52 + p.z * 0.29) + 0.18 * smoothstep(2.0, 10.0, p.y);
		shade = vec3(1.27, 1.22, 1.09) * light;
	} else {
		float gust = sin(p.x * 0.87 + TIME * 1.75) * cos(p.z + TIME * 0.7);
		float phase = dot(MODEL_MATRIX[3].xz, vec2(1.57, 4.14));
		float sunlit = 0.77 + 0.17 * sin(dot(p, vec3(1.98, 0.69, 0.95))) + 0.38 * smoothstep(0.2, 5.0, p.y);
		shade = mix(vec3(0.79, 0.98, 1.04), vec3(1.24, 1.04, 0.78), 0.5 + 0.5 * cos(phase)) * sunlit;
		float flex = 1.0 - fract(UV.y * 2.0);
		VERTEX.x += (gust + 0.22 * sin(p.y * 5.0 + TIME * 4.3)) * (0.052 + 0.15 * wind) * flex;
	}
}

void fragment() {
	vec4 leaf = texture(shoots, UV, -0.38);
	if (leaf.a < (backdrop ? 0.29 : 0.42)) { discard; }
	ALBEDO = leaf.rgb * COLOR.rgb * shade * (1.0 - mist);
	ALBEDO *= mix(0.82, 1.0, smoothstep(0.4, 0.93, leaf.a));
	EMISSION = haze * mist * 0.86;
	if (backdrop) {
		float veil = (1.0 - smoothstep(0.29, 0.67, leaf.a)) * 0.36;
		ALBEDO *= 1.0 - veil;
		EMISSION += haze * veil * (1.0 - mist);
	}
	ROUGHNESS = 0.83;
	SPECULAR = backdrop ? 0.0 : 0.09;
	BACKLIGHT = backdrop ? vec3(0.0) : ALBEDO * vec3(0.55, 0.48, 0.32);
}
