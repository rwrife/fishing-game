shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float age;
uniform float power;
uniform float spin;
uniform vec3 lateral;
uniform vec3 light;
uniform sampler2D noise_map : repeat_enable, filter_linear;
varying float opacity;
varying float sheet;
varying float sparkle;
varying vec2 spray_uv;

float hash(float n) {
	return fract(sin(n * 79.17 + 0.352) * 4375.843);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float seed = id + floor(spin * 23.0);
	float spread = hash(seed + 9.2);
	float launch = hash(seed + 18.5);
	float size = hash(seed + 38.1);
	float speed = sqrt(power);
	vec3 bias = normalize(lateral + vec3(0.0001, 0.0, 0.0));
	float strength = smoothstep(0.42, 0.94, length(lateral));
	sparkle = hash(seed + 53.4);
	spray_uv = vec2((id + UV.x) / 32.0, UV.y);
	sheet = id < 32.0 ? 1.0 : 0.0;
	if (sheet > 0.5) {
		// The first contact lifts an irregular, flared sheet around the cavity.
		float angle = (id + UV.x) * (TAU / 32.0) + spin;
		vec3 dir = vec3(cos(angle), 0.0, sin(angle));
		float phase = clamp(age / (0.245 * speed), 0.0, 1.0);
		float rim = 1.0 - UV.y;
		float peak = 0.48 + 0.22 * sin(angle * 7.0) + 0.19 * sin(11.0 * angle + spin) + 0.10 * cos(26.0 * angle);
		float thrust = mix(1.0, 0.32 + 0.97 * max(0.0, dot(dir, bias)), strength);
		float height = (0.041 + 0.22 * peak) * power * sin(PI * phase) * thrust;
		float radius = power * (0.043 + 0.24 * phase + rim * rim * peak * 0.094);
		VERTEX = dir * radius + lateral * age * rim * 1.35;
		VERTEX.y = rim * height;
		opacity = (1.0 - smoothstep(0.14, 0.93, phase)) * (0.34 + rim * 0.42);
	} else {
		// A few jets fragment into beads, then fall back under gravity.
		float jet = floor(id / 4.0);
		float angle = jet * 2.39996 + spin + spread * 0.35;
		vec3 dir = vec3(cos(angle), 0.0, sin(angle));
		float dt = max(0.0, age - speed * (0.113 * launch + 0.045 * size));
		float thrust = mix(1.0, 0.39 + 0.64 * max(0.0, dot(dir, bias)), strength);
		vec3 velocity = dir * (0.44 + 1.53 * hash(jet)) * (0.74 + 0.4 * spread);
		velocity.y = (1.05 + 2.66 * hash(jet + 41.3)) * (0.72 + 0.36 * launch);
		velocity = velocity * speed * thrust + lateral * (0.34 + spread);
		vec3 pos = dir * (0.024 + 0.14 * size) * power + velocity * dt;
		pos.y -= 4.905 * dt * dt;
		velocity.y -= 9.81 * dt;
		vec3 eye = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz - pos);
		vec3 across = normalize(cross(velocity, eye) + vec3(0.00001));
		vec3 along = cross(eye, across);
		float width = (0.0035 + 0.015 * size * size * size) * speed;
		width *= 1.0 + 0.54 * smoothstep(6.0, 18.0, length(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz));
		float streak = width + length(velocity) * mix(0.014, 0.002, smoothstep(0.0, 0.17, dt));
		VERTEX = pos + across * VERTEX.x * width + along * VERTEX.y * streak;
		opacity = smoothstep(0.0, 0.013, pos.y) * (0.53 + 0.44 * sparkle);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float rim = smoothstep(0.25, 0.95, r);
	float gleam = 1.0 - smoothstep(0.01, 0.22, dot(p + vec2(0.24, 0.37), p + vec2(0.24, 0.37)));
	float luminance = 0.55 + 0.31 * rim + 0.35 * sparkle + gleam;
	float mask = 1.0 - smoothstep(0.56, 1.0, r);
	if (sheet > 0.5) {
		vec2 detail = texture(noise_map, spray_uv * vec2(4.0, 0.23) + vec2(spin, age * 0.64)).rg;
		luminance = 0.52 + 0.71 * detail.g + 0.37 * (1.0 - smoothstep(0.0, 0.19, UV.y));
		mask = smoothstep(0.28, 0.62, detail.r + 0.21 * UV.y - age * 0.61);
	}
	ALBEDO = vec3(0.89, 0.96, 1.0) * light * luminance;
	ALPHA = opacity * mask;
}
