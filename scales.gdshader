shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D scales : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bump : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float clock;
uniform int species;
uniform bool skin;
uniform bool resting;
uniform bool eye;
uniform bool membrane;
varying vec3 local;

void vertex() {
	local = VERTEX;
	float tail = 1.0 - smoothstep(0.0, 0.52, local.x);
	float pulse = resting ? 0.33 * pow(0.5 + 0.5 * sin(clock * 3.4), 4.0) : 1.0;
	VERTEX.z += tail * pulse * 0.16 * sin(clock * 18.0 + local.x * 4.0);
	VERTEX.y += tail * pulse * 0.047 * sin(clock * 12.0);
	VERTEX.z *= 1.0 + 0.041 * sin(clock * 7.7) * smoothstep(0.64, 0.83, local.x);
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (skin) {
		base = texture(scales, UV).rgb;
		NORMAL_MAP = texture(bump, UV).rgb;
		NORMAL_MAP_DEPTH = 0.53;
		float bars = sin(47.0 * UV.x + 5.0 * UV.y + sin(135.0 * UV.x));
		if (species == 1) {
			base *= vec3(1.03, 0.99, 0.94) * (1.0 - 0.19 * max(0.0, bars));
		} else if (species == 2) {
			base *= vec3(0.86, 0.97, 1.14) * (1.0 - 0.36 * smoothstep(0.38, 0.8, bars) * exp(-abs(UV.y - 0.52) * 17.0));
		}
	}
	float shade = 1.0 - 0.15 * smoothstep(0.015, 0.126, -local.y);
	ALBEDO = base * shade * (skin ? 0.86 : 0.65);
	ROUGHNESS = eye ? 0.09 : (skin ? 0.32 : 0.5);
	METALLIC = skin ? 0.13 : 0.0;
	SPECULAR = eye ? 0.55 : 0.43;
	ALPHA = 1.0;
	if (membrane) {
		ALPHA = 0.83 - 0.42 * UV.y + 0.13 * cos(UV.x * TAU);
		BACKLIGHT = base * 0.54;
	}
}
