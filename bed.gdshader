shader_type spatial;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, repeat_enable;
uniform sampler2D earth_normal : hint_normal, repeat_enable;
uniform sampler2D noise_map : repeat_enable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float sunlight;
uniform vec3 haze : source_color;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && point.y < 0.0) { discard; }
	vec2 shade = texture(noise_map, UV * 0.053).rg;
	float inland = smoothstep(0.06, 0.54, point.y + shade.x * 0.6 - 0.28);
	float damp = 1.0 - smoothstep(0.025, 0.21, point.y + shade.y * 0.065);
	vec2 uv = UV * 0.71 + shade * 0.063;
	vec3 pebbles = texture(gravel, uv).rgb * vec3(1.08, 1.03, 0.91);
	vec3 dirt = texture(earth, uv * 0.62).rgb * mix(vec3(1.0, 0.92, 0.77), vec3(0.46, 0.73, 0.44), shade.y);
	vec2 drift = vec2(-0.126, 0.027) * clock;
	vec2 bend = texture(waves, UV * 0.09 + drift).rg;
	float caustic = texture(waves, UV * 0.121 + drift * 0.67 + bend * 0.032).b;
	float pool = smoothstep(0.0, 1.25, -point.y);
	float light = mix(1.0, 0.68, damp) + caustic * 0.72 * sunlight * damp * (1.0 - pool);
	ALBEDO = mix(pebbles, dirt, inland) * (0.58 + shade.x * 0.65) * light;
	ALBEDO *= 1.0 - 0.73 * smoothstep(23.0, 68.0, length(point.xz));
	NORMAL_MAP = mix(texture(gravel_normal, uv).rgb, texture(earth_normal, uv * 0.62).rgb, inland);
	ROUGHNESS = mix(0.92, 0.61, damp);
	SPECULAR = 0.19;
	float mist = smoothstep(40.0, 221.0, -point.x);
	ALBEDO *= 1.0 - mist;
	EMISSION = haze * mist * 0.86;
}
