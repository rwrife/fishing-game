shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float clock;
uniform vec3 tint;

void fragment() {
	vec3 n = faceforward(NORMAL, -VIEW, NORMAL);
	float f = dot(n, VIEW);
	float edge = pow(1.0 - abs(f), 2.0);
	vec3 direction = normalize(vec3(-0.47 + 0.09 * sin(clock * 1.6), 0.96, 0.35));
	float gleam = pow(max(dot(n, normalize(direction + VIEW)), 0.0), 36.0);
	float thread = 0.5 + 0.5 * sin(74.0 * UV.y + UV.x * 6.28);
	float binding = smoothstep(0.78, 0.81, UV.y) * (1.0 - smoothstep(0.86, 0.91, UV.y));
	vec3 carbon = vec3(0.065, 0.063, 0.081) + 0.036 * thread + 0.093 * edge;
	ALBEDO = tint * (carbon + vec3(0.12, 0.11, 0.1) * binding + vec3(0.78, 0.76, 0.73) * gleam);
}
