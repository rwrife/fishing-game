shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D surface : repeat_enable, filter_linear_mipmap;
uniform vec3 weather;
uniform vec3 sun;
uniform float clock;
uniform vec2 strike;
uniform vec2 bait;
uniform float disturbance;
uniform float impact = 10.0;
varying vec3 world;

void vertex() {
	world = VERTEX;
}

float distance_below(vec2 uv, mat4 inv, float water_z) {
	float z = texture(depth_map, uv).r;
	vec4 p = inv * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	return water_z - p.z / p.w;
}

void fragment() {
	vec2 p = world.xz;
	float t = clock;
	vec2 flow = vec2(-0.011, -0.073) * t;
	vec2 a = texture(surface, p * vec2(0.087, 0.19) + flow).rg - 0.5;
	vec2 b = texture(surface, p.yx * vec2(0.081, 0.064) + vec2(0.012, -0.009) * t).rg - 0.5;
	vec2 c = texture(surface, p * vec2(0.23, 0.39) + vec2(0.027, 0.043) * t).rg - 0.5;
	float current = 0.61 + 0.28 * sin(p.x * 1.7 + b.y) + 0.2 * a.x;
	vec2 wave = (a + b * 0.94 + c * 0.64) * current;
	float r = length(p - strike + wave * 0.068);
	float ring = r - impact * 0.96;
	float crest = exp(-abs(ring) * 9.0) * (1.0 - smoothstep(0.35, 1.56, impact));
	float d = length(p - bait + wave * 0.41);
	float wake = disturbance * exp(-d * 1.74);
	wave += (crest * sin(ring * 50.0) + wake * sin(d * 34.0 - t * 9.0)) * normalize(p - bait + 0.00001);
	float rough = 1.0 + weather.y * 1.43;
	vec3 n = normalize(vec3(wave.x * 0.122 * rough, 1.0, wave.y * 0.158 * rough));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = 0.058 + 0.91 * pow(1.0 - max(dot(n, eye), 0.0), 3.52);
	vec2 distortion = (VIEW_MATRIX * vec4(n - vec3(0.0, 1.0, 0.0), 0.0)).xy;
	float gap = max(distance_below(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z), 0.0);
	vec2 uv = SCREEN_UV + distortion * 0.14 * min(1.0, gap);
	if (distance_below(uv, INV_PROJECTION_MATRIX, VERTEX.z) < 0.0) { uv = SCREEN_UV; }
	vec3 bottom = texture(scene, uv).rgb;
	vec3 deep = mix(vec3(0.295, 0.315, 0.187), vec3(0.114, 0.212, 0.241), smoothstep(4.0, 14.0, p.x));
	deep *= 1.0 - weather.y * 0.43;
	vec3 through = mix(deep, bottom, exp(-gap * vec3(0.27, 0.26, 0.34)));
	vec2 mirror = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	vec3 reflected = texture(reflection, mirror + vec2(distortion.x * 0.28, wave.y * 0.071 * rough)).rgb;
	vec3 col = mix(through, reflected, fresnel);
	float glint = max(0.0, dot(reflect(-eye, n), sun));
	col += vec3(1.0, 0.88, 0.54) * (4.5 * pow(glint, 960.0) + 0.39 * pow(glint, 67.0)) * (1.0 - weather.y);
	float froth = texture(surface, p * 0.68 + a * 0.31 + t * 0.06).g;
	col += (wake + crest * 0.56 + exp(-r * 1.9 - impact * 2.7)) * smoothstep(0.32, 0.76, froth) * 2.12;
	float riffle = smoothstep(0.34, 0.49, a.x + b.x + c.y * 0.31);
	float foam = texture(surface, p * vec2(1.78, 4.9) + flow * 8.0 + b * 0.2).r;
	col += vec3(0.89, 0.91, 0.96) * riffle * smoothstep(0.56, 0.77, foam) * 0.84;
	col += weather.y * smoothstep(0.81, 1.0, froth) * 0.28;
	col = mix(col, vec3(0.72, 0.81, 0.88), 1.0 - exp(-length(p) * (0.036 * weather.x + 0.009 * weather.y)));
	ALBEDO = col;
}
